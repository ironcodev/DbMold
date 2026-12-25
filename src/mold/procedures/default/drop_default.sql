-- =============================================
-- $(SchemaName).drop_default
-- =============================================
-- Drops the DEFAULT constraint on a column from a JSON specification.
-- Idempotent: a missing column, table, or default is a silent no-op.
--
/* Input (@spec nvarchar(max)):
     {
       "name":    "sales.Products.Price",   -- required, full column reference
       "dryRun":  false,                     -- optional, default false
       "timeout": 10000                      -- optional, lock timeout ms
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
--   - A missing table or column is a silent no-op ('NO CHANGE').
--   - A column without a default constraint is a silent no-op ('NO CHANGE').
--   - When a default constraint exists, it is dropped.
--   - Owns a transaction and an application lock on the table.
--
-- Raises:
--   50000  invalid @spec (missing/invalid name, cross-database reference)
--   50003  could not acquire app lock within timeout
--   50020  caller transaction is not committable
--
/*
Examples:
     exec $(SchemaName).drop_default @spec = N'{
       "name": "sales.Products.Price"
     }';

     exec $(SchemaName).drop_default @spec = N'{
       "name": "sales.Products.Price",
       "dryRun": true
     }';
*/
-- Depends on:
--      $(SchemaName)._validate_json_spec
--      $(SchemaName).is_empty
--      $(SchemaName).parse_column_name
-- =============================================
create or alter procedure $(SchemaName).drop_default
    @spec nvarchar(max)
as
begin
    set nocount on;
    set xact_abort off;

    declare
        @column_ref nvarchar(1035),
        @dry_run    bit = 0,
        @timeout    int = 10000,
        @vjr        int,
        @_spec      nvarchar(max);

    exec @vjr = $(SchemaName)._validate_json_spec N'drop_default', N'object', @spec, @_spec out;

    if @vjr = 0
        return;

    select
        @column_ref = j.[name],
        @dry_run   = isnull(j.[dryRun], 0),
        @timeout   = isnull(j.[timeout], 10000)
    from openjson(@_spec)
    with
    (
        [name]    nvarchar(1035) N'$.name',
        [dryRun]  nvarchar(10)   N'$.dryRun',
        [timeout] nvarchar(20)   N'$.timeout'
    ) j;

    if $(SchemaName).is_empty(@column_ref) = 1
        throw 50000, N'drop_default: "name" is required.', 1;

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
        throw 50000, N'drop_default: invalid column reference.', 1;

    if @db <> db_name()
        throw 50000, N'drop_default: cross-database column references are not supported.', 1;

    -- Missing table (hence missing column): silent no-op.
    if @table_id is null
    begin
        select status = N'NO CHANGE', detail = N'default does not exist';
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
        select status = N'NO CHANGE', detail = N'default does not exist';
        return;
    end;

    declare
        @full_table nvarchar(1000) = quotename(@schema) + N'.' + quotename(@table),
        @lock_resource nvarchar(255) =
            N'drop_default:' + quotename(@db) + N'.' + quotename(@schema) + N'.' + quotename(@table),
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
                throw 50020, N'drop_default: the caller transaction is not committable.', 1;

            save transaction drop_default_savepoint;
            set @savepoint_created = 1;
        end;

        exec @lock_rc = sp_getapplock
            @Resource    = @lock_resource,
            @LockMode    = N'Exclusive',
            @LockOwner   = N'Transaction',
            @LockTimeout = @timeout;

        if @lock_rc < 0
            throw 50003, N'drop_default: could not acquire lock within timeout.', 1;

        -- Re-read the default under the lock, in case a concurrent call
        -- removed it while this one was waiting.
        declare @default_name sysname;

        select @default_name = dc.[name]
        from sys.default_constraints dc
        where dc.parent_object_id = @table_id
            and dc.parent_column_id = @column_id;

        -- Column has no default: silent no-op.
        if @default_name is null
        begin
            if @started_transaction = 1
                commit transaction;

            select status = N'NO CHANGE', detail = N'default does not exist';
            return;
        end;

        declare @sql nvarchar(max) =
            N'alter table ' + @full_table
          + N' drop constraint ' + quotename(@default_name) + N';';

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

        select status = N'DROPPED', detail = N'default dropped';
    end try
    begin catch
        if @started_transaction = 1
        begin
            if xact_state() <> 0
                rollback transaction;
        end
        else if @savepoint_created = 1 and xact_state() = 1
        begin
            rollback transaction drop_default_savepoint;
        end;

        throw;
    end catch;
end;
go

/* =============================================
   $(SchemaName).drop_def
   =============================================
   Thin wrapper; all behavior and errors are those of $(SchemaName).drop_default.

   Example:
     exec $(SchemaName).drop_def @spec = N'{
       "name": "sales.Products.Price"
     }';
   ============================================= */
create or alter procedure $(SchemaName).drop_def
    @spec nvarchar(max)
as
begin
    set nocount on;

    exec $(SchemaName).drop_default @spec
end
go