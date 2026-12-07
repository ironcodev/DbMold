-- =============================================
-- $(SchemaName).create_type
-- =============================================
-- Creates or converges a user-defined TYPE from a JSON specification:
-- an alias (user-defined data) type via "base_type", or a table type via
-- "columns". Idempotent: re-running the same @spec is safe.
--
-- Input (@spec nvarchar(max)):
--   Alias type:
--   {
--     "name":      "dbo.phone_number",  -- required: Type | Schema.Type | Db.Schema.Type
--     "base_type": "varchar(20)",       -- required; base type declaration (parse_type)
--     "nullable":  false,               -- optional, default false
--     "rebuild":   false,               -- optional; force drop + create
--     "dryRun":    false,               -- optional
--     "timeout":   10000                -- optional, app-lock timeout ms
--   }
--
--   Table type:
--   {
--     "name":    "dbo.phone_list",      -- required: Type | Schema.Type | Db.Schema.Type
--     "columns": [                      -- required; one object per column
--       { "name": "phone",  "type": "varchar(20)", "nullable": false },
--       { "name": "is_primary", "type": "bit" }
--     ],
--     "rebuild": false,                 -- optional; force drop + create
--     "dryRun":  false,                 -- optional
--     "timeout": 10000                  -- optional, app-lock timeout ms
--   }
--
--   Exactly one of "base_type" or "columns" is required. "nullable" is only
--   valid with "base_type". The old property name "type" was renamed to
--   "base_type" and is rejected with a hint.
--
--   Alias base types are parsed by parse_type and must be one SQL Server
--   allows for an alias type: bigint, int, smallint, tinyint, binary,
--   varbinary, bit, char, nchar, nvarchar, varchar, date, datetime,
--   datetime2, datetimeoffset, smalldatetime, time, decimal, numeric,
--   float, real, image, money, smallmoney, sql_variant, text, ntext,
--   uniqueidentifier (and their synonyms). A user-defined or assembly type
--   cannot be the base type, and sysname, xml, geography, geometry,
--   hierarchyid, timestamp/rowversion are rejected with 50002.
--
--   Nullability (alias types): a trailing '?' on "base_type" means nullable.
--   "nullable" is optional and defaults to false (DbMold's default);
--   explicitly setting "nullable": false together with a trailing '?' is a
--   conflict.
--
--   Table type columns: each column object supports:
--     "name"     required, a nonempty identifier of at most 128 characters;
--     "type"     required, a T-SQL type declaration parsed by parse_type;
--     "nullable" optional JSON boolean, default false. A trailing '?' on
--                "type" also means nullable; an explicit false conflicts.
--   Column order is significant. Identity, default, computed, collation,
--   constraints, and indexes on a table type are not managed.
--
-- Generated DDL:
--   alias: create type [schema].[name] from <base_type> <null|not null>;
--   table: create type [schema].[name] as table
--          (
--              [column] <type> <null|not null>,
--              ...
--          );
--
-- Result: one row (status, detail).
--   status  'CREATED' | 'ALTERED' | 'NO CHANGE' | 'DRY RUN'
--   detail  human summary, or the SQL for a dry run.
--
-- Behavior:
--   - The current state is read from sys.types (and sys.columns for a table
--     type) under an exclusive application lock.
--   - Absent type            -> create (CREATED, or DRY RUN with the SQL).
--   - Present & identical    -> NO CHANGE.
--   - Present & different    -> drop type + create type in one batch
--     (ALTERED). SQL Server has no ALTER TYPE, so any difference recreates.
--   - "rebuild": true        -> recreate even when identical (ALTERED).
--   - Alias compared attributes: system_type_id (decimal 106 and numeric 108
--     are the same family), character/binary length for char, varchar, nchar,
--     nvarchar, binary, varbinary (nchar/nvarchar compared in characters,
--     -1 = max), precision + scale for decimal/numeric, scale for time,
--     datetime2, datetimeoffset, and is_nullable.
--   - Table type compared attributes: column count, column order, column
--     name, user_type_id, character/binary length, decimal/numeric precision
--     and scale, time-family scale, and is_nullable.
--   - An alias/table type kind mismatch throws 50010. Use the other property
--     or drop the type manually first.
--   - Before a recreate (and only when dryRun = 0) a dependency gate throws
--     50010 when a column, a parameter, or a $(SchemaName).type_dependencies
--     entry uses the existing type.
--   - An existing table type or CLR user type using an alias name throws
--     50010. A memory-optimized table type is not supported (50010).
--   - Current database only. Types are schema-scoped objects; temp type
--     names are not supported.
--
-- Reserved error states:
--   50000  invalid @spec (bad JSON, missing/empty/invalid name, missing
--          schema, four-part name, cross-database name, temp name, legacy
--          "type" property, both or neither of "base_type"/"columns",
--          "nullable" with "columns", invalid/empty columns JSON, unknown or
--          duplicate column property, invalid/duplicate column name,
--          missing/empty column type, non-boolean column nullable)
--   50002  invalid or unsupported base type or column type (a
--          user-defined/assembly base type, a system type outside the alias
--          base-type list, sysname, binary(max), char(max), nchar(max)), or
--          the nullable conflict
--   50003  could not acquire the app lock within timeout
--   50010  existing kind mismatch (alias vs table), an unsupported
--          memory-optimized table type, or dependent objects blocking a
--          recreate
--   50020  caller transaction is not committable
--
-- Depends on:
--      $(SchemaName).is_empty
--      $(SchemaName).parse_table_name
--      $(SchemaName).parse_type
--      $(SchemaName).type_dependencies
--
-- Examples:
--   exec $(SchemaName).create_type @spec = N'{
--       "name": "dbo.phone_number",
--       "base_type": "varchar(20)"
--   }';
--
--   exec $(SchemaName).create_type @spec = N'{
--       "name": "sales.money_amount",
--       "base_type": "decimal(10,2)",
--       "nullable": true
--   }';
--
--   exec $(SchemaName).create_type @spec = N'{
--       "name": "dbo.phone_list",
--       "columns": [
--           { "name": "phone", "type": "varchar(20)", "nullable": false },
--           { "name": "is_primary", "type": "bit" }
--       ]
--   }';
-- =============================================
create or alter procedure $(SchemaName).create_type
    @spec nvarchar(max)
