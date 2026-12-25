-- =============================================
-- $(SchemaName).create_primary_key
-- =============================================
-- Creates or converges the PRIMARY KEY of a table from a JSON specification.
-- Idempotent: re-running the same @spec is safe.
--
-- A table has at most ONE primary key, so the primary key is identified by
-- the TABLE, not by its constraint name. A supplied "name" is compared as a
-- regular attribute: when it differs the constraint is renamed by dropping
-- and re-adding it; when "name" is omitted the existing name is kept as-is.
--
-- Input (@spec nvarchar(max)):
/*
   {
     "name":       "PK_products_id",    -- optional (see default below)
     "table":      "products",          -- required: Tbl | Schema.Tbl | Db.Schema.Tbl
     "columns":    [ "id" ],            -- required, non-empty; each entry is a
                                        --   name or {"name":..., "sort":"asc|desc"}
     "clustered":  true,                -- optional, default true
     "filegroup":  "primary",           -- optional; omit to inherit the table's filegroup
     "rebuild":    false,               -- optional; force drop+add when unchanged
     "dryRun":     false,               -- optional
     "timeout":    10000,               -- optional, app-lock timeout ms
     "options": {
       "fillfactor": 0,                 -- 0 = server default
       "pad_index": false,
       "statistics_norecompute": false,
       "sort_in_tempdb": false,
       "ignore_dup_key": false,
       "online": false,
       "allow_row_locks": true,
       "allow_page_locks": true,
       "optimize_for_sequential_key": false,
       "data_compression": "NONE"       -- NONE (default) | ROW | PAGE; NONE omits the clause
     }
   }
*/
--
--   Default name: PK_<table>_<col1>X<col2>... (truncated to 128 chars with a
--   '_' + 8 hex chars of HASHBYTES('SHA2_256', <base>) suffix when too long).
--
--   Generated DDL:
--     alter table <schema>.<table> add constraint <name> primary key
--     [clustered|nonclustered] (<key list>) [with (<options>)] [on <filegroup>];
--   A converge emits "alter table ... drop constraint <old name>;" followed by
--   that same add statement, in the same transaction (DROP_EXISTING is not a
--   valid alter-table add-constraint option).
--
-- Result: one row (status, detail).
--   status  'CREATED' | 'ALTERED' | 'NO CHANGE' | 'DRY RUN'
--   detail  human summary, or the SQL for a dry run.
--
-- Behavior:
--   - The existing state is read with primary_key_info(@table) under the app
--     lock. Absent primary key -> create (CREATED, or DRY RUN with the SQL).
--   - Present & identical -> NO CHANGE (unless "rebuild": true).
--   - Present & different -> drop constraint + add constraint, in the same
--     transaction (ALTERED, or DRY RUN with the SQL).
--   - When "name" is omitted, the existing constraint name is preserved on
--     the converge path: the primary key is not renamed just because its
--     key columns or options changed.
--
-- Convergence notes:
--   - Compared attributes: key columns and their sort order, clustered-ness
--     (refused, see below), FILLFACTOR (existing 0 => 100), PAD_INDEX,
--     IGNORE_DUP_KEY, ALLOW_ROW_LOCKS, ALLOW_PAGE_LOCKS,
--     OPTIMIZE_FOR_SEQUENTIAL_KEY, STATISTICS_NORECOMPUTE, DATA_COMPRESSION,
--     the filegroup when supplied, is_disabled, and "name" when supplied.
--   - A clustered-ness mismatch is refused (50010) rather than converged: a
--     drop + re-add would silently decide the table's clustering.
--   - A foreign key that references the primary key blocks a converge (50010)
--     before the drop is attempted.
--   - The build-time-only options -- "sort_in_tempdb" and "online" -- are not
--     stored by SQL Server, so they are applied only when the constraint is
--     created or rebuilt; they never, by themselves, trigger a rebuild.
--   - "data_compression": "NONE" is the default and means "no compression,
--     do not specify it"; it does not participate in convergence. ROW and
--     PAGE are compared and applied on create/rebuild.
--   - "rebuild": true forces the drop + re-add even when unchanged.
--
-- Raises:
--   50000  invalid @spec (missing table/columns, bad option, bad enum,
--          invalid sort order, unknown / duplicate / nullable key column, ...)
--   50001  target table does not exist
--   50003  could not acquire app lock within timeout
--   50010  cannot converge: clustered-ness differs, the requested name is
--          already taken on the table, or a foreign key references the PK
--   50011  the table already has a clustered index (clustered PK requested)
--   50020  caller transaction is not committable
--
-- Examples:
/*
   exec $(SchemaName).create_primary_key @spec = N'{
     "table": "sales.Products",
     "columns": [ "Id" ]
   }';

   exec $(SchemaName).create_primary_key @spec = N'{
     "name": "PK_Products_Tenant_Code",
     "table": "sales.Products",
     "columns": [
       "TenantId",
       { "name": "Code", "sort": "desc" }
     ],
     "clustered": false
   }';
*/
--
-- Depends on:
--      $(SchemaName)._validate_json_spec
--      $(SchemaName).is_empty
--      $(SchemaName).parse_table_name
--      $(SchemaName)._index_column_info
--      $(SchemaName)._is_sql_server_2019_up
--      $(SchemaName).primary_key_info
-- =============================================
create or alter procedure $(SchemaName).create_primary_key
    @spec nvarchar(max)
