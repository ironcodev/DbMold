-- =============================================
-- $(SchemaName).drop_column
-- =============================================
-- Drops a column (and, as needed, its default and foreign keys) from a JSON
-- specification. Idempotent: a missing column is a silent no-op.
--
-- Input (@spec nvarchar(max)):
/*   {
       "name":     "sales.Products.OldPrice",    -- required, full column reference
       "dropFk":   true,                         -- optional, default true
       "dropData": false,                        -- optional, default false
       "dryRun":   false,                        -- optional
       "timeout":  10000                         -- optional
     }
*/
--   "name" accepts 'Table.Column', 'Schema.Table.Column',
--   'Db.Schema.Table.Column', or '[sales].[My.Table].[My.Column]'.
--
-- Result: one row (status, detail).
--   status  'DROPPED' | 'NO CHANGE' | 'DRY RUN'
--   detail  human summary, or the SQL for a dry run.
--
-- Behavior:
--   - A missing column (or missing table) is a silent no-op ('NO CHANGE').
--   - The default constraint is dropped first when present.
--   - Foreign keys (incoming and outgoing) on the column are dropped only when
--     "dropFk" is true; otherwise the call is refused.
--   - A column that contains non-null data is dropped only when "dropData" is
--     true; otherwise the call is refused.
--   - Owns a transaction and an application lock on the table.
--
-- Raises:
--     50000  invalid @spec (missing/invalid name, cross-database reference,
--            column contains data with dropData: false, or column participates
--            in foreign keys with dropFk: false)
--     50003  could not acquire app lock within timeout
--     50020  caller transaction is not committable
--
/*
    Examples:
     exec $(SchemaName).drop_column @spec = N'{
       "name": "sales.Products.OldPrice"
     }';

     exec $(SchemaName).drop_column @spec = N'{
       "name": "sales.Products.OldPrice",
       "dropData": true
     }';
*/
-- Depends on:
--      $(SchemaName)._validate_json_spec
--      $(SchemaName).is_empty
--      $(SchemaName).parse_column_name
--      $(SchemaName).column_foreign_keys
--      $(SchemaName).quote_name
-- =============================================
create or alter procedure $(SchemaName).drop_column
    @spec nvarchar(max)
