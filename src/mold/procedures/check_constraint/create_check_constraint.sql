-- =============================================
-- $(SchemaName).create_check_constraint
-- =============================================
-- Creates or converges a CHECK constraint on a table from a JSON
-- specification. Idempotent: re-running the same @spec is safe.
--
-- Input:
--   @spec nvarchar(max)  JSON specification (see "JSON spec" below).
--
-- JSON spec:
--   {
--     "name":                "CK_products_price",  -- optional (see default below)
--     "table":               "products",           -- required: Tbl | Schema.Tbl | Db.Schema.Tbl
--     "definition":          "[price] > 0",        -- required, non-empty raw CHECK expression
--     "disabled":            false,                -- optional; create/target a disabled constraint
--     "not_for_replication": false,                -- optional; emit CHECK NOT FOR REPLICATION
--     "rebuild":             false,                -- optional; force drop + add
--     "dryRun":              false,                -- optional
--     "timeout":             10000                 -- optional, app-lock timeout ms
--   }
--
--   Default name: CK_<table>_<8 hex chars of SHA2_256(
--   _normalize_check_constraint(definition))>. When that base is longer than
--   128 chars it becomes left(base, 119) + '_' + the 8 hex chars.
--
-- Result: one row (status, detail).
--   status  'CREATED' | 'ALTERED' | 'NO CHANGE' | 'DRY RUN'
--   detail  human summary, or the SQL for a dry run.
--
-- Notes:
--   - Generated DDL:
--       alter table <full_table> with check add constraint <name>
--           check [not for replication ](<definition>);
--     when "disabled": true one more statement follows on the next line:
--       alter table <full_table> nocheck constraint <name>;
--     A converge emits "alter table <full_table> drop constraint <name>;"
--     followed by those create statements.
--   - The current state is read in ONE catalog query (sys.check_constraints)
--     by parent_object_id and name.
--   - Absent constraint    -> create (CREATED, or DRY RUN with the SQL).
--   - Present & identical  -> NO CHANGE (unless "rebuild": true).
--   - Present & different  -> drop constraint + re-add, in the same
--     transaction (ALTERED, or DRY RUN with the SQL).
--   - An object already using the name on the table (another constraint or
--     an index) blocks the create with 50010.
--   - Temp tables ("table": "#t") are supported: their catalogs are read from
--     tempdb and the DDL targets "tempdb.<schema>.<table>".
--   - Compared attributes: the definition (after
--     _normalize_check_constraint), "disabled" (is_disabled) and
--     "not_for_replication" (is_not_for_replication). For an enabled
--     constraint the constraint must also be trusted (is_not_trusted = 0),
--     so an enabled but untrusted constraint is re-created as trusted.
--   - A disabled constraint is untrusted by definition, so is_not_trusted is
--     ignored when "disabled": true.
--   - "rebuild": true forces the drop + re-add even when unchanged.
--
-- Raises:
--   50000  invalid @spec (bad JSON, missing/empty "table", supplied but empty
--          "name", missing/non-string/empty "definition")
--   50001  target table does not exist
--   50003  could not acquire the app lock within timeout
--   50010  an object on the table already uses the name; drop it manually
--   50020  caller transaction is not committable
--
-- Depends on:
--      $(SchemaName)._validate_json_spec
--      $(SchemaName).is_empty
--      $(SchemaName).parse_table_name
--      $(SchemaName)._normalize_check_constraint
--      $(SchemaName).check_constraint_equals
--
-- Examples:
--   exec $(SchemaName).create_check_constraint @spec = N'{
--       "name": "CK_products_price",
--       "table": "products",
--       "definition": "[price] > 0"
--   }';
--
--   exec $(SchemaName).create_check_constraint @spec = N'{
--       "table": "sales.Products",
--       "definition": "([price] > 0 and [price] < 10000)",
--       "dryRun": true
--   }';
-- =============================================
create or alter procedure $(SchemaName).create_check_constraint
    @spec nvarchar(max)
