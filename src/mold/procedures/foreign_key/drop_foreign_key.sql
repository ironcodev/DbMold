-- =============================================
-- $(SchemaName).drop_foreign_key
-- =============================================
-- Drops foreign key constraints from a JSON specification. Idempotent: a
-- missing foreign key is a silent no-op.
--
-- Input (@spec nvarchar(max)):
/*
   {
     "name":    "FK_OrderDetails_OrderId",    -- optional
     "column":  "sales.OrderDetails.OrderId", -- optional
     "dryRun":  false,
     "timeout": 10000
   }
*/
--
--   At least one of "name" / "column" is required.
--   "column" accepts 'schema.table.column' or, for composite keys,
--   'schema.table(col1,col2)' (parsed by parse_column_names).
--
-- Result: one row (status, detail).
--   status  'DROPPED' | 'NO CHANGE' | 'DRY RUN'
--   detail  human summary, or the SQL for a dry run.
--
-- Behavior:
--   - "name" only: drops every FK in the database with that name.
--   - "column" only: drops every FK whose child or parent side matches those
--     columns. A column list that is only a subset of a composite FK raises.
--   - "name" + "column": cross-checks that the FKs named "name" are exactly the
--     FKs on "column"; a mismatch raises. A missing column is a silent no-op.
--   - A missing FK (or missing column/table) is a silent 'NO CHANGE'.
--   - Uses a transaction (no app-lock; alter table takes Sch-M locks).
--
-- Raises:
--   50000  invalid @spec (neither name nor column supplied, invalid column
--          reference, cross-database reference, column is a subset of a
--          composite FK, or name and column do not correspond to the same FK)
--
-- Examples:
/*
   exec $(SchemaName).drop_foreign_key @spec = N'{
     "name": "FK_OrderDetails_OrderId"
   }';

   exec $(SchemaName).drop_foreign_key @spec = N'{
     "column": "sales.Orders.Id"
   }';

   exec $(SchemaName).drop_foreign_key @spec = N'{
     "name":   "FK_OrderDetails_OrderId",
     "column": "sales.OrderDetails.OrderId"
   }';
*/
--
-- Depends on:
--      $(SchemaName)._validate_json_spec
--      $(SchemaName).is_empty
--      $(SchemaName).parse_column_names
-- =============================================
create or alter procedure $(SchemaName).drop_foreign_key
    @spec nvarchar(max)