as
begin
    set nocount on;
    set xact_abort off;

    declare
        @column_ref         nvarchar(1035),
        @drop_fk            bit = 1,
        @drop_data          bit = 0,
        @dry_run            bit = 0,
        @timeout            int = 10000,
        @vjr                int,
        @_spec              nvarchar(max);

    exec @vjr = $(SchemaName)._validate_json_spec N'drop_column', N'object', @spec, @_spec out;

    if @vjr = 0
        return;

    select
        @column_ref = j.[name],
        @drop_fk = isnull(try_cast(json_value(@_spec, N'$.dropFk') as bit), 1),
        @drop_data = isnull(try_cast(json_value(@_spec, N'$.dropData') as bit), 0),
        @dry_run = isnull(try_cast(json_value(@_spec, N'$.dryRun') as bit), 0),
        @timeout = isnull(try_cast(json_value(@_spec, N'$.timeout') as int), 10000)
    from openjson(@_spec)
    with
    (
        [name] nvarchar(1035) N'$.name'
    ) j;

    if $(SchemaName).is_empty(@column_ref) = 1
        throw 50000, N'drop_column: "name" is required.', 1;

    declare
        @db sysname,
        @schema sysname,
        @table sysname,
        @col sysname,
        @table_id int;

    select
        @table_id = p.[object_id],
        @db = p.[db],
        @schema = p.[schema],
        @table = p.[table],
        @col = p.[column]
    from $(SchemaName).parse_column_name(@column_ref) p;

    if @col is null or @schema is null or @table is null
        throw 50000, N'drop_column: invalid column reference.', 1;

    if @db <> db_name()
        throw 50000, N'drop_column: cross-database column references are not supported.', 1;

    -- Missing table (hence missing column): silent no-op.
    if @table_id is null
    begin
        select status = N'NO CHANGE', detail = N'column does not exist';
        return;
    end;

    declare @column_id int;

    select @column_id = [column_id]
    from sys.columns
    where [object_id] = @table_id
        and [name] = @col;

    -- Missing column: silent no-op.
    if @column_id is null
    begin
        select status = N'NO CHANGE', detail = N'column does not exist';
        return;
    end;

    declare
        @full_table nvarchar(1000) = quotename(@schema) + N'.' + quotename(@table),
        @lock_resource nvarchar(255) =
            N'drop_column:' + quotename(@db) + N'.' + quotename(@schema) + N'.' + quotename(@table),
        @lock_rc int,
        @started_transaction bit = 0,
        @savepoint_created bit = 0;

    begin try
        if @@trancount = 0
        begin
            begin transaction;
            set @started_transaction = 1;
        end
        else
        begin
            if xact_state() <> 1
                throw 50020, N'drop_column: the caller transaction is not committable.', 1;

            save transaction drop_column_savepoint;
            set @savepoint_created = 1;
        end;

        exec @lock_rc = sp_getapplock
            @Resource    = @lock_resource,
            @LockMode    = N'Exclusive',
            @LockOwner   = N'Transaction',
            @LockTimeout = @timeout;

        if @lock_rc < 0
            throw 50003, N'drop_column: could not acquire lock within timeout.', 1;

        -- Data guard: refuse to drop a column that holds non-null data.
        if @drop_data = 0
        begin
            declare @has_data bit = 0;
            declare @check_sql nvarchar(max) =
                N'select @h = case when exists (select 1 from ' + @full_table
                + N' where ' + quotename(@col) + N' is not null) then 1 else 0 end;';

            exec sp_executesql @check_sql, N'@h bit output', @h = @has_data output;

            if @has_data = 1
                throw 50000, N'drop_column: column contains data; pass "dropData": true to drop it.', 1;
        end;

        -- Collect incoming + outgoing foreign keys on this column.
        declare @fks table
        (
            [constraint_name] sysname
        );

        insert into @fks
        (
            [constraint_name]
        )
        select
            [constraint_name]
        from $(SchemaName).column_foreign_keys(@column_ref, null);

        if exists (select 1 from @fks) and @drop_fk = 0
            throw 50000, N'drop_column: column participates in foreign keys; pass "dropFk": true to drop them.', 1;

        -- Build the DDL: default, then FKs, then the column.
        declare @sql nvarchar(max) = N'';

        declare @default_name sysname;

        select @default_name = dc.[name]
        from sys.default_constraints dc
        where dc.parent_object_id = @table_id
            and dc.parent_column_id = @column_id;

        if @default_name is not null
            set @sql += N'alter table ' + @full_table + N' drop constraint ' + quotename(@default_name) + N';' + char(13) + char(10);

        if @drop_fk = 1 and exists (select 1 from @fks)
        begin
            select @sql += N'alter table ' + $(SchemaName).quote_name(@db, @schema, @table, null)
                         + N' drop constraint ' + quotename([constraint_name]) + N';' + char(13) + char(10)
            from @fks;
        end;

        set @sql += N'alter table ' + @full_table + N' drop COLUMN ' + quotename(@col) + N';';

        if @dry_run = 1
        begin
            if @started_transaction = 1
                commit transaction;

            select status = N'DRY RUN', detail = @sql;
            return;
        end;

        exec sp_executesql @sql;

        if @started_transaction = 1
            commit transaction;

        select status = N'DROPPED', detail = N'column dropped';
    end try
    begin catch
        if @started_transaction = 1
        begin
            if xact_state() <> 0
                rollback transaction;
        end
        else if @savepoint_created = 1 and xact_state() = 1
        begin
            rollback transaction drop_column_savepoint;
        end;

        throw;
    end catch;
end;
go

/* =============================================
   $(SchemaName).drop_col
   =============================================
   Thin wrapper; all behavior and errors are those of $(SchemaName).drop_column.

   Example:
     exec $(SchemaName).drop_col @spec = N'{
       "name": "sales.Products.OldPrice"
     }';
   ============================================= */
create or alter procedure $(SchemaName).drop_col
    @spec nvarchar(max)
as
begin
    set nocount on;

    exec $(SchemaName).drop_column @spec
end
go