as
begin
    set nocount on;
    set xact_abort off;

    ------------------------------------------------------------------
    -- 1. Parse @spec
    ------------------------------------------------------------------
    declare
        @name                sysname,
        @table               nvarchar(1000),
        @definition          nvarchar(max),
        @disabled            bit,
        @not_for_replication bit,
        @rebuild             bit,
        @dry_run             bit,
        @timeout             int,
        @vjr                 int,
        @_spec               nvarchar(max);

    exec @vjr = $(SchemaName)._validate_json_spec N'create_check_constraint', N'object', @spec, @_spec out;

    if @vjr = 0
        return;

    -- A scalar-typed OpenJSON column yields null for a JSON array or object,
    -- which is exactly the "definition must be a string" check.
    select
        @name                = j.[name],
        @table               = j.[table],
        @definition          = j.[definition],
        @disabled            = isnull(try_cast(json_value(@_spec, N'$.disabled') as bit), 0),
        @not_for_replication = isnull(try_cast(json_value(@_spec, N'$.not_for_replication') as bit), 0),
        @rebuild             = isnull(try_cast(json_value(@_spec, N'$.rebuild') as bit), 0),
        @dry_run             = isnull(try_cast(json_value(@_spec, N'$.dryRun') as bit), 0),
        @timeout             = isnull(try_cast(json_value(@_spec, N'$.timeout') as int), 10000)
    from openjson(@_spec)
    with
    (
        [name]       sysname        N'$.name',
        [table]      nvarchar(1000) N'$.table',
        [definition] nvarchar(max)  N'$.definition'
    ) j;

    if $(SchemaName).is_empty(@table) = 1
        throw 50000, N'create_check_constraint: "table" is required.', 1;

    if @name is not null and $(SchemaName).is_empty(@name) = 1
        throw 50000, N'create_check_constraint: "name" cannot be empty.', 1;

    if $(SchemaName).is_empty(@definition) = 1
        throw 50000, N'create_check_constraint: "definition" must be a non-empty string.', 1;

    ------------------------------------------------------------------
    -- 2. Resolve table
    ------------------------------------------------------------------
    declare @db sysname, @schema sysname, @tbl sysname, @table_id int;

    select
        @table_id = p.[object_id],
        @db       = p.[db],
        @schema   = p.[schema],
        @tbl      = p.[table]
    from $(SchemaName).parse_table_name(@table) p;

    -- A temp table's object_id is allocated in tempdb; its catalogs must be
    -- read from there, not from the current database.
    declare @is_temp bit = case when @db = N'tempdb' then 1 else 0 end;

    if @db is null set @db = db_name();
    if @schema is null set @schema = N'dbo';

    if @table_id is null
        throw 50001, N'create_check_constraint: target table does not exist.', 1;

    declare @full_table nvarchar(1000) =
        case
            when @is_temp = 1
                then N'tempdb.' + quotename(@schema) + N'.' + quotename(@tbl)
            else quotename(@schema) + N'.' + quotename(@tbl)
        end;

    declare @catalog_prefix nvarchar(20) =
        case when @is_temp = 1 then N'tempdb.' else N'' end;

    ------------------------------------------------------------------
    -- 3. Default name + DDL
    ------------------------------------------------------------------
    if @name is null
    begin
        declare
            @hash_suffix varchar(8) = right(
                convert(varchar(64), hashbytes(
                    'SHA2_256',
                    $(SchemaName)._normalize_check_constraint(@definition)), 2),
                8),
            @name_base   nvarchar(500);

        set @name_base = N'CK_' + @tbl + N'_' + @hash_suffix;

        if len(@name_base) <= 128
            set @name = @name_base;
        else
            set @name = left(@name_base, 119) + N'_' + @hash_suffix;
    end;

    declare @ddl_create nvarchar(max) =
        N'alter table ' + @full_table
        + N' with check add constraint ' + quotename(@name)
        + N' check '
        + case when @not_for_replication = 1 then N'not for replication ' else N'' end
        + N'(' + @definition + N');';

    if @disabled = 1
        set @ddl_create += char(13) + char(10)
            + N'alter table ' + @full_table + N' nocheck constraint ' + quotename(@name) + N';';

    -- A constraint is converged by dropping and re-adding it inside the same
    -- transaction, so a failed re-add rolls back to the original constraint.
    declare @ddl_converge nvarchar(max) =
        N'alter table ' + @full_table + N' drop constraint ' + quotename(@name) + N';'
        + char(13) + char(10) + @ddl_create;

    ------------------------------------------------------------------
    -- 4. Applock + transaction
    ------------------------------------------------------------------
    declare @lock_resource nvarchar(255) =
        N'create_check_constraint:' + quotename(@db) + N'.' + quotename(@schema) + N'.' + quotename(@tbl);

    declare @lock_rc int,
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
                throw 50020, N'create_check_constraint: the caller transaction is not committable.', 1;

            save transaction cck_savepoint;
            set @savepoint_created = 1;
        end;

        exec @lock_rc = sp_getapplock
            @Resource    = @lock_resource,
            @LockMode    = N'Exclusive',
            @LockOwner   = N'Transaction',
            @LockTimeout = @timeout;

        if @lock_rc < 0
            throw 50003, N'create_check_constraint: could not acquire lock within timeout.', 1;

        ------------------------------------------------------------------
        -- 5. Read the existing state (ONE query, under the lock)
        ------------------------------------------------------------------
        if object_id(N'tempdb..#create_check_constraint_existing') is not null
            drop table #create_check_constraint_existing;

        create table #create_check_constraint_existing
        (
            is_disabled            bit,
            is_not_trusted         bit,
            is_not_for_replication bit,
            [definition]           nvarchar(max)
        );

        declare @existing_query nvarchar(max) =
            N'insert #create_check_constraint_existing
            select
                is_disabled            = c.is_disabled,
                is_not_trusted         = c.is_not_trusted,
                is_not_for_replication = c.is_not_for_replication,
                [definition]           = c.[definition]
            from ' + @catalog_prefix + N'sys.check_constraints c
            where c.parent_object_id = @table_id
              and c.name = @name;';

        exec sp_executesql @existing_query,
                N'@table_id int, @name sysname',
                @table_id = @table_id,
                @name = @name;

        -- Any object on the table (constraint, or a plain index -- indexes
        -- are not rows in sys.objects) already using the name blocks a create.
        declare @collision_query nvarchar(max) =
            N'select @collision_count =
            (
                select count(*)
                from ' + @catalog_prefix + N'sys.objects o
                where o.parent_object_id = @table_id
                  and o.name = @name
            )
            + (
                select count(*)
                from ' + @catalog_prefix + N'sys.indexes i
                where i.object_id = @table_id
                  and i.name = @name
                  and i.index_id > 0
            );';

        declare @collision_count int;

        exec sp_executesql @collision_query,
                N'@table_id int, @name sysname, @collision_count int output',
                @table_id = @table_id,
                @name = @name,
                @collision_count = @collision_count output;

        ------------------------------------------------------------------
        -- 6. Create path
        ------------------------------------------------------------------
        if not exists (select 1 from #create_check_constraint_existing)
        begin
            if @collision_count > 0
                throw 50010, N'create_check_constraint: an object with that name already exists on the table; drop it manually first.', 1;

            if @dry_run = 1
            begin
                if @started_transaction = 1
                    commit transaction;

                select status = N'DRY RUN', detail = @ddl_create;
                return;
            end;

            exec sp_executesql @ddl_create;

            if @started_transaction = 1
                commit transaction;

            select status = N'CREATED', detail = N'check constraint created';
            return;
        end;

        ------------------------------------------------------------------
        -- 7. Converge path
        ------------------------------------------------------------------
        declare
            @ex_is_disabled            bit,
            @ex_is_not_trusted         bit,
            @ex_is_not_for_replication bit,
            @ex_definition             nvarchar(max),
            @diff                      bit = 0;

        select
            @ex_is_disabled            = is_disabled,
            @ex_is_not_trusted         = is_not_trusted,
            @ex_is_not_for_replication = is_not_for_replication,
            @ex_definition             = [definition]
        from #create_check_constraint_existing;

        if $(SchemaName).check_constraint_equals(@ex_definition, @definition) = 0
            set @diff = 1;

        if isnull(@ex_is_disabled, 0) <> @disabled
            or isnull(@ex_is_not_for_replication, 0) <> @not_for_replication
            set @diff = 1;

        -- An enabled constraint must be trusted; a disabled one is untrusted
        -- by definition, so is_not_trusted is ignored when disabled = 1.
        if @disabled = 0 and isnull(@ex_is_not_trusted, 0) = 1
            set @diff = 1;

        if @rebuild = 0 and @diff = 0 and @dry_run = 0
        begin
            if @started_transaction = 1
                commit transaction;

            select status = N'NO CHANGE', detail = N'check constraint already matches spec';
            return;
        end;

        if @dry_run = 1
        begin
            if @started_transaction = 1
                commit transaction;

            select status = N'DRY RUN', detail = @ddl_converge;
            return;
        end;

        exec sp_executesql @ddl_converge;

        if @started_transaction = 1
            commit transaction;

        select
            status = N'ALTERED',
            detail = case when @diff = 1 then N'check constraint updated' else N'check constraint rebuilt' end;
    end try
    begin catch
        if @started_transaction = 1
        begin
            if xact_state() <> 0
                rollback transaction;
        end
        else if @savepoint_created = 1 and xact_state() = 1
        begin
            rollback transaction cck_savepoint;
        end;

        throw;
    end catch;
end;
go

-- =============================================
-- $(SchemaName).create_cc
-- =============================================
-- Alias for $(SchemaName).create_check_constraint.
--
-- Notes:
--   - Thin wrapper; all behavior and errors are those of
--     $(SchemaName).create_check_constraint.
--
-- Examples:
--   exec $(SchemaName).create_cc @spec = N'{
--       "name": "CK_products_price",
--       "table": "products",
--       "definition": "[price] > 0"
--   }';
-- =============================================
create or alter procedure $(SchemaName).create_cc
    @spec nvarchar(max)
as
begin
    set nocount on;

    exec $(SchemaName).create_check_constraint @spec
end
go