as
begin
    set nocount on;
    set xact_abort off;

    declare
        @name       sysname,
        @column     nvarchar(2000),
        @dry_run    bit = 0,
        @timeout    int = 10000,
        @vjr        int,
        @_spec      nvarchar(max);

    exec @vjr = $(SchemaName)._validate_json_spec N'drop_foreign_key', N'object', @spec, @_spec out;

    if @vjr = 0
        return;

    select
        @name = j.[name],
        @column = j.[column],
        @dry_run = isnull(try_cast(json_value(@_spec, N'$.dryRun') as bit), 0),
        @timeout = isnull(try_cast(json_value(@_spec, N'$.timeout') as int), 10000)
    from openjson(@_spec)
    with
    (
        [name]   sysname        N'$.name',
        [column] nvarchar(2000) N'$.column'
    ) j;

    if $(SchemaName).is_empty(@name) = 1 and $(SchemaName).is_empty(@column) = 1
        throw 50000, N'drop_foreign_key: either "name" or "column" is required.', 1;

    declare @exact_fks table
    (
        [fk_object_id] int      primary key,
        [fk_name]      sysname  not null,
        [child_schema] sysname  not null,
        [child_table]  sysname  not null
    );

    declare @named_fks table
    (
        [fk_object_id] int      primary key,
        [fk_name]      sysname  not null,
        [child_schema] sysname  not null,
        [child_table]  sysname  not null
    );

    declare @column_supplied bit = case when $(SchemaName).is_empty(@column) = 1 then 0 else 1 end;
    declare @name_supplied bit = case when $(SchemaName).is_empty(@name) = 1 then 0 else 1 end;

    -- -------------------------------------------------------------
    -- Resolve "column" into exactly-matching foreign keys.
    -- -------------------------------------------------------------
    if @column_supplied = 1
    begin
        declare @cols table
        (
            [object_id] int,
            [db]        sysname,
            [schema]    sysname,
            [table]     sysname,
            [column]    sysname,
            [ord]       int
        );

        insert into @cols
        (
            [object_id], [db], [schema], [table], [column], [ord]
        )
        select [object_id], [db], [schema], [table], [column], [ord]
        from $(SchemaName).parse_column_names(@column);

        if not exists (select 1 from @cols)
            throw 50000, N'drop_foreign_key: invalid "column" reference.', 1;

        declare
            @table_id int,
            @table_schema sysname,
            @table_name sysname,
            @n int;

        select top (1)
            @table_id = [object_id],
            @table_schema = [schema],
            @table_name = [table]
        from @cols;

        set @n = (select count(*) from @cols);

        if exists (select 1 from @cols where [db] <> db_name())
            throw 50000, N'drop_foreign_key: cross-database column references are not supported.', 1;

        if @table_id is null
        begin
            select status = N'NO CHANGE', detail = N'foreign key does not exist';
            return;
        end;

        if exists
        (
            select 1
            from @cols c
            where not exists
            (
                select 1
                from sys.columns cc
                where cc.object_id = @table_id
                    and cc.name = c.[column]
            )
        )
        begin
            select status = N'NO CHANGE', detail = N'foreign key does not exist';
            return;
        end;

        declare @matched_fks table
        (
            [fk_object_id] int,
            [fk_name]      sysname,
            [child_schema] sysname,
            [child_table]  sysname,
            [column_count] int
        );

        -- Child side: the requested columns are a prefix of the FK's columns.
        insert into @matched_fks
        (
            [fk_object_id], [fk_name], [child_schema], [child_table], [column_count]
        )
        select
            fk.object_id,
            fk.name,
            object_schema_name(fk.parent_object_id),
            object_name(fk.parent_object_id),
            (
                select count(*)
                from sys.foreign_key_columns ic2
                where ic2.constraint_object_id = fk.object_id
            )
        from sys.foreign_keys fk
        where fk.parent_object_id = @table_id
            and not exists
            (
                select 1
                from @cols c
                where not exists
                (
                    select 1
                    from sys.foreign_key_columns ic
                        inner join sys.columns cc
                            on cc.object_id = ic.parent_object_id
                            and cc.column_id = ic.parent_column_id
                    where ic.constraint_object_id = fk.object_id
                        and ic.constraint_column_id = c.ord
                        and cc.name = c.[column]
                )
            );

        -- Parent side: the requested columns are a prefix of the referenced columns.
        insert into @matched_fks
        (
            [fk_object_id], [fk_name], [child_schema], [child_table], [column_count]
        )
        select
            fk.object_id,
            fk.name,
            object_schema_name(fk.parent_object_id),
            object_name(fk.parent_object_id),
            (
                select count(*)
                from sys.foreign_key_columns ic2
                where ic2.constraint_object_id = fk.object_id
            )
        from sys.foreign_keys fk
        where fk.referenced_object_id = @table_id
            and not exists
            (
                select 1
                from @cols c
                where not exists
                (
                    select 1
                    from sys.foreign_key_columns ic
                        inner join sys.columns pc
                            on pc.object_id = ic.referenced_object_id
                            and pc.column_id = ic.referenced_column_id
                    where ic.constraint_object_id = fk.object_id
                        and ic.constraint_column_id = c.ord
                        and pc.name = c.[column]
                )
            );

        -- A partial match means the user named a subset of a composite FK.
        if exists (select 1 from @matched_fks where [column_count] > @n)
            throw 50000, N'drop_foreign_key: cannot drop a composite foreign key by a subset of its columns.', 1;

        insert into @exact_fks
        (
            [fk_object_id], [fk_name], [child_schema], [child_table]
        )
        select distinct [fk_object_id], [fk_name], [child_schema], [child_table]
        from @matched_fks
        where [column_count] = @n;
    end;

    -- -------------------------------------------------------------
    -- Resolve "name" into foreign keys (across all schemas).
    -- -------------------------------------------------------------
    if @name_supplied = 1
    begin
        insert into @named_fks
        (
            [fk_object_id], [fk_name], [child_schema], [child_table]
        )
        select
            fk.object_id,
            fk.name,
            object_schema_name(fk.parent_object_id),
            object_name(fk.parent_object_id)
        from sys.foreign_keys fk
        where fk.name = @name;
    end;

    -- -------------------------------------------------------------
    -- Determine the foreign keys to drop.
    -- -------------------------------------------------------------
    declare @drop_fks table
    (
        [fk_object_id] int      primary key,
        [fk_name]      sysname  not null,
        [child_schema] sysname  not null,
        [child_table]  sysname  not null
    );

    if @name_supplied = 1 and @column_supplied = 0
    begin
        insert into @drop_fks select * from @named_fks;
    end
    else if @name_supplied = 0 and @column_supplied = 1
    begin
        insert into @drop_fks select * from @exact_fks;
    end
    else
    begin
        -- Cross-check: the FKs named "name" must be exactly the FKs on "column".
        if exists
        (
            (select [fk_object_id] from @named_fks except select [fk_object_id] from @exact_fks)
            union all
            (select [fk_object_id] from @exact_fks except select [fk_object_id] from @named_fks)
        )
            throw 50000, N'drop_foreign_key: the "name" and "column" do not correspond to the same foreign key.', 1;

        insert into @drop_fks select * from @named_fks;
    end;

    if not exists (select 1 from @drop_fks)
    begin
        select status = N'NO CHANGE', detail = N'foreign key does not exist';
        return;
    end;

    -- -------------------------------------------------------------
    -- Build and run the DDL.
    -- -------------------------------------------------------------
    declare @sql nvarchar(max) = N'';

    select @sql += N'alter table ' + quotename([child_schema]) + N'.' + quotename([child_table])
                 + N' drop constraint ' + quotename([fk_name]) + N';' + char(13) + char(10)
    from @drop_fks;

    declare @started_transaction bit = 0;

    begin try
        if @@trancount = 0
        begin
            begin transaction;
            set @started_transaction = 1;
        end;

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

        select status = N'DROPPED', detail = N'foreign key dropped';
    end try
    begin catch
        if @started_transaction = 1
        begin
            if xact_state() <> 0
                rollback transaction;
        end;

        throw;
    end catch;
end;
go

/* =============================================
   $(SchemaName).drop_fk
   =============================================
   Thin wrapper; all behavior and errors are those of $(SchemaName).drop_foreign_key.

   Example:
     exec $(SchemaName).drop_fk @spec = N'{
       "name": "FK_OrderDetails_OrderId"
     }';
   ============================================= */
create or alter procedure $(SchemaName).drop_fk
    @spec nvarchar(max)
as
begin
    set nocount on;

    exec $(SchemaName).drop_foreign_key @spec
end
go