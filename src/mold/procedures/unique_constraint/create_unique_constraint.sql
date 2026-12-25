/*=============================================
  $(SchemaName).create_unique_constraint
  =============================================

  Creates or converges a UNIQUE constraint on a table from a JSON
  specification. Idempotent: re-running the same @spec is safe.

  Input (@spec nvarchar(max)):
    {
      "name":       "UQ_products_code",  -- optional (see default below)
      "table":      "products",          -- required: Tbl | Schema.Tbl | Db.Schema.Tbl
      "definition": [ "code",            -- required, non-empty; each entry is a
                      {"name":"price",   --   name or {"name":..., "sort":"asc|desc"}
                       "sort":"desc"} ],
      "clustered":  false,               -- optional, default false
      "filegroup":  "primary",           -- optional; omit to inherit the table's filegroup
      "rebuild":    false,               -- optional; force a rebuild even when unchanged
      "dryRun":     false,               -- optional
      "timeout":    10000,               -- optional, lock timeout ms
      "options": {
        "fillfactor": 0,                 -- 0 = server default
        "pad_index": false,
        "statistics_norecompute": false,
        "sort_in_tempdb": false,
        "ignore_dup_key": false,         -- allowed: the constraint is unique
        "online": false,
        "allow_row_locks": true,
        "allow_page_locks": true,
        "optimize_for_sequential_key": false,
        "data_compression": "NONE"       -- NONE (default) | ROW | PAGE; NONE omits the clause
      }
    }

  Result: one row (status, detail).
    status  'CREATED' | 'ALTERED' | 'NO CHANGE' | 'DRY RUN'
    detail  human summary, or the SQL for a dry run.

  Notes:
    - Default name: UQ_<table>_<col1>X<col2>... (truncated to 128 chars with a
      '_' + 8 hex chars of HASHBYTES('SHA2_256', <base>) suffix when too long).
    - Generated DDL:
        alter table <Schema>.<Tbl> add constraint <name> unique
        [clustered|nonclustered] (<key list>) with (<options>) on <filegroup>;
      A converge emits "alter table ... drop constraint <name>;" followed by
      that same add statement (DROP_EXISTING is not a valid alter-table option).
    - The current state is read in ONE catalog query (sys.key_constraints
      left joined to sys.indexes on the UNIQUE constraint's unique_index_id).
    - Absent constraint -> create (CREATED, or DRY RUN with the SQL).
    - Present & identical -> NO CHANGE (unless "rebuild": true).
    - Present & different -> drop constraint + add constraint, in the same
      transaction (ALTERED, or DRY RUN with the SQL).
    - The constraint converges by the NAME in the spec (explicit, or the
      derived default); a differently named UNIQUE constraint on the same
      columns is not matched.
    - A disabled constraint is re-enabled by the converge (ALTERED).
    - Temp tables ("table": "#t") are supported: their catalogs are read from
      tempdb and the DDL targets "tempdb.dbo.[#t]".
    - Compared attributes: key columns and their sort order, clustered-ness,
      FILLFACTOR, PAD_INDEX, IGNORE_DUP_KEY, ALLOW_ROW_LOCKS,
      ALLOW_PAGE_LOCKS, OPTIMIZE_FOR_SEQUENTIAL_KEY, STATISTICS_NORECOMPUTE
      and DATA_COMPRESSION.
    - Build-time-only options ("sort_in_tempdb", "online") are not stored by
      SQL Server; they are applied only on create/rebuild and never trigger a
      rebuild. "data_compression": "NONE" is the default and never participates.
    - A clustered-ness mismatch is refused (50010) rather than converged. A
      filegroup mismatch is converged like any other option.
    - "rebuild": true forces the drop + re-add even when unchanged.

  Raises:
    50000  invalid @spec (missing table/definition, bad option, bad enum,
           invalid sort order, unknown or duplicate column, ...)
    50001  target table does not exist
    50003  could not acquire app lock within timeout
    50010  existing object cannot be converged: the name is a primary key, a
           plain index or a different constraint type, or the constraint's
           clustered-ness differs -- drop it manually
    50011  the table already has a clustered index (clustered constraint asked
           for and no such unique constraint exists)
    50020  caller transaction is not committable

  Examples:
    exec $(SchemaName).create_unique_constraint @spec = N'{
        "name": "UQ_products_code",
        "table": "sales.Products",
        "definition": [ "Code" ]
    }';

    exec $(SchemaName).create_unique_constraint @spec = N'{
        "table": "sales.Products",
        "definition": [ "Code", {"name": "Price", "sort": "desc"} ]
    }';

  Depends on:
    $(SchemaName)._validate_json_spec
    $(SchemaName).is_empty
    $(SchemaName).parse_table_name
    $(SchemaName)._is_sql_server_2019_up
    $(SchemaName)._index_column_info
============================================= */
create or alter procedure $(SchemaName).create_unique_constraint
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
        @clustered  bit,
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

    exec @vjr = $(SchemaName)._validate_json_spec N'create_unique_constraint', N'object', @spec, @_spec out;

    if @vjr = 0
        return;

    select
        @name      = j.[name],
        @table     = j.[table],
        @clustered = isnull(j.[clustered], 0),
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
        throw 50000, N'create_unique_constraint: "table" is required.', 1;

    if @name is not null and $(SchemaName).is_empty(@name) = 1
        throw 50000, N'create_unique_constraint: "name" cannot be empty.', 1;

    -- "definition" must be a (non-empty) JSON array; a plain string is not.
    if json_query(@_spec, N'$.definition') is null
        or left(ltrim(json_query(@_spec, N'$.definition')), 1) <> N'['
        throw 50000, N'create_unique_constraint: "definition" must be a non-empty array.', 1;

    if not exists (select 1 from openjson(@_spec, N'$.definition'))
        throw 50000, N'create_unique_constraint: "definition" must be a non-empty array.', 1;

    ------------------------------------------------------------------
    -- 2. Validate option values
    ------------------------------------------------------------------
    if upper(@data_compression) not in (N'NONE', N'ROW', N'PAGE')
        throw 50000, N'create_unique_constraint: "options.data_compression" must be NONE, ROW, or PAGE.', 1;

    if @fillfactor <> 0 and (@fillfactor < 1 or @fillfactor > 100)
        throw 50000, N'create_unique_constraint: "options.fillfactor" must be between 1 and 100, or 0 for the server default.', 1;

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

    -- A temp table's object_id is allocated in tempdb; its catalogs must be
    -- read from there, not from the current database.
    declare @is_temp bit = case when @db = N'tempdb' then 1 else 0 end;

    if @db is null set @db = db_name();
    if @schema is null set @schema = N'dbo';

    if @table_id is null
        throw 50001, N'create_unique_constraint: target table does not exist.', 1;

    declare @full_table nvarchar(1000) =
        case
            when @is_temp = 1
                then N'tempdb.' + quotename(@schema) + N'.' + quotename(@tbl)
            else quotename(@schema) + N'.' + quotename(@tbl)
        end;

    ------------------------------------------------------------------
    -- 4. Parse and validate the key columns
    ------------------------------------------------------------------
    declare @key_cols table (ord int, name sysname, is_desc bit);

    -- Validate sort order before parsing (the helper cannot raise).
    if exists
    (
        select 1
        from openjson(@_spec, N'$.definition') k
        cross apply $(SchemaName)._index_column_info(k.[value]) ci
        where ci.sort_order_valid = 0
    )
        throw 50000, N'create_unique_constraint: a key column has an invalid sort order (expected "asc" or "desc").', 1;

    insert @key_cols (ord, name, is_desc)
    select
        ord     = convert(int, k.[key]) + 1,
        name    = c.name,
        is_desc = case when ci.sort_order = N'DESC' then 1 else 0 end
    from openjson(@_spec, N'$.definition') k
    cross apply $(SchemaName)._index_column_info(k.[value]) ci
    inner join sys.columns c
        on c.object_id = @table_id
       and c.name = ci.[name];

    if (select count(*) from @key_cols) <> (select count(*) from openjson(@_spec, N'$.definition'))
        throw 50000, N'create_unique_constraint: one or more key columns do not exist on the table.', 1;

    if (select count(*) from @key_cols) = 0
        throw 50000, N'create_unique_constraint: "definition" must be a non-empty array.', 1;

    if exists (select 1 from @key_cols group by name having count(*) > 1)
        throw 50000, N'create_unique_constraint: a key column is listed more than once.', 1;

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
        declare @base nvarchar(500);

        select @base = N'UQ_' + @tbl + N'_' + string_agg(name, N'X') within group (order by ord)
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
    -- 7. Build the DDL
    ------------------------------------------------------------------
    declare @ddl nvarchar(max) =
        N'alter table ' + @full_table
        + N' add constraint ' + quotename(@name)
        + N' unique ' + case when @clustered = 1 then N'clustered' else N'nonclustered' end
        + N' (' + @key_list + N')'
        + case when @with_base <> N'' then N' with (' + @with_base + N')' else N'' end
        + case when @filegroup is not null then N' on ' + quotename(@filegroup) else N'' end + N';';

    -- DROP_EXISTING is an index-only option and is rejected on
    -- "alter table ... add constraint", so a constraint is converged by
    -- dropping and re-adding it inside the same transaction (atomic: a
    -- failed re-add rolls back to the original constraint).
    declare @ddl_rebuild nvarchar(max) =
        N'alter table ' + @full_table + N' drop constraint ' + quotename(@name) + N';'
        + char(13) + char(10) + @ddl;

    ------------------------------------------------------------------
    -- 8. Applock + transaction
    ------------------------------------------------------------------
    declare @lock_resource nvarchar(255) =
        N'create_unique_constraint:' + quotename(@db) + N'.' + quotename(@schema) + N'.' + quotename(@tbl);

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
                throw 50020, N'create_unique_constraint: the caller transaction is not committable.', 1;

            save transaction cuc_savepoint;
            set @savepoint_created = 1;
        end;

        exec @lock_rc = sp_getapplock
            @Resource    = @lock_resource,
            @LockMode    = N'Exclusive',
            @LockOwner   = N'Transaction',
            @LockTimeout = @timeout;

        if @lock_rc < 0
            throw 50003, N'create_unique_constraint: could not acquire lock within timeout.', 1;

        ------------------------------------------------------------------
        -- 9. Read the existing state (ONE query, under the lock)
        ------------------------------------------------------------------
        if object_id(N'tempdb..#create_unique_constraint_existing') is not null
            drop table if exists #create_unique_constraint_existing
        
        create table #create_unique_constraint_existing
        (
            is_key_constraint              bit,
            is_unique_constraint           bit,
            is_disabled                    bit,
            [type]                         tinyint,
            fill_factor                    tinyint,
            is_padded                      bit,
            ignore_dup_key                 bit,
            allow_row_locks                bit,
            allow_page_locks               bit,
            optimize_for_sequential_key    bit,
            no_recompute                   bit,
            data_space_id                  int,
            data_space_name                sysname,
            data_compression               tinyint,
            key_columns                    nvarchar(max)
        );

        declare @create_unique_constraint_existing_query nvarchar(max);

        set @create_unique_constraint_existing_query = N'
        insert #create_unique_constraint_existing
        select
            is_key_constraint           = case when kc.[object_id] is null then 0 else 1 end,
            is_unique_constraint        = isnull(i.is_unique_constraint, 0),
            is_disabled                 = isnull(i.is_disabled, 0),
            [type]                      = i.[type],
            fill_factor                 = i.fill_factor,
            is_padded                   = i.is_padded,
            ignore_dup_key              = i.ignore_dup_key,
            allow_row_locks             = i.allow_row_locks,
            allow_page_locks            = i.allow_page_locks,
            optimize_for_sequential_key = ' + (case when $(SchemaName)._is_sql_server_2019_up() = 1 then N'i.[optimize_for_sequential_key],' else N'0,' end) + N'
            no_recompute                = s.no_recompute,
            data_space_id               = i.data_space_id,
            data_space_name             = ds.[name],';
        set @create_unique_constraint_existing_query += N'
            data_compression            = case
                                              when i.index_id is null then null
                                              else
                                              (
                                                  select convert(tinyint, max(p.data_compression))
                                                  from sys.partitions p
                                                  where p.object_id = i.object_id
                                                    and p.index_id = i.index_id
                                              )
                                          end,
            key_columns                 = case
                                              when i.index_id is null then null
                                              else
                                              (
                                                  select
                                                      string_agg(
                                                          convert(nvarchar(max), quotename(c.[name])
                                                              + case when ic.is_descending_key = 1 then N'' DESC'' else N'''' end),
                                                          N'', '') within group (order by ic.key_ordinal)
                                                  from sys.index_columns ic
                                                    inner join sys.columns c
                                                        on c.object_id = ic.object_id
                                                       and c.column_id = ic.column_id
                                                  where ic.object_id = i.object_id
                                                    and ic.index_id = i.index_id
                                                    and ic.key_ordinal > 0
                                              )
                                          end';
        set @create_unique_constraint_existing_query += N'
        from sys.key_constraints kc
          left join sys.indexes i
              on i.object_id = kc.parent_object_id
             and i.index_id = kc.unique_index_id
             and i.is_unique_constraint = 1
          left join sys.stats s
              on s.object_id = i.object_id
             and s.stats_id = i.index_id
          left join sys.data_spaces ds
              on ds.data_space_id = i.data_space_id
        where kc.parent_object_id = @table_id
          and kc.name = @name;';

        exec sp_executesql @create_unique_constraint_existing_query,
                N'@table_id int, @name sysname',
                @table_id = @table_id,
                @name = @name;
        
        -- An object with the same name that is not this UNIQUE constraint:
        -- a PK / default / check / FK constraint (sys.objects), or a plain
        -- index (sys.indexes -- indexes are NOT rows in sys.objects).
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
              and i.is_unique_constraint = 0
              and i.index_id > 0
        );

        ------------------------------------------------------------------
        -- 10. create path
        ------------------------------------------------------------------
        if not exists (select 1 from #create_unique_constraint_existing)
        begin
            if @collision_count > 0
                throw 50010, N'create_unique_constraint: an object with that name already exists on the table; drop it manually first.', 1;

            if @clustered = 1
                and exists
                (
                    select 1
                    from sys.indexes i
                    where i.object_id = @table_id
                      and i.type = 1
                      and i.is_hypothetical = 0
                )
                throw 50011, N'create_unique_constraint: the table already has a clustered index.', 1;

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

            select status = N'CREATED', detail = N'unique constraint created';
            return;
        end;

        ------------------------------------------------------------------
        -- 11. Converge path
        ------------------------------------------------------------------
        declare
            @ex_is_key_constraint bit,
            @ex_is_uq             bit,
            @ex_is_disabled       bit,
            @ex_type              tinyint,
            @ex_fillfactor        tinyint,
            @ex_is_padded         bit,
            @ex_ignore_dup        bit,
            @ex_allow_row         bit,
            @ex_allow_page        bit,
            @ex_opt_seq           bit,
            @ex_norecompute       bit,
            @ex_data_space_id     int,
            @ex_space             sysname,
            @ex_compression       tinyint,
            @ex_keys              nvarchar(max),
            @diff                 bit = 0;

        select
            @ex_is_key_constraint = is_key_constraint,
            @ex_is_uq             = is_unique_constraint,
            @ex_is_disabled       = is_disabled,
            @ex_type              = [type],
            @ex_fillfactor        = fill_factor,
            @ex_is_padded         = is_padded,
            @ex_ignore_dup        = ignore_dup_key,
            @ex_allow_row         = allow_row_locks,
            @ex_allow_page        = allow_page_locks,
            @ex_opt_seq           = optimize_for_sequential_key,
            @ex_norecompute       = no_recompute,
            @ex_data_space_id     = data_space_id,
            @ex_space             = data_space_name,
            @ex_compression       = data_compression,
            @ex_keys              = key_columns
        from #create_unique_constraint_existing;

        if @ex_is_key_constraint = 0
            throw 50010, N'create_unique_constraint: the name is already used by a primary key or another constraint type; drop it manually first.', 1;

        if @ex_is_uq = 0 or @ex_type not in (1, 2)
            throw 50010, N'create_unique_constraint: the name is already used by a plain index; drop it manually first.', 1;

        if (@ex_type = 1 and @clustered = 0) or (@ex_type = 2 and @clustered = 1)
            throw 50010, N'create_unique_constraint: cannot change a constraint between clustered and nonclustered; drop it manually first.', 1;

        if @filegroup is not null and upper(isnull(@ex_space, @filegroup)) <> upper(@filegroup)
            set @diff = 1;

        declare @spec_compression tinyint =
            case upper(@data_compression)
                when N'ROW'  then 1
                when N'PAGE' then 2
                else null
            end;

        if lower(isnull(@ex_keys, N'')) <> lower(@key_list)
            or (@fillfactor > 0 and case when @ex_fillfactor = 0 then 100 else @ex_fillfactor end <> @fillfactor)
            or @ex_is_padded <> @pad_index
            or @ex_ignore_dup <> @ignore_dup_key
            or @ex_allow_row <> @allow_row_locks
            or @ex_allow_page <> @allow_page_locks
            or @ex_opt_seq <> @opt_seq_key
            or @ex_norecompute <> @stats_norecompute
            or (@spec_compression is not null and (@ex_compression is null or @ex_compression <> @spec_compression))
            or @ex_is_disabled = 1
            set @diff = 1;

        if @rebuild = 0 and @diff = 0
        begin
            if @started_transaction = 1
                commit transaction;

            select status = N'NO CHANGE', detail = N'unique constraint already matches spec';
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
            detail = case when @diff = 1 then N'unique constraint updated' else N'unique constraint rebuilt' end;
    end try
    begin catch
        if @started_transaction = 1
        begin
            if xact_state() <> 0
                rollback transaction;
        end
        else if @savepoint_created = 1 and xact_state() = 1
        begin
            rollback transaction cuc_savepoint;
        end;

        throw;
    end catch;
end;
go

/*=============================================
  $(SchemaName).create_uc
  =============================================

  Thin wrapper; all behavior and errors are those of
  $(SchemaName).create_unique_constraint.

  Example:
    exec $(SchemaName).create_uc @spec = N'{ "table": "sales.Products", "definition": ["Code"] }';
============================================= */
create or alter procedure $(SchemaName).create_uc
    @spec nvarchar(max)
as
begin
    set nocount on;

    exec $(SchemaName).create_unique_constraint @spec;
end
go