as
begin
    set nocount on;
    set xact_abort off;

    ------------------------------------------------------------------
    -- 1. Parse @spec
    ------------------------------------------------------------------
    declare
        @name               nvarchar(1000),
        @base_type          nvarchar(4000),
        @columns_json       nvarchar(max),
        @base_type_supplied bit,
        @columns_supplied   bit,
        @nullable_text      nvarchar(100),
        @nullable_supplied  bit,
        @rebuild            bit,
        @dry_run            bit,
        @timeout            int,
        @kind               varchar(5),
        @msg                nvarchar(2048),
        @vjr                int,
        @_spec              nvarchar(max);

    exec @vjr = $(SchemaName)._validate_json_spec N'create_type', N'object', @spec, @_spec out;

    if @vjr = 0
        return;

    if exists
    (
        select 1
        from openjson(@_spec)
        where [key] = N'type'
    )
        throw 50000, N'create_type: "type" was renamed to "base_type".', 1;

    if exists
    (
        select 1
        from openjson(@_spec)
        where [key] in (N'name', N'base_type')
          and [type] not in (0, 1)
    )
        throw 50000, N'create_type: "name" and "base_type" must be strings.', 1;

    select
        @name          = j.[name],
        @base_type     = j.[base_type],
        @nullable_text = json_value(@_spec, N'$.nullable'),
        @rebuild       = isnull(try_cast(json_value(@_spec, N'$.rebuild') as bit), 0),
        @dry_run       = isnull(try_cast(json_value(@_spec, N'$.dryRun')  as bit), 0),
        @timeout       = isnull(try_cast(json_value(@_spec, N'$.timeout') as int), 10000)
    from openjson(@_spec)
    with
    (
        [name]      nvarchar(1000) N'$.name',
        [base_type] nvarchar(4000) N'$.base_type'
    ) j;

    set @base_type_supplied =
        case when exists (select 1 from openjson(@_spec) where [key] = N'base_type') then 1 else 0 end;

    set @columns_supplied =
        case when exists (select 1 from openjson(@_spec) where [key] = N'columns') then 1 else 0 end;

    set @nullable_supplied =
        case when exists (select 1 from openjson(@_spec) where [key] = N'nullable') then 1 else 0 end;

    if @name is null or $(SchemaName).is_empty(@name) = 1
        throw 50000, N'create_type: "name" is required.', 1;

    if @base_type_supplied = 1 and @columns_supplied = 1
        throw 50000, N'create_type: use either "base_type" or "columns", not both.', 1;

    if @base_type_supplied = 0 and @columns_supplied = 0
        throw 50000, N'create_type: either "base_type" or "columns" is required.', 1;

    if @columns_supplied = 1 and @nullable_supplied = 1
        throw 50000, N'create_type: "nullable" is only supported with "base_type".', 1;

    if @base_type_supplied = 1
    begin
        set @kind = 'alias';

        if @base_type is null or $(SchemaName).is_empty(@base_type) = 1
            throw 50000, N'create_type: "base_type" cannot be empty.', 1;
    end
    else
    begin
        set @kind = 'table';

        set @columns_json = json_query(@_spec, N'$.columns');

        if @columns_json is null
           or isjson(@columns_json) <> 1
           or exists
              (
                  select 1
                  from openjson(@_spec)
                  where [key] = N'columns'
                    and [type] <> 4
              )
            throw 50000, N'create_type: "columns" must be a JSON array.', 1;
    end;

    ------------------------------------------------------------------
    -- 2. Resolve the type name
    ------------------------------------------------------------------
    declare
        @db          sysname,
        @schema      sysname,
        @type_name   sysname,
        @column      sysname,
        @quoted_name nvarchar(1000);

    select
        @db        = p.[db],
        @schema    = p.[schema],
        @type_name = p.[table],
        @column    = p.[column]
    from $(SchemaName).parse_table_name(@name) p;

    if @type_name is null or @schema is null or @column is not null
        throw 50000, N'create_type: invalid "name".', 1;

    if left(@type_name, 1) = N'#'
        throw 50000, N'create_type: types cannot be temporary objects.', 1;

    if @db is null
        set @db = db_name();

    if @db <> db_name()
        throw 50000, N'create_type: cross-database operation is not supported.', 1;

    if schema_id(@schema) is null
        throw 50000, N'create_type: target schema does not exist.', 1;

    set @quoted_name = quotename(@schema) + N'.' + quotename(@type_name);

    ------------------------------------------------------------------
    -- 3. Parse the alias base type or the table type columns
    ------------------------------------------------------------------
    declare @parsed_type table
    (
        [type_name]        nvarchar(128) null,
        [normalized_type]  nvarchar(4000),
        [system_type_id]   int,
        [char_length]      int,
        [is_max]           bit,
        [arg1]             nvarchar(4000),
        [precision]        int,
        [scale]            int,
        [is_user_defined]  bit,
        [is_assembly_type] bit,
        [is_table_type]    bit,
        [is_valid]         bit,
        [validation_error] nvarchar(max),
        [is_nullable]      bit
    );

    declare @spec_columns table
    (
        [ordinal]          int not null,
        [name]             sysname not null,
        [normalized_type]  nvarchar(4000) null,
        [user_type_id]     int null,
        [system_type_id]   int null,
        [char_length]      int null,
        [precision]        int null,
        [scale]            int null,
        [is_nullable]      bit not null,
        [type_nullable]    bit not null,
        [is_valid]         bit not null,
        [validation_error] nvarchar(max) null
    );

    declare
        @normalized_type nvarchar(4000),
        @system_type_id  int,
        @char_length     int,
        @precision       int,
        @scale           int,
        @nullable        bit,
        @null_clause     nvarchar(10),
        @columns_list    nvarchar(max);

    if @kind = 'alias'
    begin
        insert into @parsed_type
        (
            [type_name],
            [normalized_type],
            [system_type_id],
            [char_length],
            [is_max],
            [arg1],
            [precision],
            [scale],
            [is_user_defined],
            [is_assembly_type],
            [is_table_type],
            [is_valid],
            [validation_error],
            [is_nullable]
        )
        select
            [type_name],
            [normalized_type],
            [system_type_id],
            [char_length],
            [is_max],
            [arg1],
            [precision],
            [scale],
            [is_user_defined],
            [is_assembly_type],
            [is_table_type],
            [is_valid],
            [validation_error],
            [is_nullable]
        from $(SchemaName).parse_type(@base_type);

        if (select [is_valid] from @parsed_type) = 0
        begin
            set @msg = N'create_type: '
                     + isnull((select [validation_error] from @parsed_type), N'invalid base type.');
            throw 50002, @msg, 1;
        end;

        if (select [is_user_defined] from @parsed_type) = 1
            throw 50002, N'create_type: a user-defined type cannot be the base type.', 1;

        -- base_type must be a type SQL Server allows for an alias type
        if (select [system_type_id] from @parsed_type) not in
           (
               127, 56, 52, 48,                 -- bigint, int, smallint, tinyint
               173, 165,                        -- binary, varbinary
               104,                             -- bit
               175, 239, 231, 167,              -- char, nchar, nvarchar, varchar
               40, 61, 42, 43, 58, 41,          -- date, datetime, datetime2, datetimeoffset, smalldatetime, time
               106, 108,                        -- decimal, numeric
               62, 59,                          -- float, real
               34,                              -- image
               60, 122,                         -- money, smallmoney
               98,                              -- sql_variant
               35, 99,                          -- text, ntext
               36                               -- uniqueidentifier
           )
            throw 50002, N'create_type: the base type is not supported for an alias type.', 1;

        if (select [is_max] from @parsed_type) = 1
           and (select [type_name] from @parsed_type) in (N'binary', N'char', N'nchar')
            throw 50002, N'create_type: only varchar, nvarchar, and varbinary may use (max).', 1;

        if (select [type_name] from @parsed_type) = N'sysname'
            throw 50002, N'create_type: sysname cannot be used as the base type; use nvarchar(128).', 1;

        declare @type_nullable bit =
            isnull((select [is_nullable] from @parsed_type), 0);

        if @nullable_supplied = 1
        begin
            set @nullable = try_cast(@nullable_text as bit);

            if @nullable is null
                throw 50000, N'create_type: "nullable" must be a boolean.', 1;
        end
        else
            set @nullable = @type_nullable;

        if @nullable = 0 and @type_nullable = 1
            throw 50002, N'create_type: nullability conflict. the type is set explicitly not nullable, but its "base_type" says it is nullable.', 1;

        select
            @normalized_type = [normalized_type],
            @system_type_id  = [system_type_id],
            @char_length     = [char_length],
            @precision       = [precision],
            @scale           = [scale]
        from @parsed_type;

        -- parse_type normalizes an argument-less decimal/numeric to decimal(38,0)
        -- while its "scale" output reports the generic system type's scale. Compare
        -- against the scale the generated DDL actually creates.
        if @system_type_id in (106, 108)
           and (select [arg1] from @parsed_type) is null
            set @scale = 0;

        set @null_clause = case when @nullable = 1 then N'null' else N'not null' end;
    end
    else
    begin
        declare @column_items table
        (
            [ordinal]   int not null,
            [spec_json] nvarchar(max) not null,
            [json_type] int not null
        );

        insert into @column_items
        (
            [ordinal],
            [spec_json],
            [json_type]
        )
        select
            convert(int, [key]) + 1,
            [value],
            [type]
        from openjson(@columns_json);

        if not exists (select 1 from @column_items)
            throw 50000, N'create_type: "columns" must not be empty.', 1;

        if exists (select 1 from @column_items where [json_type] <> 5)
            throw 50000, N'create_type: every column definition must be a JSON object.', 1;

        declare @column_properties table
        (
            [ordinal]        int not null,
            [property_name]  nvarchar(4000) not null,
            [property_value] nvarchar(max) null,
            [json_type]      int not null
        );

        insert into @column_properties
        (
            [ordinal],
            [property_name],
            [property_value],
            [json_type]
        )
        select
            i.[ordinal],
            p.[key],
            p.[value],
            p.[type]
        from @column_items i
            cross apply openjson(i.[spec_json]) p;

        if exists
        (
            select 1
            from @column_properties
            group by
                [ordinal],
                [property_name] collate Latin1_General_100_BIN2
            having count(*) > 1
        )
            throw 50000, N'create_type: duplicate column property.', 1;

        if exists
        (
            select 1
            from @column_properties
            where [property_name] collate Latin1_General_100_BIN2 not in
            (
                N'name',
                N'type',
                N'nullable'
            )
        )
            throw 50000, N'create_type: unknown column property.', 1;

        declare @column_work table
        (
            [ordinal]          int not null,
            [spec_json]        nvarchar(max) not null,
            [name]             nvarchar(max) null,
            [name_type]        int null,
            [type_declaration] nvarchar(max) null,
            [type_type]        int null,
            [nullable_value]   nvarchar(max) null,
            [nullable_type]    int null
        );

        insert into @column_work
        (
            [ordinal],
            [spec_json],
            [name],
            [name_type],
            [type_declaration],
            [type_type],
            [nullable_value],
            [nullable_type]
        )
        select
            i.[ordinal],
            i.[spec_json],
            nm.[value],
            nm.[type],
            ty.[value],
            ty.[type],
            nl.[value],
            nl.[type]
        from @column_items i
            outer apply
            (
                select top (1) p.[value], p.[type]
                from openjson(i.[spec_json]) p
                where p.[key] = N'name'
            ) nm
            outer apply
            (
                select top (1) p.[value], p.[type]
                from openjson(i.[spec_json]) p
                where p.[key] = N'type'
            ) ty
            outer apply
            (
                select top (1) p.[value], p.[type]
                from openjson(i.[spec_json]) p
                where p.[key] = N'nullable'
            ) nl;

        if exists
        (
            select 1
            from @column_work
            where [name_type] is null
                or [name_type] <> 1
                or nullif(ltrim(rtrim([name])), N'') is null
                or datalength([name]) > 256
        )
            throw 50000, N'create_type: every column requires a valid name of at most 128 characters.', 1;

        if exists
        (
            select 1
            from @column_work
            group by [name]
            having count(*) > 1
        )
            throw 50000, N'create_type: duplicate column names.', 1;

        if exists
        (
            select 1
            from @column_work
            where [type_type] is null
                or [type_type] <> 1
                or nullif(ltrim(rtrim([type_declaration])), N'') is null
                or datalength([type_declaration]) > 8000
        )
            throw 50000, N'create_type: every column requires a valid type declaration.', 1;

        if exists
        (
            select 1
            from @column_work
            where [nullable_type] is not null
              and
              (
                  [nullable_type] <> 3
                  or [nullable_value] not in (N'true', N'false')
              )
        )
            throw 50000, N'create_type: column "nullable" must be a JSON boolean.', 1;

        insert into @spec_columns
        (
            [ordinal],
            [name],
            [normalized_type],
            [user_type_id],
            [system_type_id],
            [char_length],
            [precision],
            [scale],
            [is_nullable],
            [type_nullable],
            [is_valid],
            [validation_error]
        )
        select
            w.[ordinal],
            convert(sysname, w.[name]),
            pt.[normalized_type],
            pt.[user_type_id],
            pt.[system_type_id],
            pt.[char_length],
            pt.[precision],
            pt.[scale],
            case
                when pt.[is_nullable] = 1 then 1
                when w.[nullable_type] = 3 and w.[nullable_value] = N'true' then 1
                else 0
            end,
            pt.[is_nullable],
            pt.[is_valid],
            pt.[validation_error]
        from @column_work w
            cross apply $(SchemaName).parse_type(w.[type_declaration]) pt;

        if exists (select 1 from @spec_columns where [is_valid] = 0)
        begin
            select top (1) @msg = [validation_error]
            from @spec_columns
            where [is_valid] = 0
            order by [ordinal];

            throw 50002, @msg, 1;
        end;

        if exists
        (
            select 1
            from @column_work w
                inner join @spec_columns s
                    on s.[ordinal] = w.[ordinal]
            where s.[type_nullable] = 1
              and w.[nullable_type] = 3
              and w.[nullable_value] = N'false'
        )
            throw 50002, N'create_type: nullability conflict. a column is set explicitly not nullable, but its "type" says it is nullable.', 1;

        select @columns_list = string_agg
        (
            convert(nvarchar(max),
                quotename([name])
                + N' ' + [normalized_type]
                + case when [is_nullable] = 1 then N' null' else N' not null' end
            ),
            N',' + char(13) + char(10) + N'    '
        ) within group (order by [ordinal])
        from @spec_columns;
    end;

    ------------------------------------------------------------------
    -- 4. Build the DDL
    ------------------------------------------------------------------
    declare @ddl_create nvarchar(max);

    if @kind = 'alias'
    begin
        set @columns_list = null;

        set @ddl_create =
            N'create type ' + @quoted_name
            + N' from ' + @normalized_type
            + N' ' + @null_clause + N';';
    end
    else
    begin
        set @ddl_create =
            N'create type ' + @quoted_name + N' as table'
            + char(13) + char(10) + N'('
            + char(13) + char(10) + N'    ' + @columns_list
            + char(13) + char(10) + N');';
    end;

    declare @ddl_drop nvarchar(max) =
        N'drop type ' + @quoted_name + N';';

    declare @ddl_recreate nvarchar(max) =
        @ddl_drop + char(13) + char(10) + @ddl_create;

    ------------------------------------------------------------------
    -- 5. Applock + transaction
    ------------------------------------------------------------------
    declare @lock_resource nvarchar(255) =
        N'create_type:' + quotename(@schema) + N'.' + quotename(@type_name);

    declare
        @lock_rc             int,
        @started_transaction bit = 0,
        @savepoint_created   bit = 0;

    begin try
        if @@trancount = 0
        begin
            begin transaction;
            set @started_transaction = 1;
        end
        else
        begin
            if xact_state() <> 1
                throw 50020, N'create_type: the caller transaction is not committable.', 1;

            save transaction ct_savepoint;
            set @savepoint_created = 1;
        end;

        exec @lock_rc = sp_getapplock
            @Resource    = @lock_resource,
            @LockMode    = N'Exclusive',
            @LockOwner   = N'Transaction',
            @LockTimeout = @timeout;

        if @lock_rc < 0
            throw 50003, N'create_type: could not acquire lock within timeout.', 1;

        ------------------------------------------------------------------
        -- 6. Read the existing type (under the lock)
        ------------------------------------------------------------------
        declare @existing table
        (
            [user_type_id]     int,
            [system_type_id]   int,
            [schema_name]      sysname,
            [base_type_name]   sysname null,
            [max_length]       smallint,
            [precision]        tinyint,
            [scale]            tinyint,
            [is_nullable]      bit,
            [is_table_type]    bit,
            [is_assembly_type] bit
        );

        insert into @existing
        (
            [user_type_id],
            [system_type_id],
            [schema_name],
            [base_type_name],
            [max_length],
            [precision],
            [scale],
            [is_nullable],
            [is_table_type],
            [is_assembly_type]
        )
        select
            t.[user_type_id],
            t.[system_type_id],
            s.[name],
            b.[name],
            t.[max_length],
            t.[precision],
            t.[scale],
            t.[is_nullable],
            t.[is_table_type],
            t.[is_assembly_type]
        from            sys.types   t
            inner join  sys.schemas s on s.[schema_id] = t.[schema_id]
            left join   sys.types   b on b.[user_type_id] = t.[system_type_id]
                                      and b.[user_type_id] = b.[system_type_id]
        where t.[is_user_defined] = 1
          and t.[name] = @type_name
          and s.[name] = @schema;

        ------------------------------------------------------------------
        -- 7. Create path
        ------------------------------------------------------------------
        if not exists (select 1 from @existing)
        begin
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

            select
                status = N'CREATED',
                detail = case when @kind = 'table' then N'table type created' else N'type created' end;
            return;
        end;

        ------------------------------------------------------------------
        -- 8. Converge path
        ------------------------------------------------------------------
        declare
            @ex_user_type_id     int,
            @ex_system_type_id   int,
            @ex_base_type_name   sysname,
            @ex_max_length       smallint,
            @ex_precision        tinyint,
            @ex_scale            tinyint,
            @ex_is_nullable      bit,
            @ex_is_table_type    bit,
            @ex_is_assembly_type bit;

        select
            @ex_user_type_id     = [user_type_id],
            @ex_system_type_id   = [system_type_id],
            @ex_base_type_name   = [base_type_name],
            @ex_max_length       = [max_length],
            @ex_precision        = [precision],
            @ex_scale            = [scale],
            @ex_is_nullable      = [is_nullable],
            @ex_is_table_type    = [is_table_type],
            @ex_is_assembly_type = [is_assembly_type]
        from @existing;

        if @ex_is_table_type = 0 and @ex_is_assembly_type = 1
            throw 50010, N'create_type: the existing type is a CLR type and cannot be replaced by an alias or table type.', 1;

        declare @diff bit = 0;

        if @kind = 'alias'
        begin
            if @ex_is_table_type = 1
                throw 50010, N'create_type: the existing type is a table type; use "columns" to converge it or drop it first.', 1;

            declare
                @spec_type_group int =
                    case when @system_type_id in (106, 108) then 106 else @system_type_id end,
                @ex_type_group   int =
                    case when @ex_system_type_id in (106, 108) then 106 else @ex_system_type_id end;

            declare @type_diff bit = 0;

            if @spec_type_group <> @ex_type_group
                set @type_diff = 1;

            if @char_length is not null
               and @ex_base_type_name in (N'char', N'varchar', N'nchar', N'nvarchar', N'binary', N'varbinary')
            begin
                declare @ex_char_length int =
                    case
                        when @ex_max_length = -1 then -1
                        when @ex_base_type_name in (N'nchar', N'nvarchar') then @ex_max_length / 2
                        else @ex_max_length
                    end;

                if @char_length <> @ex_char_length
                    set @type_diff = 1;
            end;

            if @ex_base_type_name in (N'decimal', N'numeric')
               and
               (
                   @precision <> @ex_precision
                   or @scale <> @ex_scale
               )
                set @type_diff = 1;

            if @ex_base_type_name in (N'time', N'datetime2', N'datetimeoffset')
               and @scale <> @ex_scale
                set @type_diff = 1;

            declare @nullable_diff bit =
                case when @nullable <> @ex_is_nullable then 1 else 0 end;

            if @type_diff = 1 or @nullable_diff = 1
                set @diff = 1;
        end
        else
        begin
            if @ex_is_table_type = 0
                throw 50010, N'create_type: the existing type is an alias type; use "base_type" to converge it or drop it first.', 1;

            declare
                @ex_type_table_object_id int,
                @ex_is_memory_optimized  bit;

            select
                @ex_type_table_object_id = tt.[type_table_object_id],
                @ex_is_memory_optimized  = tt.[is_memory_optimized]
            from sys.table_types tt
            where tt.[user_type_id] = @ex_user_type_id;

            if @ex_is_memory_optimized = 1
                throw 50010, N'create_type: memory-optimized table types are not supported.', 1;

            if (select count(*) from @spec_columns)
               <>
               (select count(*) from sys.columns where [object_id] = @ex_type_table_object_id)
                set @diff = 1;
            else
            if exists
            (
                select 1
                from @spec_columns s
                    left join sys.columns c
                        on c.[object_id] = @ex_type_table_object_id
                       and c.[column_id] = s.[ordinal]
                where c.[column_id] is null
                   or c.[name] <> s.[name]
                   or c.[user_type_id] <> s.[user_type_id]
                   or c.[is_nullable] <> s.[is_nullable]
                   or (s.[user_type_id] = s.[system_type_id]
                       and s.[system_type_id] in (167, 175, 231, 239, 173, 165)
                       and s.[char_length] <>
                           case
                               when c.[max_length] = -1 then -1
                               when s.[system_type_id] in (231, 239) then c.[max_length] / 2
                               else c.[max_length]
                           end)
                   or (s.[user_type_id] = s.[system_type_id]
                       and s.[system_type_id] in (106, 108)
                       and
                       (
                           s.[precision] <> c.[precision]
                           or s.[scale] <> c.[scale]
                       ))
                   or (s.[user_type_id] = s.[system_type_id]
                       and s.[system_type_id] in (41, 42, 43)
                       and s.[scale] <> c.[scale])
            )
                set @diff = 1;
        end;

        ------------------------------------------------------------------
        -- 9. Recreate path (difference or forced rebuild)
        ------------------------------------------------------------------
        if @diff = 1 or @rebuild = 1
        begin
            if @dry_run = 1
            begin
                if @started_transaction = 1
                    commit transaction;

                select status = N'DRY RUN', detail = @ddl_recreate;
                return;
            end;

            if exists (select 1 from sys.columns where [user_type_id] = @ex_user_type_id)
               or exists (select 1 from sys.parameters where [user_type_id] = @ex_user_type_id)
               or exists (select 1 from $(SchemaName).type_dependencies(@quoted_name))
                throw 50010, N'create_type: type is referenced by dependent objects; drop them first.', 1;

            exec sp_executesql @ddl_recreate;

            if @started_transaction = 1
                commit transaction;

            select
                status = N'ALTERED',
                detail = case
                             when @kind = 'table' and @diff = 1 then N'table type recreated'
                             when @kind = 'table' then N'table type rebuilt'
                             when @diff = 1 then N'type recreated'
                             else N'type rebuilt'
                         end;
            return;
        end;

        ------------------------------------------------------------------
        -- 10. No-change path
        ------------------------------------------------------------------
        if @started_transaction = 1
            commit transaction;

        select
            status = N'NO CHANGE',
            detail = case
                         when @kind = 'table' then N'table type already matches spec'
                         else N'type already matches spec'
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
            rollback transaction ct_savepoint;
        end;

        throw;
    end catch;
end;
go
