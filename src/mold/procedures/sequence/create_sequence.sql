-- =============================================
-- $(SchemaName).create_sequence
-- =============================================
-- Creates or converges a SEQUENCE object from a JSON specification.
-- Idempotent: re-running the same @spec is safe.
--
-- Input (@spec nvarchar(max)):
--   {
--     "name":         "order_numbers",  -- required: Seq | Schema.Seq | Db.Schema.Seq
--     "type":         "bigint",         -- optional, default "bigint"
--     "start":        1,                -- optional (see default below)
--     "increment":    1,                -- optional, default 1
--     "min":          null,             -- optional, default = type minimum
--     "max":          null,             -- optional, default = type maximum
--     "cycle":        false,            -- optional, default false
--     "cache":        true,             -- optional, default true
--     "cache_size":   null,             -- optional; requires "cache": true
--     "rebuild":      false,            -- optional; force drop + create
--     "dryRun":       false,            -- optional
--     "timeout":      10000             -- optional, app-lock timeout ms
--   }
--
--   "type" follows T-SQL declaration syntax and is parsed by parse_type. Only
--   integer types and scale-zero decimal types are supported:
--     tinyint, smallint, int, bigint, decimal(p,0), numeric(p,0).
--
--   When "min" / "max" are omitted they default to the range of
--   "type" (e.g. bigint: -9223372036854775808 .. 9223372036854775807).
--   When "start" is omitted it defaults to the minimum value for an
--   ascending sequence (increment > 0) and to the maximum value for a
--   descending sequence.
--
--   "cache_size" is only applied when "cache" is true. When "cache_size" is
--   omitted, an existing explicit cache size is preserved; only the CACHE /
--   NO CACHE mode is converged.
--
-- Generated DDL:
--   create sequence [schema].[name]
--       as <type> start with <start> increment by <increment>
--       minvalue <min> maxvalue <max> <cycle> <cache>;
--
-- Result: one row (status, detail).
--   status  'CREATED' | 'ALTERED' | 'NO CHANGE' | 'DRY RUN'
--   detail  human summary, or the SQL for a dry run.
--
-- Behavior:
--   - The current state is read from $(SchemaName).sequence_info under an
--     exclusive application lock.
--   - Absent sequence        -> create (CREATED, or DRY RUN with the SQL).
--   - Present & identical    -> NO CHANGE.
--   - Present & different    -> alter sequence (ALTERED), preserving the
--     current value where SQL Server allows it.
--   - "start" differ, or the current value falls outside the new
--     min/max range -> alter sequence ... restart with <start>, which resets
--     the current value. No separate error is raised.
--   - "type" differ, or "rebuild": true -> drop sequence + create sequence in
--     the same transaction. This resets the current value and fails if the
--     sequence has dependents (e.g. a default constraint using it).
--   - Omitted options are resolved to their defaults before convergence.
--     Because "type" defaults to bigint, a partial spec such as
--     {"name":"s","increment":2} converges an existing int sequence to a
--     bigint one (drop + create). Include "type" in every spec that should
--     keep an existing non-bigint type.
--   - An object of another type already using the name blocks a create with
--     50010.
--   - Current database only. Sequences are schema-scoped objects; temp
--     sequences are not supported.
--
-- Reserved error states:
--   50000  invalid @spec (bad JSON, missing/empty/invalid name, missing
--          schema, cross-database name, legacy property name, non-integer
--          value, increment 0, min > max, increment magnitude greater than
--          max - min, start outside min/max, value outside the type range,
--          cache_size without cache)
--   50002  invalid or unsupported "type"
--   50003  could not acquire the app lock within timeout
--   50010  another object already uses the name
--   50020  caller transaction is not committable
--
-- Depends on:
--      $(SchemaName).is_empty
--      $(SchemaName).parse_table_name
--      $(SchemaName).parse_type
--      $(SchemaName).sequence_info
--
-- Examples:
--   exec $(SchemaName).create_sequence @spec = N'{
--       "name": "order_numbers",
--       "type": "bigint",
--       "start": 1000,
--       "increment": 1
--   }';
--
--   exec $(SchemaName).create_sequence @spec = N'{
--       "name": "sales.invoice_numbers",
--       "type": "int",
--       "min": 1,
--       "max": 999999,
--       "cycle": true,
--       "cache": false
--   }';
-- =============================================
create or alter procedure $(SchemaName).create_sequence
    @spec nvarchar(max)
