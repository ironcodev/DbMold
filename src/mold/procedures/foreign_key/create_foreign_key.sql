-- =============================================
-- $(SchemaName).create_foreign_key
-- =============================================
-- Creates or converges a FOREIGN key constraint from a JSON specification.
-- Idempotent: re-running the same spec is safe.
--
-- Input (@spec nvarchar(max)):
/*
   {
     "name":       "FK_OrderDetails_Orders",       -- optional constraint name
     "child":      "sales.OrderDetails.OrderId",   -- referencing column(s)
     "parent":     "sales.Orders.Id",              -- referenced column(s)
     "onDelete":   "cascade",                      -- optional
     "onUpdate":   "no_action",                    -- optional
     "dryRun":     false,
     "timeout":    10000
   }
*/
--
--   "child" is the referencing (foreign-key) side; "parent" is the referenced
--   (primary-key / unique) side. Both accept 'schema.table.column' or, for
--   composite keys, 'schema.table(col1,col2)'.
--   onDelete/onUpdate: no_action | cascade | set_null | set_default.
--
-- Result: one row (status, detail).
--   status  'CREATED' | 'ALTERED' | 'NO CHANGE' | 'DRY RUN'
--   detail  human summary, or the SQL for a dry run.
--
-- Behavior:
--   - Adds the FK when absent.
--   - If an FK on the same columns already exists with the same rules (and
--     name, when supplied), this is a no-op.
--   - If the rules or name differ, the old constraint is dropped and a new
--     one is created inside the same transaction (atomic: a failed re-add
--     rolls back to the original constraint).
--   - Owns a transaction and an application lock on the child table.
--
-- Raises:
--   50000  invalid @spec (missing child/parent, invalid onDelete/onUpdate,
--          invalid column list, child/parent count mismatch, cross-database,
--          missing column, parent columns not a PK/unique constraint)
--   50001  child or parent table does not exist
--   50003  could not acquire app lock within timeout
--   50020  caller transaction is not committable
--
-- Examples:
/*
   exec $(SchemaName).create_foreign_key @spec = N'{
     "child":  "sales.OrderDetails.OrderId",
     "parent": "sales.Orders.Id"
   }';

   exec $(SchemaName).create_foreign_key @spec = N'{
     "name":       "FK_OrderLines_Orders",
     "child":      "sales.OrderLines(OrderId,LineNo)",
     "parent":     "sales.Orders(Id,Version)",
     "onDelete":   "cascade"
   }';
*/
-- Depends on:
--      $(SchemaName)._validate_json_spec
--      $(SchemaName).is_empty
--      $(SchemaName).parse_column_names
-- =============================================
create or alter procedure $(SchemaName).create_foreign_key
    @spec nvarchar(max)
