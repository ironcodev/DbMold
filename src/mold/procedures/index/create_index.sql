-- =============================================
-- $(SchemaName).create_index
-- =============================================
-- Creates or converges a b-tree index on a table from a JSON specification.
-- Idempotent: re-running the same @spec is safe.
--
-- Input (@spec nvarchar(max)):
/*
   {
     "name":      "IX_products_code",   -- optional (see default below)
     "table":     "products",           -- required: Tbl | Schema.Tbl | Db.Schema.Tbl
     "columns":   [ "code" ],           -- required; each entry is a name or {"name":..., "sort":"asc|desc"}
     "include":   [ "price" ],          -- optional; INCLUDE columns (nonclustered only)
     "unique":    false,                -- optional, default false
     "clustered": false,                -- optional, default false
     "filter":    "code is not null",   -- optional; filtered-index where predicate
     "filegroup": "primary",            -- optional; omit to inherit the table's filegroup
     "rebuild":   false,                -- optional; force a rebuild even when unchanged
     "dryRun":    false,                -- optional
     "timeout":   10000,                -- optional, lock timeout ms
     "options": {
       "fillfactor": 0,                 -- 0 = server default
       "pad_index": false,
       "statistics_norecompute": false,
       "sort_in_tempdb": false,
       "ignore_dup_key": false,         -- requires "unique": true
       "online": false,
       "allow_row_locks": true,
       "allow_page_locks": true,
       "optimize_for_sequential_key": false,
       "data_compression": "NONE"       -- NONE (default) | ROW | PAGE; NONE omits the clause
     }
   }
*/
--
--   Default name: IX_<table>_<col1>X<col2>... (truncated to 128 chars with a
--   hash suffix when too long).
--
-- Result: one row (status, detail).
--   status  'CREATED' | 'ALTERED' | 'NO CHANGE' | 'DRY RUN'
--   detail  human summary, or the SQL for a dry run.
--
-- Behavior:
--   - Absent index      -> create.
--   - Present & identical -> NO CHANGE (unless "rebuild": true).
--   - Present & different  -> rebuild atomically via DROP_EXISTING = on.
--
-- Convergence notes:
--   - The index is keyed by its NAME (explicit, or the derived default).
--   - Only catalog-visible attributes participate in convergence. The
--     build-time-only options -- "sort_in_tempdb" and "online" -- are not
--     stored by SQL Server, so they are applied only when the index is
--     actually created or rebuilt; they never, by themselves, trigger a
--     rebuild.
--   - "data_compression": "NONE" is the default and means "no compression,
--     do not specify it"; it does not participate in convergence. ROW and
--     PAGE are compared and applied on create/rebuild.
--   - "filter" is compared after stripping outer parentheses, brackets and
--     case (best-effort; write bracket-quoted identifiers in the filter to
--     match SQL Server's stored form exactly).
--   - "filegroup" and clustered <-> nonclustered changes cannot be done via
--     DROP_EXISTING, so a mismatch is refused rather than silently ignored.
--
-- Raises:
--   50000  invalid @spec (missing table/columns, invalid column or include
--          list, duplicate key column, bad option, bad enum, invalid sort order)
--   50001  target table does not exist
--   50003  could not acquire app lock within timeout
--   50010  existing index cannot be converged (clustered/filegroup/constraint)
--   50011  table already has a clustered index
--   50020  caller transaction is not committable
--
-- Examples:
/*
   exec $(SchemaName).create_index @spec = N'{
     "table": "sales.Products",
     "columns": [ "Code" ],
     "include": [ "Price" ]
   }';

   exec $(SchemaName).create_index @spec = N'{
     "name": "UX_Products_Code_active",
     "table": "sales.Products",
     "columns": [ "Code" ],
     "unique": true,
     "filter": "[DeletedAt] is null"
   }';
*/
--
-- Depends on:
--      $(SchemaName)._validate_json_spec
--      $(SchemaName).is_empty
--      $(SchemaName).parse_table_name
--      $(SchemaName)._index_column_info
--      $(SchemaName).index_info
--      $(SchemaName).index_filter_equals
--      $(SchemaName)._is_sql_server_2019_up
-- =============================================
create or alter procedure $(SchemaName).create_index
    @spec nvarchar(max)
as
begin
    set nocount on;
    set xact_abort off;

    ------------------------------------------------------------------
    -- 1. Parse @spec
    ------------------------------------------------------------------
    declare
        @name       sysname,
        @table      nvarchar(1000),
        @unique     bit,
        @clustered  bit,
        @filter     nvarchar(max),
        @filegroup  sysname,
        @rebuild    bit,
        @dry_run    bit,
        @timeout    int;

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

    exec @vjr = $(SchemaName)._validate_json_spec N'create_index', N'object', @spec, @_spec out;

    if @vjr = 0
        return;

    select
        @name       = j.[name],
        @table      = j.[table],
        @unique     = isnull(j.[unique], 0),
        @clustered  = isnull(j.[clustered], 0),
        @filter     = j.[filter],
        @filegroup  = j.[filegroup],
        @rebuild    = isnull(try_cast(json_value(@_spec, N'$.rebuild') as bit), 0),
        @dry_run    = isnull(try_cast(json_value(@_spec, N'$.dryRun')  as bit), 0),
        @timeout    = isnull(try_cast(json_value(@_spec, N'$.timeout') as int), 10000)
    from openjson(@_spec)
    with
    (
        [name]      sysname        N'$.name',
        [table]     nvarchar(1000) N'$.table',
        [unique]    bit            N'$.unique',
        [clustered] bit            N'$.clustered',
        [filter]    nvarchar(max)  N'$.filter',
        [filegroup] sysname        N'$.filegroup'
    ) j;

    select
        @fillfactor       = isnull(try_cast(json_value(@_spec, N'$.options.fillfactor') as int), 0),
        @pad_index        = isnull(try_cast(json_value(@_spec, N'$.options.pad_index') as bit), 0),
        @stats_norecompute= isnull(try_cast(json_value(@_spec, N'$.options.statistics_norecompute') as bit), 0),
        @sort_tempdb      = isnull(try_cast(json_value(@_spec, N'$.options.sort_in_tempdb') as bit), 0),
        @ignore_dup_key   = isnull(try_cast(json_value(@_spec, N'$.options.ignore_dup_key') as bit), 0),
        @online           = isnull(try_cast(json_value(@_spec, N'$.options.online') as bit), 0),
        @allow_row_locks  = isnull(try_cast(json_value(@_spec, N'$.options.allow_row_locks') as bit), 1),
        @allow_page_locks = isnull(try_cast(json_value(@_spec, N'$.options.allow_page_locks') as bit), 1),
        @opt_seq_key      = isnull(try_cast(json_value(@_spec, N'$.options.optimize_for_sequential_key') as bit), 0),
        @data_compression = isnull(json_value(@_spec, N'$.options.data_compression'), N'NONE');

    if $(SchemaName).is_empty(@table) = 1
        throw 50000, N'create_index: "table" is required.', 1;

    if not exists (select 1 from openjson(@_spec, N'$.columns'))
        throw 50000, N'create_index: "columns" must be a non-empty array.', 1;

    ------------------------------------------------------------------
    -- 2. Validate option values
    ------------------------------------------------------------------
    if upper(@data_compression) not in (N'NONE', N'ROW', N'PAGE')
        throw 50000, N'create_index: "options.data_compression" must be NONE, ROW, or PAGE.', 1;

    if @fillfactor <> 0 and (@fillfactor < 1 or @fillfactor > 100)
        throw 50000, N'create_index: "options.fillfactor" must be between 1 and 100, or 0 for the server default.', 1;

    if @ignore_dup_key = 1 and @unique = 0
        throw 50000, N'create_index: "options.ignore_dup_key" requires "unique": true.', 1;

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
        throw 50001, N'create_index: target table does not exist.', 1;

    declare @full_table nvarchar(1000) = quotename(@schema) + N'.' + quotename(@tbl);

    ------------------------------------------------------------------
    -- 4. Parse and validate columns (key + include)
    ------------------------------------------------------------------
    declare @key_cols table (ord int, name sysname, is_desc bit);
    declare @inc_cols table (ord int, name sysname);

    -- Validate sort order before parsing (the helper cannot raise).
    if exists
    (
        select 1
        from openjson(@_spec, N'$.columns') k
        cross apply $(SchemaName)._index_column_info(k.[value]) ci
        where ci.sort_order_valid = 0
    )
        throw 50000, N'create_index: a key column has an invalid sort order (expected "asc" or "desc").', 1;

    insert @key_cols (ord, name, is_desc)
    select
        ord     = convert(int, k.[key]) + 1,
        name    = c.name,
        is_desc = case when ci.sort_order = N'DESC' then 1 else 0 end
    from openjson(@_spec, N'$.columns') k
    cross apply $(SchemaName)._index_column_info(k.[value]) ci
    inner join sys.columns c
        on c.object_id = @table_id
       and c.name = ci.[name];

    if (select count(*) from @key_cols) <> (select count(*) from openjson(@_spec, N'$.columns'))
        throw 50000, N'create_index: one or more key columns do not exist on the table.', 1;

    if (select count(*) from @key_cols) = 0
        throw 50000, N'create_index: "columns" must be a non-empty array.', 1;

    if exists (select 1 from @key_cols group by name having count(*) > 1)
        throw 50000, N'create_index: a key column is listed more than once.', 1;

    if JSON_QUERY(@_spec, N'$.include') is not null
    begin
        insert @inc_cols (ord, name)
        select
            ord  = convert(int, k.[key]) + 1,
            name = c.name
        from openjson(@_spec, N'$.include') k
        cross apply (select col = ltrim(rtrim(replace(replace(k.[value], N'[', N''), N']', N'')))) e
        inner join sys.columns c
            on c.object_id = @table_id
           and c.name = e.col;

        if (select count(*) from @inc_cols) <> (select count(*) from openjson(@_spec, N'$.include'))
            throw 50000, N'create_index: one or more include columns do not exist on the table.', 1;
    end;

    if @clustered = 1 and exists (select 1 from @inc_cols)
        throw 50000, N'create_index: "include" cannot be used with a clustered index.', 1;

    if exists (select 1 from @inc_cols ic join @key_cols kc on ic.name = kc.name)
        throw 50000, N'create_index: a column cannot be both a key and an include column.', 1;

    ------------------------------------------------------------------
    -- 5. Build column lists + default name
    ------------------------------------------------------------------
    declare @key_list nvarchar(max), @inc_list nvarchar(max);

    select @key_list = string_agg(
               quotename(name) + case when is_desc = 1 then N' DESC' else N'' end,
               N', ') within group (order by ord)
    from @key_cols;

    select @inc_list = string_agg(quotename(name), N', ') within group (order by ord)
    from @inc_cols;

    if @name is null
    begin
        declare @base nvarchar(500);

        select @base = N'IX_' + @tbl + N'_' + string_agg(name, N'X') within group (order by ord)
        from @key_cols;

        if len(@base) <= 128
            set @name = @base;
        else
            set @name = left(@base, 119) + N'_'
                      + right(convert(varchar(64), HASHBYTES('SHA2_256', @base), 2), 8);
    end;

    ------------------------------------------------------------------
    -- 6. Build the with clause (only non-default options are emitted)
    ------------------------------------------------------------------
    declare @with_base nvarchar(max) = N'';

    if @fillfactor > 0
        set @with_base += N'FILLFACTOR = ' + convert(nvarchar(10), @fillfactor) + N', ';
    if @pad_index = 1
        set @with_base += N'PAD_INDEX = on, ';
    if @stats_norecompute = 1
        set @with_base += N'STATISTICS_NORECOMPUTE = on, ';
    if @sort_tempdb = 1
        set @with_base += N'SORT_IN_TEMPDB = on, ';
    if @ignore_dup_key = 1
        set @with_base += N'IGNORE_DUP_KEY = on, ';
    if @online = 1
        set @with_base += N'ONLINE = on, ';
    if @allow_row_locks = 0
        set @with_base += N'ALLOW_ROW_LOCKS = off, ';
    if @allow_page_locks = 0
        set @with_base += N'ALLOW_PAGE_LOCKS = off, ';
    if @opt_seq_key = 1 and $(SchemaName)._is_sql_server_2019_up() = 1
        set @with_base += N'OPTIMIZE_FOR_SEQUENTIAL_KEY = on, ';

    -- DATA_COMPRESSION is only emitted for ROW / PAGE. NONE is the default
    -- and means "no compression, do not specify it", so it is omitted.
    if upper(@data_compression) in (N'ROW', N'PAGE')
        set @with_base += N'DATA_COMPRESSION = ' + upper(@data_compression) + N', ';

    if @with_base <> N''
        set @with_base = left(@with_base, len(@with_base) - 2);

    declare @head nvarchar(max) =
        N'create '
        + case when @unique = 1 then N'UNIQUE ' else N'' end
        + case when @clustered = 1 then N'CLUSTERED ' else N'NONCLUSTERED ' end
        + N'index ' + quotename(@name)
        + N' on ' + @full_table
        + N' (' + @key_list + N')'
        + case when @inc_list is not null then N' INCLUDE (' + @inc_list + N')' else N'' end
        + case when @filter is not null then N' where ' + @filter else N'' end;

    declare @ddl nvarchar(max) =
        @head
        + case when @with_base <> N'' then N' with (' + @with_base + N')' else N'' end
        + case when @filegroup is not null then N' on ' + quotename(@filegroup) else N'' end + N';';

    declare @ddl_rebuild nvarchar(max) =
        @head
        + N' with (' + case when @with_base <> N'' then @with_base + N', ' else N'' end + N'DROP_EXISTING = on)'
        + case when @filegroup is not null then N' on ' + quotename(@filegroup) else N'' end + N';';

    ------------------------------------------------------------------
    -- 7. Applock + transaction
    ------------------------------------------------------------------
    declare @lock_resource nvarchar(255) =
        N'create_index:' + quotename(@db) + N'.' + quotename(@schema) + N'.' + quotename(@tbl);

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
                throw 50020, N'create_index: the caller transaction is not committable.', 1;

            save transaction create_index_savepoint;
            set @savepoint_created = 1;
        end;

        exec @lock_rc = sp_getapplock
            @Resource    = @lock_resource,
            @LockMode    = N'Exclusive',
            @LockOwner   = N'Transaction',
            @LockTimeout = @timeout;

        if @lock_rc < 0
            throw 50003, N'create_index: could not acquire lock within timeout.', 1;

        ------------------------------------------------------------------
        -- 8. Read the existing index (if any) under the lock
        ------------------------------------------------------------------
        declare @existing table
        (
            [type]                         tinyint,
            is_unique                      bit,
            is_primary_key                 bit,
            is_unique_constraint           bit,
            is_disabled                    bit,
            has_filter                     bit,
            filter_definition              nvarchar(max),
            fill_factor                    tinyint,
            is_padded                      bit,
            ignore_dup_key                 bit,
            allow_row_locks                bit,
            allow_page_locks               bit,
            optimize_for_sequential_key    bit,
            no_recompute                   bit,
            data_space_name                sysname,
            data_compression               tinyint,
            key_columns                    nvarchar(max),
            include_columns                nvarchar(max)
        );

                insert @existing
        select
            [type],
            is_unique,
            is_primary_key,
            is_unique_constraint,
            is_disabled,
            has_filter,
            filter_definition,
            fill_factor,
            is_padded,
            ignore_dup_key,
            allow_row_locks,
            allow_page_locks,
            optimize_for_sequential_key,
            no_recompute,
            data_space_name,
            data_compression,
            key_columns,
            include_columns
        from $(SchemaName).index_info(@table, @name);

        ------------------------------------------------------------------
        -- 9. create path
        ------------------------------------------------------------------
        if not exists (select 1 from @existing)
        begin
            if @clustered = 1
                and exists (select 1 from sys.indexes
                            where object_id = @table_id and type = 1 and is_hypothetical = 0)
                throw 50011, N'create_index: the table already has a clustered index.', 1;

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

            select status = N'CREATED', detail = N'index created';
            return;
        end;

        ------------------------------------------------------------------
        -- 10. Converge path
        ------------------------------------------------------------------
        declare
            @ex_type          tinyint,
            @ex_is_unique     bit,
            @ex_is_pk         bit,
            @ex_is_uq         bit,
            @ex_is_disabled   bit,
            @ex_has_filter    bit,
            @ex_filter        nvarchar(max),
            @ex_fillfactor    tinyint,
            @ex_is_padded     bit,
            @ex_ignore_dup    bit,
            @ex_allow_row     bit,
            @ex_allow_page    bit,
            @ex_opt_seq       bit,
            @ex_norecompute   bit,
            @ex_space         sysname,
            @ex_compression   tinyint,
            @ex_keys          nvarchar(max),
            @ex_inc           nvarchar(max);

        select
            @ex_type          = [type],
            @ex_is_unique     = is_unique,
            @ex_is_pk         = is_primary_key,
            @ex_is_uq         = is_unique_constraint,
            @ex_is_disabled   = is_disabled,
            @ex_has_filter    = has_filter,
            @ex_filter        = filter_definition,
            @ex_fillfactor    = fill_factor,
            @ex_is_padded     = is_padded,
            @ex_ignore_dup    = ignore_dup_key,
            @ex_allow_row     = allow_row_locks,
            @ex_allow_page    = allow_page_locks,
            @ex_opt_seq       = optimize_for_sequential_key,
            @ex_norecompute   = no_recompute,
            @ex_space         = data_space_name,
            @ex_compression   = data_compression,
            @ex_keys          = key_columns,
            @ex_inc           = include_columns
        from @existing;

        if @ex_is_pk = 1 or @ex_is_uq = 1
            throw 50010, N'create_index: the name collides with a primary key or unique constraint.', 1;

        if @ex_type not in (1, 2)
            throw 50010, N'create_index: the existing object is not a b-tree index.', 1;

        if (@ex_type = 1 and @clustered = 0) or (@ex_type = 2 and @clustered = 1)
            throw 50010, N'create_index: cannot change an index between clustered and nonclustered; drop it manually first.', 1;

        if @filegroup is not null and upper(@ex_space) <> upper(@filegroup)
            throw 50010, N'create_index: the index is on a different filegroup; drop it manually before moving it.', 1;

        declare @spec_compression tinyint =
            case upper(@data_compression)
                when N'ROW'  then 1
                when N'PAGE' then 2
                else null
            end;

        declare @diff bit = 0;

        if lower(isnull(@ex_keys, N'')) <> lower(@key_list)
            or lower(isnull(@ex_inc, N'')) <> lower(isnull(@inc_list, N''))
            or @ex_is_unique <> @unique
            or @ex_has_filter <> case when @filter is null then 0 else 1 end
            or $(SchemaName).index_filter_equals(@ex_filter, @filter) = 0
            or (@fillfactor > 0 and case when @ex_fillfactor = 0 then 100 else @ex_fillfactor end <> @fillfactor)
            or @ex_is_padded <> @pad_index
            or @ex_ignore_dup <> @ignore_dup_key
            or @ex_allow_row <> @allow_row_locks
            or @ex_allow_page <> @allow_page_locks
            or @ex_opt_seq <> @opt_seq_key
            or @ex_norecompute <> @stats_norecompute
            or (@spec_compression is not null and (@ex_compression is null or @ex_compression <> @spec_compression))
            or @ex_is_disabled = 1
        begin
            set @diff = 1;
        end;

        if @rebuild = 0 and @diff = 0
        begin
            if @started_transaction = 1
                commit transaction;

            select status = N'NO CHANGE', detail = N'index already matches spec';
            return;
        end;

        if @dry_run = 1
        begin
            if @started_transaction = 1
                commit transaction;

            select status = N'DRY RUN', detail = @ddl_rebuild;
            return;
        end;

        exec sp_executesql @ddl_rebuild;

        if @started_transaction = 1
            commit transaction;

        select
            status = N'ALTERED',
            detail = case when @diff = 1 then N'index updated' else N'index rebuilt' end;
    end try
    begin catch
        if @started_transaction = 1
        begin
            if xact_state() <> 0
                rollback transaction;
        end
        else if @savepoint_created = 1 and xact_state() = 1
        begin
            rollback transaction create_index_savepoint;
        end;

        throw;
    end catch;
end;
go

/* =============================================
   $(SchemaName).create_ix
   =============================================
   Thin wrapper; all behavior and errors are those of $(SchemaName).create_index.

   Example:
     exec $(SchemaName).create_ix @spec = N'{
       "table": "sales.Products",
       "columns": [ "Code" ]
     }';
   ============================================= */
create or alter procedure $(SchemaName).create_ix
    @spec nvarchar(max)
as
begin
    set nocount on;

    exec $(SchemaName).create_index @spec
end
go