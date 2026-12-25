/*=============================================
  $(SchemaName).drop_table
  =============================================

  Drops a table (and, as needed, its incoming foreign keys) from a JSON
  specification. Idempotent: a missing table is a silent no-op.

  Input (@spec nvarchar(max)):
    {
      "name":                      "sales.Products", -- required, table reference
      "dropFk":                    true,             -- optional, default true
      "dropData":                  false,            -- optional, default false
      "allowLogicalDependencies":  false,            -- optional, default false
      "dryRun":                    false,            -- optional
      "timeout":                   10000             -- optional
    }

  Result: one row (status, detail).
    status  'DROPPED' | 'NO CHANGE' | 'DRY RUN'
    detail  human summary, or the SQL for a dry run.

  Notes:
    - A missing table is a silent no-op ('NO CHANGE').
    - Cross-database references are not supported.
    - Incoming foreign keys are dropped first only when "dropFk" is true;
      otherwise the call is refused. Outgoing foreign keys disappear with
      the table and are not dropped separately.
    - A nonempty table is dropped only when "dropData" is true.
    - Schema-bound dependencies and security policies always prevent the drop.
    - Logical dependencies (for example, non-schema-bound views and modules)
      prevent the drop unless "allowLogicalDependencies" is true.
    - Owns a transaction and an application lock on the table; inside a
      caller-owned transaction it uses a savepoint.

  Raises:
    50000  invalid @spec (bad JSON, missing/invalid name, cross-database
           name), security policy present, schema-bound dependencies present,
           logical dependencies present without allowLogicalDependencies,
           table contains data without dropData, incoming FKs present
           without dropFk
    50003  could not acquire app-lock within timeout
    50020  caller transaction is not committable

  Examples:
    exec $(SchemaName).drop_table @spec = N'{
      "name": "sales.Products"
    }';

    exec $(SchemaName).drop_table @spec = N'{
      "name": "sales.Products",
      "dropFk": true,
      "dropData": true,
      "dryRun": true
    }';

  Depends on:
    $(SchemaName)._validate_json_spec
    $(SchemaName).is_empty
    $(SchemaName).parse_table_name
    $(SchemaName).table_dependencies
============================================= */
create or alter procedure $(SchemaName).drop_table
    @spec nvarchar(max)