as
begin
    set nocount on;
    set xact_abort off;

    declare
        @name           sysname,
        @child          nvarchar(2000),
        @parent         nvarchar(2000),
        @delete_rule    nvarchar(20) = N'no_action',
        @update_rule    nvarchar(20) = N'no_action',
        @dry_run        bit = 0,
        @timeout        int = 10000,
        @vjr            int,
        @_spec          nvarchar(max);

    exec @vjr = $(SchemaName)._validate_json_spec N'create_foreign_key', N'object', @spec, @_spec out;

    if @vjr = 0
        return;

    select
        @name        = j.[name],
        @child       = j.[child],
        @parent      = j.[parent],
        @delete_rule = lower(isnull(j.[onDelete], N'no_action')),
        @update_rule = lower(isnull(j.[onUpdate], N'no_action')),
        @dry_run     = isnull(try_cast(json_value(@_spec, N'$.dryRun') as bit), 0),
        @timeout     = isnull(try_cast(json_value(@_spec, N'$.timeout') as int), 10000)
    from openjson(@_spec)
    with
    (
        [name]     sysname        N'$.name',
        [child]    nvarchar(2000) N'$.child',
        [parent]   nvarchar(2000) N'$.parent',
        [onDelete] nvarchar(20)   N'$.onDelete',
        [onUpdate] nvarchar(20)   N'$.onUpdate'
    ) j;

    if $(SchemaName).is_empty(@child) = 1
        throw 50000, N'create_foreign_key: "child" is required.', 1;

    if $(SchemaName).is_empty(@parent) = 1
        throw 50000, N'create_foreign_key: "parent" is required.', 1;

    if @delete_rule not in (N'no_action', N'cascade', N'set_null', N'set_default')
        throw 50000, N'create_foreign_key: invalid "onDelete".', 1;

    if @update_rule not in (N'no_action', N'cascade', N'set_null', N'set_default')
        throw 50000, N'create_foreign_key: invalid "onUpdate".', 1;

    declare @child_cols table
    (
        [object_id] int,
        [db]        sysname,
        [schema]    sysname,
        [table]     sysname,
        [column]    sysname,
        [ord]       int
    );

    declare @parent_cols table
    (
        [object_id] int,
        [db]        sysname,
        [schema]    sysname,
        [table]     sysname,
        [column]    sysname,
        [ord]       int
    );

    insert into @child_cols
    (
        [object_id], [db], [schema], [table], [column], [ord]
    )
    select [object_id], [db], [schema], [table], [column], [ord]
    from $(SchemaName).parse_column_names(@child);

    insert into @parent_cols
    (
        [object_id], [db], [schema], [table], [column], [ord]
    )
    select [object_id], [db], [schema], [table], [column], [ord]
    from $(SchemaName).parse_column_names(@parent);

    if not exists (select 1 from @child_cols)
        throw 50000, N'create_foreign_key: invalid "child" column list.', 1;

    if not exists (select 1 from @parent_cols)
        throw 50000, N'create_foreign_key: invalid "parent" column list.', 1;

    declare
        @child_table_id int,
        @child_db sysname,
        @child_schema sysname,
        @child_table sysname,
        @parent_table_id int,
        @parent_db sysname,
        @parent_schema sysname,
        @parent_table sysname,
        @child_count int,
        @parent_count int;

    select top (1)
        @child_table_id = [object_id],
        @child_db = [db],
        @child_schema = [schema],
        @child_table = [table]
    from @child_cols;

    select top (1)
        @parent_table_id = [object_id],
        @parent_db = [db],
        @parent_schema = [schema],
        @parent_table = [table]
    from @parent_cols;

    set @child_count = (select count(*) from @child_cols);
    set @parent_count = (select count(*) from @parent_cols);

    if @child_count <> @parent_count
        throw 50000, N'create_foreign_key: child and parent column counts must match.', 1;

    if @child_db <> db_name() or @parent_db <> db_name()
        throw 50000, N'create_foreign_key: cross-database foreign keys are not supported.', 1;

    if @child_table_id is null
        throw 50001, N'create_foreign_key: child table does not exist.', 1;

    if @parent_table_id is null
        throw 50001, N'create_foreign_key: parent table does not exist.', 1;

    if exists
    (
        select 1
        from @child_cols c
        where not exists
        (
            select 1
            from sys.columns cc
            where cc.object_id = @child_table_id
                and cc.name = c.[column]
        )
    )
        throw 50000, N'create_foreign_key: a child column does not exist.', 1;

    if exists
    (
        select 1
        from @parent_cols p
        where not exists
        (
            select 1
            from sys.columns pc
            where pc.object_id = @parent_table_id
                and pc.name = p.[column]
        )
    )
        throw 50000, N'create_foreign_key: a parent column does not exist.', 1;

    -- The referenced columns must form a primary key or UNIQUE constraint.
    if not exists
    (
        select 1
        from sys.key_constraints kc
        where kc.parent_object_id = @parent_table_id
            and kc.type in (N'PK', N'UQ')
            and
            (
                select count(*)
                from sys.index_columns ic
                where ic.object_id = kc.parent_object_id
                    and ic.index_id = kc.unique_index_id
                    and ic.key_ordinal > 0
            ) = @parent_count
            and not exists
            (
                select 1
                from @parent_cols p
                where not exists
                (
                    select 1
                    from sys.index_columns ic
                        inner join sys.columns c
                            on c.object_id = ic.object_id
                            and c.column_id = ic.column_id
                    where ic.object_id = kc.parent_object_id
                        and ic.index_id = kc.unique_index_id
                        and ic.key_ordinal = p.ord
                        and c.name = p.[column]
                )
            )
    )
        throw 50000, N'create_foreign_key: parent columns must form a primary key or unique constraint.', 1;

    declare
        @child_col_list nvarchar(max),
        @parent_col_list nvarchar(max),
        @constraint_name sysname,
        @full_child_table nvarchar(1000),
        @full_parent_table nvarchar(1000);

    select @child_col_list = string_agg(convert(nvarchar(max), quotename([column])), N', ') within group (order by [ord])
    from @child_cols;

    select @parent_col_list = string_agg(convert(nvarchar(max), quotename([column])), N', ') within group (order by [ord])
    from @parent_cols;

    set @constraint_name = isnull(@name, N'FK_' + @child_table + N'_' + @parent_table);
    set @full_child_table = quotename(@child_schema) + N'.' + quotename(@child_table);
    set @full_parent_table = quotename(@parent_schema) + N'.' + quotename(@parent_table);

    declare
        @lock_resource nvarchar(255) =
            N'create_foreign_key:' + quotename(@child_db) + N'.' + quotename(@child_schema) + N'.' + quotename(@child_table),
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
                throw 50020, N'create_foreign_key: the caller transaction is not committable.', 1;

            save transaction create_foreign_key_savepoint;
            set @savepoint_created = 1;
        end;

        exec @lock_rc = sp_getapplock
            @Resource    = @lock_resource,
            @LockMode    = N'Exclusive',
            @LockOwner   = N'Transaction',
            @LockTimeout = @timeout;

        if @lock_rc < 0
            throw 50003, N'create_foreign_key: could not acquire lock within timeout.', 1;

        -- Find an existing FK with the same child + parent columns.
        declare
            @existing_name sysname,
            @existing_delete nvarchar(60),
            @existing_update nvarchar(60);

        select top (1)
            @existing_name = fk.name,
            @existing_delete = fk.delete_referential_action_desc,
            @existing_update = fk.update_referential_action_desc
        from sys.foreign_keys fk
        where fk.parent_object_id = @child_table_id
            and fk.referenced_object_id = @parent_table_id
            and
            (
                select count(*)
                from sys.foreign_key_columns ic
                where ic.constraint_object_id = fk.object_id
            ) = @child_count
            and not exists
            (
                select 1
                from @child_cols c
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
            )
            and not exists
            (
                select 1
                from @parent_cols p
                where not exists
                (
                    select 1
                    from sys.foreign_key_columns ic
                        inner join sys.columns pc
                            on pc.object_id = ic.referenced_object_id
                            and pc.column_id = ic.referenced_column_id
                    where ic.constraint_object_id = fk.object_id
                        and ic.constraint_column_id = p.ord
                        and pc.name = p.[column]
                )
            );

        declare
            @add_sql nvarchar(max),
            @drop_sql nvarchar(max),
            @status nvarchar(20),
            @detail nvarchar(max);

        declare
            @delete_sql nvarchar(20),
            @update_sql nvarchar(20);

        set @delete_sql = case @delete_rule
            when N'no_action'   then N'no action'
            when N'cascade'     then N'cascade'
            when N'set_null'    then N'set null'
            when N'set_default' then N'set default'
        end;

        set @update_sql = case @update_rule
            when N'no_action'   then N'no action'
            when N'cascade'     then N'cascade'
            when N'set_null'    then N'set null'
            when N'set_default' then N'set default'
        end;

        set @add_sql =
            N'alter table ' + @full_child_table
            + N' add constraint ' + quotename(@constraint_name)
            + N' foreign key (' + @child_col_list + N')'
            + N' references ' + @full_parent_table + N' (' + @parent_col_list + N')'
            + N' on delete ' + @delete_sql
            + N' on update ' + @update_sql;

        if @existing_name is null
        begin
            if @dry_run = 1
            begin
                set @status = N'DRY RUN';
                set @detail = @add_sql;
            end
            else
            begin
                exec sp_executesql @add_sql;

                set @status = N'CREATED';
                set @detail = N'foreign key created';
            end;
        end
        else
        begin
            declare
                @name_matches bit = case when @name is null or @name = @existing_name then 1 else 0 end,
                @delete_matches bit = case when @delete_sql = @existing_delete then 1 else 0 end,
                @update_matches bit = case when @update_sql = @existing_update then 1 else 0 end;

            if @name_matches = 1 and @delete_matches = 1 and @update_matches = 1
            begin
                set @status = N'NO CHANGE';
                set @detail = N'foreign key already matches spec';
            end
            else
            begin
                set @drop_sql = N'alter table ' + @full_child_table + N' drop constraint ' + quotename(@existing_name) + N';';

                if @dry_run = 1
                begin
                    set @status = N'DRY RUN';
                    set @detail = @drop_sql + char(13) + char(10) + @add_sql;
                end
                else
                begin
                    exec sp_executesql @drop_sql;
                    exec sp_executesql @add_sql;

                    set @status = N'ALTERED';
                    set @detail = N'foreign key updated';
                end;
            end;
        end;

        if @started_transaction = 1
            commit transaction;

        select status = @status, detail = @detail;
    end try
    begin catch
        if @started_transaction = 1
        begin
            if xact_state() <> 0
                rollback transaction;
        end
        else if @savepoint_created = 1 and xact_state() = 1
        begin
            rollback transaction create_foreign_key_savepoint;
        end;

        throw;
    end catch;
end;
go

/* =============================================
   $(SchemaName).create_fk
   =============================================
   Thin wrapper; all behavior and errors are those of $(SchemaName).create_foreign_key.

   Example:
     exec $(SchemaName).create_fk @spec = N'{
       "child":  "sales.OrderDetails.OrderId",
       "parent": "sales.Orders.Id"
     }';
   ============================================= */
create or alter procedure $(SchemaName).create_fk
    @spec nvarchar(max)
as
begin
    set nocount on;

    exec $(SchemaName).create_foreign_key @spec
end
go