as
begin
    set nocount on;
    set xact_abort off;

    ------------------------------------------------------------------
    -- 1. Parse @spec
    ------------------------------------------------------------------
    declare
        @name          sysname,
        @table         nvarchar(1000),
        @clustered     bit,
        @filegroup     sysname,
        @rebuild       bit,
        @dry_run       bit,
        @timeout       int,
        @name_supplied bit;

    declare
        @fillfactor         int,
        @pad_index          bit,
        @stats_norecompute  bit,
        @sort_tempdb        bit,
        @ignore_dup_key     bit,
        @online             bit,
        @allow_row_locks    bit,
        @allow_page_locks   bit,
        @opt_seq_key        bit,
        @data_compression   nvarchar(10),
        @vjr                int,
        @_spec              nvarchar(max);

    exec @vjr = $(SchemaName)._validate_json_spec N'create_primary_key', N'object', @spec, @_spec out;

    if @vjr = 0
        return;

    select
        @name      = j.[name],
        @table     = j.[table],
        @clustered = isnull(j.[clustered], 1),
        @filegroup = j.[filegroup],
        @rebuild   = isnull(try_cast(json_value(@_spec, N'$.rebuild') as bit), 0),
        @dry_run   = isnull(try_cast(json_value(@_spec, N'$.dryRun')  as bit), 0),
        @timeout   = isnull(try_cast(json_value(@_spec, N'$.timeout') as int), 10000)
    from openjson(@_spec)
    with
    (
        [name]      sysname        N'$.name',
        [table]     nvarchar(1000) N'$.table',
        [clustered] bit            N'$.clustered',
        [filegroup] sysname        N'$.filegroup'
    ) j;

    set @name_supplied = case when @name is null then 0 else 1 end;

    select
        @fillfactor        = isnull(try_cast(json_value(@_spec, N'$.options.fillfactor') as int), 0),
        @pad_index         = isnull(try_cast(json_value(@_spec, N'$.options.pad_index') as bit), 0),
        @stats_norecompute = isnull(try_cast(json_value(@_spec, N'$.options.statistics_norecompute') as bit), 0),
        @sort_tempdb       = isnull(try_cast(json_value(@_spec, N'$.options.sort_in_tempdb') as bit), 0),
        @ignore_dup_key    = isnull(try_cast(json_value(@_spec, N'$.options.ignore_dup_key') as bit), 0),
        @online            = isnull(try_cast(json_value(@_spec, N'$.options.online') as bit), 0),
        @allow_row_locks   = isnull(try_cast(json_value(@_spec, N'$.options.allow_row_locks') as bit), 1),
        @allow_page_locks  = isnull(try_cast(json_value(@_spec, N'$.options.allow_page_locks') as bit), 1),
        @opt_seq_key       = isnull(try_cast(json_value(@_spec, N'$.options.optimize_for_sequential_key') as bit), 0),
        @data_compression  = isnull(json_value(@_spec, N'$.options.data_compression'), N'NONE');

    if $(SchemaName).is_empty(@table) = 1
        throw 50000, N'create_primary_key: "table" is required.', 1;

    if @name is not null and $(SchemaName).is_empty(@name) = 1
        throw 50000, N'create_primary_key: "name" cannot be empty.', 1;

    -- "columns" must be a (non-empty) JSON array; a plain string is not.
    if json_query(@_spec, N'$.columns') is null
        or left(ltrim(json_query(@_spec, N'$.columns')), 1) <> N'['
        throw 50000, N'create_primary_key: "columns" must be a non-empty array.', 1;

    if not exists (select 1 from openjson(@_spec, N'$.columns'))
        throw 50000, N'create_primary_key: "columns" must be a non-empty array.', 1;

    ------------------------------------------------------------------
    -- 2. Validate option values
    ------------------------------------------------------------------
    if upper(@data_compression) not in (N'NONE', N'ROW', N'PAGE')
        throw 50000, N'create_primary_key: "options.data_compression" must be NONE, ROW, or PAGE.', 1;

    if @fillfactor <> 0 and (@fillfactor < 1 or @fillfactor > 100)
        throw 50000, N'create_primary_key: "options.fillfactor" must be between 1 and 100, or 0 for the server default.', 1;

    ------------------------------------------------------------------
    -- 3. Resolve table
    ------------------------------------------------------------------
    declare @db sysname, @schema sysname, @tbl sysname, @table_id int;

    select
        @table_id = p.[object_id],
        @db       = p.[db],
        @schema   = p.[schema],
        @tbl      = p.[table]
    from $(SchemaName).parse_table_name(@table) p;

    if @db is null set @db = db_name();
    if @schema is null set @schema = N'dbo';

    if @table_id is null
        throw 50001, N'create_primary_key: target table does not exist.', 1;

    declare @full_table nvarchar(1000) = quotename(@schema) + N'.' + quotename(@tbl);

    ------------------------------------------------------------------
    -- 4. Parse and validate the key columns
    ------------------------------------------------------------------
    declare @key_cols table (ord int, name sysname, is_desc bit, is_nullable bit);

    -- Validate sort order before parsing (the helper cannot raise).
    if exists
    (
        select 1
        from openjson(@_spec, N'$.columns') k
        cross apply $(SchemaName)._index_column_info(k.[value]) ci
        where ci.sort_order_valid = 0
    )
        throw 50000, N'create_primary_key: a key column has an invalid sort order (expected "asc" or "desc").', 1;

    insert @key_cols (ord, name, is_desc, is_nullable)
    select
        ord         = convert(int, k.[key]) + 1,
        name        = c.name,
        is_desc     = case when ci.sort_order = N'DESC' then 1 else 0 end,
        is_nullable = c.is_nullable
    from openjson(@_spec, N'$.columns') k
    cross apply $(SchemaName)._index_column_info(k.[value]) ci
    inner join sys.columns c
        on c.object_id = @table_id
       and c.name = ci.[name];

    if (select count(*) from @key_cols) <> (select count(*) from openjson(@_spec, N'$.columns'))
        throw 50000, N'create_primary_key: one or more key columns do not exist on the table.', 1;

    if (select count(*) from @key_cols) = 0
        throw 50000, N'create_primary_key: "columns" must be a non-empty array.', 1;

    if exists (select 1 from @key_cols group by name having count(*) > 1)
        throw 50000, N'create_primary_key: a key column is listed more than once.', 1;

    if exists (select 1 from @key_cols where is_nullable = 1)
        throw 50000, N'create_primary_key: a primary-key column cannot be nullable.', 1;

    ------------------------------------------------------------------
    -- 5. Build the column list + default name
    ------------------------------------------------------------------
    declare @key_list nvarchar(max);

    select @key_list = string_agg(
               convert(nvarchar(max), quotename(name) + case when is_desc = 1 then N' DESC' else N'' end),
               N', ') within group (order by ord)
    from @key_cols;

    if @name is null
    begin
        declare @base nvarchar(max);

        select @base = N'PK_' + @tbl + N'_' + string_agg(name, N'X') within group (order by ord)
        from @key_cols;

        if len(@base) <= 128
            set @name = @base;
        else
            set @name = left(@base, 119) + N'_'
                      + right(convert(varchar(64), hashbytes('SHA2_256', @base), 2), 8);
    end;

    ------------------------------------------------------------------
    -- 6. Build the with clause (only non-default options are emitted)
    ------------------------------------------------------------------
    declare @with_base nvarchar(max) = N'';

    -- Terms are collected without trailing separators, then joined, so the
    -- value can never be truncated by trimming a separator off the end.
    declare @with_terms table (ord int identity(1, 1), term nvarchar(200));

    if @fillfactor > 0
        insert @with_terms (term) values (N'FILLFACTOR = ' + convert(nvarchar(10), @fillfactor));
    if @pad_index = 1
        insert @with_terms (term) values (N'PAD_INDEX = on');
    if @stats_norecompute = 1
        insert @with_terms (term) values (N'STATISTICS_NORECOMPUTE = on');
    if @sort_tempdb = 1
        insert @with_terms (term) values (N'SORT_IN_TEMPDB = on');
    if @ignore_dup_key = 1
        insert @with_terms (term) values (N'IGNORE_DUP_KEY = on');
    if @online = 1
        insert @with_terms (term) values (N'ONLINE = on');
    if @allow_row_locks = 0
        insert @with_terms (term) values (N'ALLOW_ROW_LOCKS = off');
    if @allow_page_locks = 0
        insert @with_terms (term) values (N'ALLOW_PAGE_LOCKS = off');
    if @opt_seq_key = 1 and $(SchemaName)._is_sql_server_2019_up() = 1
        insert @with_terms (term) values (N'OPTIMIZE_FOR_SEQUENTIAL_KEY = on');

    -- DATA_COMPRESSION is only emitted for ROW / PAGE. NONE is the default
    -- and means "no compression, do not specify it", so it is omitted.
    if upper(@data_compression) in (N'ROW', N'PAGE')
        insert @with_terms (term) values (N'DATA_COMPRESSION = ' + upper(@data_compression));

    select @with_base = string_agg(convert(nvarchar(max), term), N', ') within group (order by ord)
    from @with_terms;

    ------------------------------------------------------------------
    -- 7. Build the DDL fragments
    ------------------------------------------------------------------
    declare @add_head nvarchar(max) =
        N'alter table ' + @full_table + N' add constraint ';

    declare @add_tail nvarchar(max) =
        N' primary key '
        + case when @clustered = 1 then N'clustered' else N'nonclustered' end
        + N' (' + @key_list + N')'
        + case when @with_base <> N'' then N' with (' + @with_base + N')' else N'' end
        + case when @filegroup is not null then N' on ' + quotename(@filegroup) else N'' end
        + N';';

    declare @ddl nvarchar(max) =
        @add_head + quotename(@name) + @add_tail;

    ------------------------------------------------------------------
    -- 8. Applock + transaction
    ------------------------------------------------------------------
    declare @lock_resource nvarchar(255) =
        N'create_primary_key:' + quotename(@db) + N'.' + quotename(@schema) + N'.' + quotename(@tbl);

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
                throw 50020, N'create_primary_key: the caller transaction is not committable.', 1;

            save transaction pkc_savepoint;
            set @savepoint_created = 1;
        end;

        exec @lock_rc = sp_getapplock
            @Resource    = @lock_resource,
            @LockMode    = N'Exclusive',
            @LockOwner   = N'Transaction',
            @LockTimeout = @timeout;

        if @lock_rc < 0
            throw 50003, N'create_primary_key: could not acquire lock within timeout.', 1;

        ------------------------------------------------------------------
        -- 9. Read the existing primary key (if any) under the lock
        ------------------------------------------------------------------
        declare @existing table
        (
            constraint_name                sysname,
            index_id                       int,
            [type]                         tinyint,
            is_disabled                    bit,
            key_columns                    nvarchar(max),
            fill_factor                    tinyint,
            is_padded                      bit,
            ignore_dup_key                 bit,
            allow_row_locks                bit,
            allow_page_locks               bit,
            optimize_for_sequential_key    bit,
            no_recompute                   bit,
            data_space_name                sysname,
            data_compression               sql_variant
        );

        insert @existing
        (
            constraint_name, index_id, [type], is_disabled, key_columns,
            fill_factor, is_padded, ignore_dup_key, allow_row_locks,
            allow_page_locks, optimize_for_sequential_key, no_recompute,
            data_space_name, data_compression
        )
        select
            constraint_name,
            index_id,
            [type],
            is_disabled,
            key_columns,
            fill_factor,
            is_padded,
            ignore_dup_key,
            allow_row_locks,
            allow_page_locks,
            optimize_for_sequential_key,
            no_recompute,
            data_space_name,
            data_compression
        from $(SchemaName).primary_key_info(@table);

        ------------------------------------------------------------------
        -- 10. create path
        ------------------------------------------------------------------
        if not exists (select 1 from @existing)
        begin
            -- A constraint or index with the derived/supplied name blocks the
            -- create: SQL Server would raise a generic 2714 instead.
            declare @collision_count int =
            (
                select count(*)
                from sys.objects o
                where o.parent_object_id = @table_id
                  and o.name = @name
            )
            + (
                select count(*)
                from sys.indexes i
                where i.object_id = @table_id
                  and i.name = @name
                  and i.index_id > 0
            );

            if @collision_count > 0
                throw 50010, N'create_primary_key: an object with that name already exists on the table; drop it manually first.', 1;

            if @clustered = 1
                and exists
                (
                    select 1
                    from sys.indexes i
                    where i.object_id = @table_id
                      and i.type = 1
                      and i.is_hypothetical = 0
                )
                throw 50011, N'create_primary_key: the table already has a clustered index.', 1;

            if @dry_run = 1
            begin
                if @started_transaction = 1
                    commit transaction;

                select status = N'DRY RUN', detail = @ddl;
                return;
            end;

            exec sp_executesql @ddl;

            if @started_transaction = 1
                commit transaction;

            select status = N'CREATED', detail = N'primary key created';
            return;
        end;

        ------------------------------------------------------------------
        -- 11. Converge path
        ------------------------------------------------------------------
        declare
            @ex_name        sysname,
            @ex_index_id    int,
            @ex_type        tinyint,
            @ex_is_disabled bit,
            @ex_keys        nvarchar(max),
            @ex_fillfactor  tinyint,
            @ex_is_padded   bit,
            @ex_ignore_dup  bit,
            @ex_allow_row   bit,
            @ex_allow_page  bit,
            @ex_opt_seq     bit,
            @ex_norecompute bit,
            @ex_space       sysname,
            @ex_compression sql_variant;

        select
            @ex_name        = constraint_name,
            @ex_index_id    = index_id,
            @ex_type        = [type],
            @ex_is_disabled = is_disabled,
            @ex_keys        = key_columns,
            @ex_fillfactor  = fill_factor,
            @ex_is_padded   = is_padded,
            @ex_ignore_dup  = ignore_dup_key,
            @ex_allow_row   = allow_row_locks,
            @ex_allow_page  = allow_page_locks,
            @ex_opt_seq     = optimize_for_sequential_key,
            @ex_norecompute = no_recompute,
            @ex_space       = data_space_name,
            @ex_compression = data_compression
        from @existing;

        if @ex_type not in (1, 2)
            throw 50010, N'create_primary_key: the existing primary key is not a clustered or nonclustered b-tree.', 1;

        if (@ex_type = 1 and @clustered = 0) or (@ex_type = 2 and @clustered = 1)
            throw 50010, N'create_primary_key: cannot change the primary key between clustered and nonclustered; drop it manually first.', 1;

        -- primary_key_info may expose DATA_COMPRESSION as the numeric catalog
        -- value or as its name; canonicalize both to ROW / PAGE.
        declare @ex_compression_text nvarchar(10) = convert(nvarchar(10), @ex_compression);
        declare @ex_compression_name nvarchar(10) =
            case
                when @ex_compression_text in (N'1', N'ROW')  then N'ROW'
                when @ex_compression_text in (N'2', N'PAGE') then N'PAGE'
            end;

        declare @spec_compression nvarchar(10) =
            case when upper(@data_compression) in (N'ROW', N'PAGE') then upper(@data_compression) end;

        declare @diff bit = 0;

        if lower(isnull(@ex_keys, N'')) <> lower(@key_list)
            or (@fillfactor > 0 and (case when @ex_fillfactor = 0 then 100 else @ex_fillfactor end) <> @fillfactor)
            or @ex_is_padded <> @pad_index
            or @ex_ignore_dup <> @ignore_dup_key
            or @ex_allow_row <> @allow_row_locks
            or @ex_allow_page <> @allow_page_locks
            or @ex_opt_seq <> @opt_seq_key
            or @ex_norecompute <> @stats_norecompute
            or (@spec_compression is not null and isnull(@ex_compression_name, N'') <> @spec_compression)
            or (@filegroup is not null and upper(isnull(@ex_space, N'')) <> upper(@filegroup))
            or @ex_is_disabled = 1
            or (@name_supplied = 1 and @ex_name <> @name)
            set @diff = 1;

        if @rebuild = 0 and @diff = 0
        begin
            if @started_transaction = 1
                commit transaction;

            select status = N'NO CHANGE', detail = N'primary key already matches spec';
            return;
        end;

        -- A referencing foreign key makes the drop impossible; refuse before
        -- touching the constraint (the re-add would fail anyway).
        if exists
        (
            select 1
            from sys.foreign_keys fk
            where fk.referenced_object_id = @table_id
              and fk.key_index_id = @ex_index_id
        )
            throw 50010, N'create_primary_key: a foreign key references this primary key; drop the foreign key before converging the primary key.', 1;

        declare @target_name sysname =
            case when @name_supplied = 1 then @name else @ex_name end;

        -- A rename must not collide with another constraint or index on the
        -- table: the re-add would raise a generic 2714 instead.
        if @name_supplied = 1 and @target_name <> @ex_name
            and (
                exists
                (
                    select 1
                    from sys.objects o
                    where o.parent_object_id = @table_id
                      and o.name = @target_name
                )
                or exists
                (
                    select 1
                    from sys.indexes i
                    where i.object_id = @table_id
                      and i.name = @target_name
                      and i.index_id > 0
                )
            )
            throw 50010, N'create_primary_key: an object with the requested name already exists on the table; drop it manually first.', 1;

        declare @ddl_converge nvarchar(max) =
            N'alter table ' + @full_table + N' drop constraint ' + quotename(@ex_name) + N';'
            + char(13) + char(10)
            + @add_head + quotename(@target_name) + @add_tail;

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
            detail = case when @diff = 1 then N'primary key updated' else N'primary key rebuilt' end;
    end try
    begin catch
        if @started_transaction = 1
        begin
            if xact_state() <> 0
                rollback transaction;
        end
        else if @savepoint_created = 1 and xact_state() = 1
        begin
            rollback transaction pkc_savepoint;
        end;

        throw;
    end catch;
end;
go

/* =============================================
   $(SchemaName).create_pk
   =============================================
   Thin wrapper; all behavior and errors are those of $(SchemaName).create_primary_key.

   Example:
     exec $(SchemaName).create_pk @spec = N'{
       "table": "sales.Products",
       "columns": [ "Id" ]
     }';
   ============================================= */
create or alter procedure $(SchemaName).create_pk
    @spec nvarchar(max)
as
begin
    set nocount on;

    exec $(SchemaName).create_primary_key @spec
end
go