as
begin
    set nocount on;
    set xact_abort off;

    ------------------------------------------------------------------
    -- 1. Parse @spec
    ------------------------------------------------------------------
    declare
        @name              nvarchar(1000),
        @type              nvarchar(4000),
        @cycle             bit,
        @cache             bit,
        @start_with_text   nvarchar(100),
        @increment_by_text nvarchar(100),
        @min_value_text    nvarchar(100),
        @max_value_text    nvarchar(100),
        @cache_size_text   nvarchar(100),
        @rebuild           bit,
        @dry_run           bit,
        @timeout           int,
        @msg               nvarchar(2048),
        @vjr                int,
        @_spec              nvarchar(max);

    exec @vjr = $(SchemaName)._validate_json_spec N'create_sequence', N'object', @spec, @_spec out;

    if @vjr = 0
        return;

    if exists
    (
        select 1
        from openjson(@_spec)
        where [key] in (N'name', N'type')
          and [type] not in (0, 1)
    )
        throw 50000, N'create_sequence: "name" and "type" must be strings.', 1;

    if exists
    (
        select 1
        from openjson(@_spec)
        where [key] in (N'start_with', N'increment_by', N'min_value', N'max_value')
    )
        throw 50000, N'create_sequence: "start_with", "increment_by", "min_value", and "max_value" were renamed to "start", "increment", "min", and "max".', 1;

    select
        @name              = j.[name],
        @type              = j.[type],
        @cycle             = isnull(try_cast(json_value(@_spec, N'$.cycle') as bit), 0),
        @cache             = isnull(try_cast(json_value(@_spec, N'$.cache') as bit), 1),
        @start_with_text   = json_value(@_spec, N'$.start'),
        @increment_by_text = json_value(@_spec, N'$.increment'),
        @min_value_text    = json_value(@_spec, N'$.min'),
        @max_value_text    = json_value(@_spec, N'$.max'),
        @cache_size_text   = json_value(@_spec, N'$.cache_size'),
        @rebuild           = isnull(try_cast(json_value(@_spec, N'$.rebuild') as bit), 0),
        @dry_run           = isnull(try_cast(json_value(@_spec, N'$.dryRun')  as bit), 0),
        @timeout           = isnull(try_cast(json_value(@_spec, N'$.timeout') as int), 10000)
    from openjson(@_spec)
    with
    (
        [name] nvarchar(1000) N'$.name',
        [type] nvarchar(4000) N'$.type'
    ) j;

    if $(SchemaName).is_empty(@name) = 1
        throw 50000, N'create_sequence: "name" is required.', 1;

    ------------------------------------------------------------------
    -- 2. Resolve the sequence name
    ------------------------------------------------------------------
    declare
        @db          sysname,
        @schema      sysname,
        @sequence    sysname,
        @column      sysname,
        @quoted_name nvarchar(1000);

    select
        @db       = p.[db],
        @schema   = p.[schema],
        @sequence = p.[table],
        @column   = p.[column]
    from $(SchemaName).parse_table_name(@name) p;

    if @sequence is null or @schema is null or @column is not null
        throw 50000, N'create_sequence: invalid "name".', 1;

    if @db is null
        set @db = db_name();

    if @db <> db_name()
        throw 50000, N'create_sequence: cross-database operation is not supported.', 1;

    if left(@sequence, 1) = N'#'
        throw 50000, N'create_sequence: sequences cannot be temporary objects.', 1;

    if schema_id(@schema) is null
        throw 50000, N'create_sequence: target schema does not exist.', 1;

    set @quoted_name = quotename(@schema) + N'.' + quotename(@sequence);

    ------------------------------------------------------------------
    -- 3. Validate the data type
    ------------------------------------------------------------------
    if @type is null
        set @type = N'bigint';
    else if $(SchemaName).is_empty(@type) = 1
        throw 50000, N'create_sequence: "type" cannot be empty.', 1;

    declare @parsed_type table
    (
        [type_name]       nvarchar(128) null,
        [normalized_type] nvarchar(4000),
        [system_type_id]  int,
        [precision]       tinyint,
        [scale]           tinyint,
        [is_user_defined] bit,
        [is_valid]        bit,
        [validation_error] nvarchar(max),
        [is_nullable]     bit
    );

    insert into @parsed_type
    (
        [type_name],
        [normalized_type],
        [system_type_id],
        [precision],
        [scale],
        [is_user_defined],
        [is_valid],
        [validation_error],
        [is_nullable]
    )
    select
        [type_name],
        [normalized_type],
        [system_type_id],
        [precision],
        [scale],
        [is_user_defined],
        [is_valid],
        [validation_error],
        [is_nullable]
    from $(SchemaName).parse_type(@type);

    if (select [is_valid] from @parsed_type) = 0
    begin
        set @msg = N'create_sequence: '
                 + isnull((select [validation_error] from @parsed_type), N'invalid type.');
        throw 50002, @msg, 1;
    end;

    if (select [is_nullable] from @parsed_type) = 1
        throw 50000, N'create_sequence: "type" cannot be nullable.', 1;

    if (select [is_user_defined] from @parsed_type) = 1
        throw 50002, N'create_sequence: user-defined types are not supported.', 1;

    if (select [system_type_id] from @parsed_type) not in (48, 52, 56, 127, 106, 108)
        throw 50002, N'create_sequence: only integer and scale-zero decimal types are supported.', 1;

    if (select [scale] from @parsed_type) <> 0
        throw 50002, N'create_sequence: the sequence type must have scale 0.', 1;

    declare
        @system_type_id  int       = (select [system_type_id]  from @parsed_type),
        @precision       tinyint   = (select [precision]       from @parsed_type),
        @scale           tinyint   = (select [scale]           from @parsed_type),
        @normalized_type nvarchar(4000) = (select [normalized_type] from @parsed_type);

    ------------------------------------------------------------------
    -- 4. Parse and validate the numeric options
    ------------------------------------------------------------------
    declare @numbers table
    (
        [property] sysname       not null,
        [text]     nvarchar(100) null,
        [value]    decimal(38,0) null,
        [supplied] bit           not null
    );

    insert into @numbers ([property], [text], [supplied])
    values
        (N'start',     @start_with_text,   case when @start_with_text   is null then 0 else 1 end),
        (N'increment', @increment_by_text, case when @increment_by_text is null then 0 else 1 end),
        (N'min',       @min_value_text,    case when @min_value_text    is null then 0 else 1 end),
        (N'max',       @max_value_text,    case when @max_value_text    is null then 0 else 1 end);

    update @numbers
    set [value] = try_cast([text] as decimal(38,0));

    declare @bad_property sysname;

    select top (1)
        @bad_property = n.[property]
    from @numbers n
    where n.[supplied] = 1
      and
      (
          n.[value] is null
          or (try_cast(n.[text] as decimal(38,10)) is not null
              and n.[value] <> try_cast(n.[text] as decimal(38,10)))
          or (try_cast(n.[text] as decimal(38,10)) is null
              and (charindex(N'.', n.[text]) > 0 or charindex(N'e', lower(n.[text])) > 0))
      );

    if @bad_property is not null
    begin
        set @msg = N'create_sequence: "' + @bad_property + N'" must be an integer.';
        throw 50000, @msg, 1;
    end;

    declare
        @has_start_with   bit = (select [supplied] from @numbers where [property] = N'start'),
        @has_increment_by bit = (select [supplied] from @numbers where [property] = N'increment'),
        @has_min_value    bit = (select [supplied] from @numbers where [property] = N'min'),
        @has_max_value    bit = (select [supplied] from @numbers where [property] = N'max');

    declare
        @start_with   decimal(38,0) = (select [value] from @numbers where [property] = N'start'),
        @increment_by decimal(38,0) = (select [value] from @numbers where [property] = N'increment'),
        @min_value    decimal(38,0) = (select [value] from @numbers where [property] = N'min'),
        @max_value    decimal(38,0) = (select [value] from @numbers where [property] = N'max');

    declare @cache_size int;

    if @cache_size_text is not null
    begin
        set @cache_size = try_cast(@cache_size_text as int);

        if @cache_size is null
           or @cache_size < 1
           or charindex(N'.', @cache_size_text) > 0
           or charindex(N'e', lower(@cache_size_text)) > 0
            throw 50000, N'create_sequence: "cache_size" must be a positive integer.', 1;

        if @cache = 0
            throw 50000, N'create_sequence: "cache_size" requires "cache": true.', 1;
    end;

    ------------------------------------------------------------------
    -- 5. Resolve type bounds and defaults
    ------------------------------------------------------------------
    declare
        @type_max decimal(38,0),
        @type_min decimal(38,0);

    set @type_max =
        case @system_type_id
            when 48  then cast(255                     as decimal(38,0))
            when 52  then cast(32767                   as decimal(38,0))
            when 56  then cast(2147483647              as decimal(38,0))
            when 127 then cast(9223372036854775807     as decimal(38,0))
            else cast(replicate('9', @precision)       as decimal(38,0))
        end;

    set @type_min =
        case @system_type_id
            when 48  then cast(0                      as decimal(38,0))
            when 52  then cast(-32768                 as decimal(38,0))
            when 56  then cast(-2147483648            as decimal(38,0))
            when 127 then cast(-9223372036854775808   as decimal(38,0))
            else -@type_max
        end;

    if @has_min_value = 0
        set @min_value = @type_min;

    if @has_max_value = 0
        set @max_value = @type_max;

    if @has_increment_by = 0
        set @increment_by = 1;

    if @has_start_with = 0
        set @start_with =
            case when @increment_by > 0 then @min_value else @max_value end;

    if @increment_by = 0
        throw 50000, N'create_sequence: "increment" cannot be zero.', 1;

    if @min_value < @type_min or @min_value > @type_max
        throw 50000, N'create_sequence: "min" is outside the range of "type".', 1;

    if @max_value < @type_min or @max_value > @type_max
        throw 50000, N'create_sequence: "max" is outside the range of "type".', 1;

    if @increment_by < @type_min or @increment_by > @type_max
        throw 50000, N'create_sequence: "increment" is outside the range of "type".', 1;

    if @min_value > @max_value
        throw 50000, N'create_sequence: "min" cannot be greater than "max".', 1;

    -- max - min can exceed decimal(38, 0) for a decimal(38, 0)
    -- sequence that spans both signs. When that happens the span is larger
    -- than the type maximum, so no increment can exceed it.
    declare @span_fits bit =
        case
            when @max_value > 0
              and @min_value < 0
              and @max_value > @type_max - abs(@min_value)
                then 0
            else 1
        end;

    if @span_fits = 1 and abs(@increment_by) > @max_value - @min_value
        throw 50000, N'create_sequence: the absolute value of "increment" cannot exceed the difference between "min" and "max".', 1;

    if @start_with < @min_value or @start_with > @max_value
        throw 50000, N'create_sequence: "start" must be between "min" and "max".', 1;

    ------------------------------------------------------------------
    -- 6. Build the DDL
    ------------------------------------------------------------------
    declare
        @start_text   nvarchar(50) = convert(nvarchar(50), @start_with),
        @increment_text nvarchar(50) = convert(nvarchar(50), @increment_by),
        @min_text     nvarchar(50) = convert(nvarchar(50), @min_value),
        @max_text     nvarchar(50) = convert(nvarchar(50), @max_value);

    declare @cycle_clause nvarchar(20) =
        case when @cycle = 1 then N'cycle' else N'no cycle' end;

    declare @cache_clause nvarchar(100) =
        case
            when @cache = 0 then N'no cache'
            when @cache_size is not null then N'cache ' + cast(@cache_size as nvarchar(20))
            else N'cache'
        end;

    declare @ddl_create nvarchar(max) =
        N'create sequence ' + @quoted_name
        + N' as ' + @normalized_type
        + N' start with ' + @start_text
        + N' increment by ' + @increment_text
        + N' minvalue ' + @min_text
        + N' maxvalue ' + @max_text
        + N' ' + @cycle_clause
        + N' ' + @cache_clause + N';';

    declare @ddl_drop nvarchar(max) =
        N'drop sequence if exists ' + @quoted_name + N';';

    declare @ddl_recreate nvarchar(max) =
        @ddl_drop + char(13) + char(10) + @ddl_create;

    ------------------------------------------------------------------
    -- 7. Applock + transaction
    ------------------------------------------------------------------
    declare @lock_resource nvarchar(255) =
        N'create_sequence:'
        + quotename(@db) + N'.' + quotename(@schema) + N'.' + quotename(@sequence);

    declare
        @lock_rc           int,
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
                throw 50020, N'create_sequence: the caller transaction is not committable.', 1;

            save transaction cs_savepoint;
            set @savepoint_created = 1;
        end;

        exec @lock_rc = sp_getapplock
            @Resource    = @lock_resource,
            @LockMode    = N'Exclusive',
            @LockOwner   = N'Transaction',
            @LockTimeout = @timeout;

        if @lock_rc < 0
            throw 50003, N'create_sequence: could not acquire lock within timeout.', 1;

        ------------------------------------------------------------------
        -- 8. Read the existing state (under the lock)
        ------------------------------------------------------------------
        declare @existing table
        (
            [object_id]         int,
            [schema_id]         int,
            [schema]            sysname,
            [name]              sysname,

            [type]              sysname,
            [system_type_id]    int,
            [user_type_id]      int,

            [precision]         tinyint,
            [scale]             tinyint,

            [start_value]       decimal(38,0),
            [increment]         decimal(38,0),
            [minimum_value]     decimal(38,0),
            [maximum_value]     decimal(38,0),
            [current_value]     decimal(38,0),

            [is_cycling]        bit,
            [is_cached]         bit,
            [cache_size]        int,
            [is_exhausted]      bit,
            [last_used_value]   decimal(38,0),

            [create_date]       datetime,
            [modify_date]       datetime,

            [ms_shipped]        bit,
            [published]         bit,
            [schema_published]  bit
        );

        insert into @existing
        (
            [object_id]       ,
            [schema_id]       ,
            [schema]          ,
            [name]            ,
							  
            [type]            ,
            [system_type_id]  ,
            [user_type_id]    ,
							  
            [precision]       ,
            [scale]           ,
							  
            [start_value]     ,
            [increment]       ,
            [minimum_value]   ,
            [maximum_value]   ,
            [current_value]   ,
							  
            [is_cycling]      ,
            [is_cached]       ,
            [cache_size]      ,
            [is_exhausted]    ,
            [last_used_value] ,
							  
            [create_date]     ,
            [modify_date]     ,
							  
            [ms_shipped]      ,
            [published]       ,
            [schema_published]
        )
        select
            [object_id]       ,
            [schema_id]       ,
            [schema]          ,
            [name]            ,
							  
            [type]            ,
            [system_type_id]  ,
            [user_type_id]    ,
							  
            [precision]       ,
            [scale]           ,
							  
            [start_value]     ,
            [increment]       ,
            [minimum_value]   ,
            [maximum_value]   ,
            [current_value]   ,
							  
            [is_cycling]      ,
            [is_cached]       ,
            [cache_size]      ,
            [is_exhausted]    ,
            [last_used_value] ,
							  
            [create_date]     ,
            [modify_date]     ,
							  
            [ms_shipped]      ,
            [published]       ,
            [schema_published]
        from $(SchemaName).sequence_info(@quoted_name);

        ------------------------------------------------------------------
        -- 9. Create path
        ------------------------------------------------------------------
        if not exists (select 1 from @existing)
        begin
            if object_id(quotename(@schema) + N'.' + quotename(@sequence)) is not null
                throw 50010, N'create_sequence: an object with that name already exists; drop it manually first.', 1;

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

            select status = N'CREATED', detail = N'sequence created';
            return;
        end;

        ------------------------------------------------------------------
        -- 10. Converge path
        ------------------------------------------------------------------
        declare
            @ex_system_type_id int,
            @ex_precision      tinyint,
            @ex_scale          tinyint,
            @ex_start_value    decimal(38,0),
            @ex_increment      decimal(38,0),
            @ex_minimum_value  decimal(38,0),
            @ex_maximum_value  decimal(38,0),
            @ex_current_value  decimal(38,0),
            @ex_is_cycling     bit,
            @ex_is_cached      bit,
            @ex_cache_size     int;

        select
            @ex_system_type_id = [system_type_id],
            @ex_precision      = [precision],
            @ex_scale          = [scale],
            @ex_start_value    = [start_value],
            @ex_increment      = [increment],
            @ex_minimum_value  = [minimum_value],
            @ex_maximum_value  = [maximum_value],
            @ex_current_value  = [current_value],
            @ex_is_cycling     = [is_cycling],
            @ex_is_cached      = [is_cached],
            @ex_cache_size     = [cache_size]
        from @existing;

        declare
            @spec_type_group int =
                case when @system_type_id in (106, 108) then 106 else @system_type_id end,
            @ex_type_group   int =
                case when @ex_system_type_id in (106, 108) then 106 else @ex_system_type_id end;

        declare @type_diff bit = 0;

        if @spec_type_group <> @ex_type_group
           or @precision <> @ex_precision
           or @scale <> @ex_scale
            set @type_diff = 1;

        declare
            @start_diff      bit = case when @start_with   <> @ex_start_value   then 1 else 0 end,
            @increment_diff  bit = case when @increment_by <> @ex_increment     then 1 else 0 end,
            @min_diff        bit = case when @min_value    <> @ex_minimum_value then 1 else 0 end,
            @max_diff        bit = case when @max_value    <> @ex_maximum_value then 1 else 0 end,
            @cycle_diff      bit = case when @cycle        <> @ex_is_cycling    then 1 else 0 end,
            @cache_diff      bit = case when @cache        <> @ex_is_cached     then 1 else 0 end,
            @cache_size_diff bit = 0;

        if @cache_size is not null
           and @cache = 1
           and @cache_size <> isnull(@ex_cache_size, -1)
            set @cache_size_diff = 1;

        declare @diff bit =
            case
                when @start_diff = 1
                  or @increment_diff = 1
                  or @min_diff = 1
                  or @max_diff = 1
                  or @cycle_diff = 1
                  or @cache_diff = 1
                  or @cache_size_diff = 1
                    then 1
                else 0
            end;

        -- ALTER SEQUENCE fails when the current value is outside the new
        -- range, so restart into the range when that is the case.
        declare @reset_current bit =
            case
                when @ex_current_value < @min_value
                  or @ex_current_value > @max_value
                    then 1
                else 0
            end;

        ------------------------------------------------------------------
        -- 11. Recreate path (type change or forced rebuild)
        ------------------------------------------------------------------
        if @type_diff = 1 or @rebuild = 1
        begin
            if @dry_run = 1
            begin
                if @started_transaction = 1
                    commit transaction;

                select status = N'DRY RUN', detail = @ddl_recreate;
                return;
            end;

            exec sp_executesql @ddl_recreate;

            if @started_transaction = 1
                commit transaction;

            select
                status = N'ALTERED',
                detail = case
                             when @type_diff = 1 then N'sequence recreated'
                             else N'sequence rebuilt'
                         end;
            return;
        end;

        ------------------------------------------------------------------
        -- 12. No-change path
        ------------------------------------------------------------------
        if @diff = 0 and @reset_current = 0
        begin
            if @started_transaction = 1
                commit transaction;

            select status = N'NO CHANGE', detail = N'sequence already matches spec';
            return;
        end;

        ------------------------------------------------------------------
        -- 13. Alter path
        ------------------------------------------------------------------
        declare @alter_clauses nvarchar(max) = N'';

        if @start_diff = 1 or @reset_current = 1
            set @alter_clauses += N' restart with ' + @start_text;

        if @increment_diff = 1
            set @alter_clauses += N' increment by ' + @increment_text;

        if @min_diff = 1
            set @alter_clauses += N' minvalue ' + @min_text;

        if @max_diff = 1
            set @alter_clauses += N' maxvalue ' + @max_text;

        if @cycle_diff = 1
            set @alter_clauses += N' ' + @cycle_clause;

        if @cache_diff = 1 or @cache_size_diff = 1
            set @alter_clauses += N' ' + @cache_clause;

        declare @ddl_alter nvarchar(max) =
            N'alter sequence ' + @quoted_name + @alter_clauses + N';';

        if @dry_run = 1
        begin
            if @started_transaction = 1
                commit transaction;

            select status = N'DRY RUN', detail = @ddl_alter;
            return;
        end;

        exec sp_executesql @ddl_alter;

        if @started_transaction = 1
            commit transaction;

        select
            status = N'ALTERED',
            detail = case
                         when @reset_current = 1 then N'sequence altered (current value reset)'
                         else N'sequence altered'
                     end;
    end try
    begin catch
        if @started_transaction = 1
        begin
            if xact_state() <> 0
                rollback transaction;
        end
        else if @savepoint_created = 1 and xact_state() = 1
        begin
            rollback transaction cs_savepoint;
        end;

        throw;
    end catch;
end;
go

/*  =============================================
    $(SchemaName).create_seq
    =============================================
    Thin wrapper; all behavior and errors are those of $(SchemaName).create_sequence.

    Example:
        exec $(SchemaName).create_seq @spec = N'{ "name": "order_numbers" }';
    ============================================= */
create or alter procedure $(SchemaName).create_seq
    @spec nvarchar(max)
as
begin
    set nocount on;

    exec $(SchemaName).create_sequence @spec
end
go