as
begin
    set nocount on;
    set xact_abort off;

    declare
        @table_ref  nvarchar(1035),
        @drop_fk    bit = 1,
        @drop_data  bit = 0,
        @allow_logical_dependencies bit = 0,
        @dry_run    bit = 0,
        @timeout    int = 10000,
        @vjr        int,
        @_spec      nvarchar(max);

    exec @vjr = $(SchemaName)._validate_json_spec N'drop_table', N'object', @spec, @_spec out;

    if @vjr = 0
        return;

    select
        @table_ref = j.[name],
        @drop_fk = isnull(try_cast(json_value(@_spec, N'$.dropFk') as bit), 1),
        @drop_data = isnull(try_cast(json_value(@_spec, N'$.dropData') as bit), 0),
        @allow_logical_dependencies = isnull(try_cast(json_value(@_spec, N'$.allowLogicalDependencies') as bit), 0),
        @dry_run = isnull(try_cast(json_value(@_spec, N'$.dryRun') as bit), 0),
        @timeout = isnull(try_cast(json_value(@_spec, N'$.timeout') as int), 10000)
    from openjson(@_spec)
    with
    (
        [name] nvarchar(1035) N'$.name'
    ) j;

    if $(SchemaName).is_empty(@table_ref) = 1
        throw 50000, N'drop_table: "name" is required.', 1;

    declare
        @db sysname,
        @schema sysname,
        @table sysname,
        @table_id int;

    select
        @table_id = p.[object_id],
        @db = p.[db],
        @schema = p.[schema],
        @table = p.[table]
    from $(SchemaName).parse_table_name(@table_ref) p;

    if @schema is null or @table is null
        throw 50000, N'drop_table: invalid table reference.', 1;

    if @db <> db_name()
        throw 50000, N'drop_table: cross-database table references are not supported.', 1;

    if @table_id is null
    begin
        select status = N'NO CHANGE', detail = N'table does not exist';
        return;
    end;

    declare
        @full_table nvarchar(1000) = quotename(@schema) + N'.' + quotename(@table),
        @lock_resource nvarchar(255) =
            N'drop_table:' + quotename(@db) + N'.' + quotename(@schema) + N'.' + quotename(@table),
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
                throw 50020, N'drop_table: the caller transaction is not committable.', 1;

            save transaction drop_table_savepoint;
            set @savepoint_created = 1;
        end;

        exec @lock_rc = sp_getapplock
            @Resource    = @lock_resource,
            @LockMode    = N'Exclusive',
            @LockOwner   = N'Transaction',
            @LockTimeout = @timeout;

        if @lock_rc < 0
            throw 50003, N'drop_table: could not acquire lock within timeout.', 1;

        -- The table may have been dropped while this call was waiting for the lock.
        if not exists (select 1 from sys.tables where object_id = @table_id)
        begin
            if @started_transaction = 1
                commit transaction;

            select status = N'NO CHANGE', detail = N'table does not exist';
            return;
        end;

        -- Inspect catalog-discoverable dependencies.
        declare @deps table
        (
            dependency      nvarchar(1000),
            type_name            nvarchar(64),
            dependency_type nvarchar(10),
            direction       nvarchar(16),
            is_schema_bound bit
        );

        insert into @deps
        (
            dependency,
            type_name,
            dependency_type,
            direction,
            is_schema_bound
        )
        select
            dependency,
            type_name,
            dependency_type,
            direction,
            is_schema_bound
        from $(SchemaName).table_dependencies(@full_table, null);

        -- Security policies can affect access to the table and may be shared
        -- or independently managed. Never remove them implicitly.
        if exists (select 1 from @deps where type_name = N'security policy')
            throw 50000, N'drop_table: the table has a security policy; remove or alter the policy explicitly before dropping the table.', 1;

        -- Schema-bound references prevent drop table regardless of the
        -- allowLogicalDependencies option.
        if exists
        (
            select 1
            from @deps
            where is_schema_bound = 1
                and type_name in (N'view', N'module')
        )
            throw 50000, N'drop_table: the table has schema-bound dependencies; remove them explicitly before dropping the table.', 1;

        -- Non-schema-bound references may become invalid after the drop.
        if @allow_logical_dependencies = 0
            and exists (select 1 from @deps where dependency_type = N'logical')
            throw 50000, N'drop_table: the table has logical dependencies; pass "allowLogicalDependencies": true to proceed.', 1;

        -- Refuse to discard rows unless explicitly allowed.
        if @drop_data = 0
        begin
            declare @has_data bit = 0;
            declare @check_sql nvarchar(max) =
                N'select @h = case when exists (select 1 from ' + @full_table
                + N') then 1 else 0 end;';

            exec sp_executesql @check_sql, N'@h bit output', @h = @has_data output;

            if @has_data = 1
                throw 50000, N'drop_table: table contains data; pass "dropData": true to drop it.', 1;
        end;

        -- Only incoming foreign keys must be removed explicitly. Outgoing
        -- foreign keys are owned by this table and disappear with it.
        declare @fks table
        (
            constraint_name sysname not null,
            child_schema    sysname not null,
            child_table     sysname not null
        );

        insert into @fks
        (
            constraint_name,
            child_schema,
            child_table
        )
        select
            fk.name,
            object_schema_name(fk.parent_object_id),
            object_name(fk.parent_object_id)
        from sys.foreign_keys fk
        where fk.referenced_object_id = @table_id
            and fk.parent_object_id <> @table_id;

        -- Self-referencing FKs are also removed before dropping the table.
        insert into @fks
        (
            constraint_name,
            child_schema,
            child_table
        )
        select
            fk.name,
            object_schema_name(fk.parent_object_id),
            object_name(fk.parent_object_id)
        from sys.foreign_keys fk
        where fk.referenced_object_id = @table_id
            and fk.parent_object_id = @table_id;

        if exists (select 1 from @fks) and @drop_fk = 0
            throw 50000, N'drop_table: other tables have foreign keys referencing this table; pass "dropFk": true to drop them.', 1;

        -- Build the DDL: incoming/self-referencing FKs, then the table.
        declare @sql nvarchar(max) = N'';

        if @drop_fk = 1
        begin
            select @sql +=
                N'alter table ' + quotename(child_schema) + N'.' + quotename(child_table)
                + N' drop constraint ' + quotename(constraint_name) + N';'
                + char(13) + char(10)
            from @fks;
        end;

        set @sql += N'drop table ' + @full_table + N';';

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

        select status = N'DROPPED', detail = N'table dropped';
    end try
    begin catch
        if @started_transaction = 1
        begin
            if xact_state() <> 0
                rollback transaction;
        end
        else if @savepoint_created = 1 and xact_state() = 1
        begin
            rollback transaction drop_table_savepoint;
        end;

        throw;
    end catch;
end;
go
