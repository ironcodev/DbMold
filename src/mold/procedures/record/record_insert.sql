/*=============================================
  $(SchemaName).record_insert
  =============================================

  Inserts a single row into the given table from a JSON payload and
  returns a one-row result set describing the outcome: status, detail,
  and the newly generated identity value when applicable.

  Input (@spec nvarchar(max)):
    {
      "table":    "dbo.Products",        -- target table; schema-, db- and temp-qualified forms supported
      "data":     { "name": "x", ... },  -- row payload: column name -> value
      "identity": "Id",                  -- optional; name of the identity column to report
      "dryRun":   false,                 -- optional; if true, emit the generated SQL instead of executing it
      "onError": "throw",                -- optional if "return", it does not throws on errors. default is "throw".
      "resultTable": "#tmp_results"      -- optional; write the result row into this table instead of returning it
    }

  Result: one row (status, detail, identity).
    status    'INSERTED' | 'DRY RUN' | 'ERROR'
    detail    human summary, the generated SQL for a dry run, or
              "error <number>: <message>" when onError = "return"
    identity  value of the identity column (or its new value); NULL if
              none, on dry run, or on error

  Notes:
    - @spec is validated with $(SchemaName)._validate_json_spec (@type = 'object'),
      so null/empty/whitespace specs and non-object roots are rejected.
    - Unknown properties are rejected; only "table", "data", "identity"
      and "dryRun" are accepted.
    - "table" is resolved with $(SchemaName).parse_table_name, which handles
      'Table', 'Schema.Table', 'Db.Schema.Table', bracketed names and
      temp tables (#x / ##x). An unresolvable name is rejected; a missing
      table raises "Table not found.".
    - "data" must be a JSON object with at least one property. Each
      property name is validated as an identifier via
      $(SchemaName)._validate_where_expression, then quoted with
      $(SchemaName).quote_name so injection attempts are neutralized.
    - Property values are converted to SQL literals by JSON type:
        string  -> N'...'   (single quotes doubled)
        number  -> as-is
        boolean -> 1 / 0
        null    -> NULL
      Arrays and nested objects are rejected; only primitives and null
      are accepted.
    - "identity" is optional. When supplied it must be a string and
      match a column on the target table that is marked as identity;
      the generated insert uses SCOPE_IDENTITY() to capture the new
      value. If the table has no identity column and "identity" was
      supplied, the call fails.
    - Column list is emitted in the order the properties appear in the
      "data" object (JSON document order), preserving deterministic SQL.
    - The insert is executed via sp_executesql; on success the row is
      reflected back as status 'INSERTED'. On dryRun, no insert happens
      and detail carries the generated SQL.
    - "resultTable" is an optional string naming a table that must have
      columns [status], [detail], [identity]. When supplied, the result
      row is inserted into that table and no result set is returned via
      select; the caller can then read the rows back itself. The table
      name is resolved with $(SchemaName).parse_table_name, so temp
      tables (#x) and schema/db-qualified names all work. Useful for
      batch callers like record_bulk_insert.

  Raises:
    50000  spec failed JSON/object validation (_validate_json_spec)
    50001  a column identifier or expression failed validation
    50004  record_insert-specific validation failure:
             - required property missing ("table" or "data")
             - unknown property present
             - "table" not a non-empty string
             - "data" not a JSON object, or empty
             - "identity" not a string, or not an identity column
             - "dryRun" not a boolean
             - a "data" value is not a primitive or null
             - table name could not be resolved / table does not exist
    50005  SQL execution failed (e.g. constraint violation, type mismatch)

Depends on:
    $(SchemaName)._validate_json_spec
    $(SchemaName).parse_table_name
    $(SchemaName)._validate_where_expression
    $(SchemaName).quote_name
============================================= */
create or alter proc $(SchemaName).record_insert
    @spec nvarchar(max)
as
begin
    set nocount on;

    declare @validated_spec nvarchar(max);
    declare @validated int;
    declare @err_detail nvarchar(2000);

    exec @validated = $(SchemaName)._validate_json_spec
        @owner = N'record_insert',
        @type = 'object',
        @spec = @spec,
        @validated_spec = @validated_spec out;

    if @validated = 0
        throw 50004, 'A record_insert specification is required.', 1;

    declare @table nvarchar(max);
    declare @data nvarchar(max);
    declare @identity_col nvarchar(max);
    declare @dry_run bit = 0;

    declare @table_type int;
    declare @data_type int;
    declare @identity_type int;
    declare @dry_run_type int;

    declare @properties table
    (
        property_name nvarchar(4000),
        property_value nvarchar(max),
        property_type int
    );

    insert into @properties (property_name, property_value, property_type)
    select [key], [value], [type]
    from openjson(@validated_spec);

    if exists
    (
        select 1
        from @properties
        where lower(property_name) not in (N'table', N'data', N'identity', N'dryrun', N'onerror', N'resulttable')
    )
        throw 50004, 'Unsupported property in record_insert specification.', 1;

    -- table (required, non-empty string)
    if (select count(*) from @properties where lower(property_name) = N'table') <> 1
        throw 50004, 'The record_insert specification must contain exactly one table property.', 1;

    select @table = property_value, @table_type = property_type
    from @properties
    where lower(property_name) = N'table';

    if @table_type <> 1 or len(ltrim(rtrim(@table))) = 0
        throw 50004, 'The table property must be a non-empty string.', 1;

    -- data (required, object)
    if (select count(*) from @properties where lower(property_name) = N'data') <> 1
        throw 50004, 'The record_insert specification must contain exactly one data property.', 1;

    select @data = property_value, @data_type = property_type
    from @properties
    where lower(property_name) = N'data';

    if @data_type <> 5
        throw 50004, 'The data property must be a JSON object.', 1;

    -- identity (optional, string)
    select @identity_col = property_value, @identity_type = property_type
    from @properties
    where lower(property_name) = N'identity';

    if @identity_type is not null and @identity_type <> 1
        throw 50004, 'The identity property must be a string.', 1;

    if @identity_type = 1 and len(ltrim(rtrim(@identity_col))) = 0
        throw 50004, 'The identity property cannot be empty.', 1;

    -- dryRun (optional, boolean)
    select @dry_run_type = property_type
    from @properties
    where lower(property_name) = N'dryrun';

    if @dry_run_type is not null and @dry_run_type <> 3
        throw 50004, 'The dryRun property must be a boolean.', 1;

    select @dry_run = case when property_type = 3 and property_value = N'true' then 1 else 0 end
    from @properties
    where lower(property_name) = N'dryrun';

    -- resultTable (optional, string)
    declare @result_table nvarchar(max);
    declare @result_table_type int;

    select @result_table = property_value, @result_table_type = property_type
    from @properties
    where lower(property_name) = N'resulttable';

    if @result_table_type is not null and @result_table_type <> 1
        throw 50004, 'The resultTable property must be a string.', 1;

    if @result_table_type = 1 and len(ltrim(rtrim(@result_table))) = 0
        throw 50004, 'The resultTable property cannot be empty.', 1;

    -- onError (optional, 'throw' | 'return'; default 'throw')
    declare @on_error nvarchar(20) = N'throw';
    declare @on_error_type int;

    select @on_error_type = property_type, @on_error = lower(property_value)
    from @properties
    where lower(property_name) = N'onerror';

    if @on_error_type is not null
       and (@on_error_type <> 1 or @on_error not in (N'throw', N'return'))
        throw 50004, 'The onError property must be ''throw'' or ''return''.', 1;

    -- Resolve the table.
    declare @table_info table
    (
        [object_id]     int null,
        [db]            sysname null,
        [schema]        sysname null,
        [table]         sysname null,
        [column]        sysname null,
        [real_table]    sysname null,
        [quoted_table]  $(SchemaName).object_name null,
        [quoted_column] $(SchemaName).object_name null
    );

    insert into @table_info
    select *
    from $(SchemaName).parse_table_name(@table);

    declare @object_id int;
    declare @quoted_table $(SchemaName).object_name;
    declare @db sysname;
    declare @schema sysname;
    declare @table_only sysname;

    select
        @object_id = [object_id],
        @quoted_table = [quoted_table],
        @db = [db],
        @schema = [schema],
        @table_only = [table]
    from @table_info;

    if @quoted_table is null
        throw 50004, 'Invalid table name.', 1;

    if @object_id is null
        throw 50004, 'Table not found.', 1;

    -- Validate the identity column, if supplied.
    declare @quoted_identity_col $(SchemaName).object_name = null;
    declare @identity_column_id int = null;

    if @identity_col is not null
    begin
        if @db = N'tempdb'
            select
                @identity_column_id = c.column_id,
                @quoted_identity_col = $(SchemaName).quote_name(null, null, null, @identity_col)
            from tempdb.sys.columns c
            where c.object_id = @object_id
              and c.name = @identity_col
              and c.is_identity = 1;
        else
            select
                @identity_column_id = c.column_id,
                @quoted_identity_col = $(SchemaName).quote_name(null, null, null, @identity_col)
            from sys.columns c
            where c.object_id = @object_id
              and c.name = @identity_col
              and c.is_identity = 1;

        if @identity_column_id is null
            throw 50004, 'The specified identity column was not found or is not an identity column.', 1;
    end;

    -- Resolve the result table, if supplied.
    declare @quoted_result_table $(SchemaName).object_name = null;

    if @result_table is not null
    begin
        declare @result_table_info table
        (
            [object_id]     int null,
            [db]            sysname null,
            [schema]        sysname null,
            [table]         sysname null,
            [column]        sysname null,
            [real_table]    sysname null,
            [quoted_table]  $(SchemaName).object_name null,
            [quoted_column] $(SchemaName).object_name null
        );

        insert into @result_table_info
        select *
        from $(SchemaName).parse_table_name(@result_table);

        declare @rt_object_id int;

        select
            @rt_object_id = [object_id],
            @quoted_result_table = [quoted_table]
        from @result_table_info;

        if @quoted_result_table is null
            throw 50004, 'Invalid resultTable name.', 1;

        if @rt_object_id is null
            throw 50004, 'The resultTable was not found.', 1;

        -- Verify the required columns exist.
        declare @rt_db sysname;
        select @rt_db = [db] from @result_table_info;

        if @rt_db = N'tempdb'
        begin
            if not exists (select 1 from tempdb.sys.columns where object_id = @rt_object_id and name = N'status')
            or not exists (select 1 from tempdb.sys.columns where object_id = @rt_object_id and name = N'detail')
            or not exists (select 1 from tempdb.sys.columns where object_id = @rt_object_id and name = N'identity')
                throw 50004, 'The resultTable must have columns [status], [detail], [identity].', 1;
        end
        else
        begin
            if not exists (select 1 from sys.columns where object_id = @rt_object_id and name = N'status')
            or not exists (select 1 from sys.columns where object_id = @rt_object_id and name = N'detail')
            or not exists (select 1 from sys.columns where object_id = @rt_object_id and name = N'identity')
                throw 50004, 'The resultTable must have columns [status], [detail], [identity].', 1;
        end;
    end;

    -- Build column/value lists from the data object.
    declare @columns table
    (
        col_id int identity(1, 1) primary key,
        column_name nvarchar(4000),
        quoted_column nvarchar(4000),
        value_sql nvarchar(max)
    );

    declare @key nvarchar(4000);
    declare @value nvarchar(max);
    declare @type int;

    declare data_cursor cursor local fast_forward for
        select [key], [value], [type]
        from openjson(@data);

    open data_cursor;

    fetch next from data_cursor into @key, @value, @type;

    while @@fetch_status = 0
    begin
        if @type not in (0, 1, 2, 3)
            throw 50004, 'Data values must be primitives or null.', 1;

        declare @safe_col nvarchar(max);
        exec $(SchemaName)._validate_where_expression
            @expression = @key,
            @result = @safe_col out;

        declare @sql_value nvarchar(max) =
            case @type
                when 0 then N'NULL'
                when 1 then N'N''' + replace(@value, N'''', N'''''') + N''''
                when 2 then @value
                when 3 then case @value when N'true' then N'1' else N'0' end
            end;

        insert into @columns (column_name, quoted_column, value_sql)
        values (@key, $(SchemaName).quote_name(null, null, null, @key), @sql_value);

        fetch next from data_cursor into @key, @value, @type;
    end;

    close data_cursor;
    deallocate data_cursor;

    if not exists (select 1 from @columns)
        throw 50004, 'The data object cannot be empty.', 1;

    -- Verify all NOT NULL columns without default or identity are supplied.
    declare @missing nvarchar(max);

    select @missing = string_agg(ci.column_name, N', ') within group (order by ci.column_id)
    from $(SchemaName).column_info(
        quotename(@schema) + N'.' + quotename(@table_only)
    ) ci
    where ci.is_nullable = 0
        and ci.is_identity = 0
        and ci.is_computed = 0
        and ci.default_value is null
        and not exists (select 1 from @columns where column_name = ci.column_name);

    if @missing is not null
    begin
        set @err_detail = 'Missing required column(s): ' + @missing;
        throw 50004, @err_detail, 1;
    end

    declare @col_list nvarchar(max);
    declare @val_list nvarchar(max);

    select @col_list = string_agg(cast(quoted_column as nvarchar(max)), N', ') within group (order by col_id)
    from @columns;

    select @val_list = string_agg(cast(value_sql as nvarchar(max)), N', ') within group (order by col_id)
    from @columns;

    -- Compose the INSERT.
    declare @sql nvarchar(max);
    declare @returns_identity bit = case when @identity_col is not null then 1 else 0 end;

    if @returns_identity = 1
        set @sql =
            N'set @id_out = null; ' +
            N'insert into ' + @quoted_table + N' (' + @col_list + N') values (' + @val_list + N'); ' +
            N'set @id_out = convert(bigint, scope_identity());';
    else
        set @sql =
            N'insert into ' + @quoted_table + N' (' + @col_list + N') values (' + @val_list + N');';

    declare @stmt nvarchar(max)

    if @dry_run = 1
    begin
        if @quoted_result_table is not null
        begin
            set @stmt =
                N'insert into ' + @quoted_result_table +
                N' ([status], [detail], [identity]) values (N''DRY RUN'', @sql, null);';

            exec sp_executesql @stmt, N'@sql nvarchar(max)', @sql = @sql;
        end
        else
            select
                [status] = 'DRY RUN',
                [detail] = @sql,
                [identity] = cast(null as bigint);

        return;
    end;

    declare @new_id bigint = null;
    declare @row_count int = 0;

    begin try
        if @returns_identity = 1
            exec sp_executesql @sql, N'@id_out bigint out', @id_out = @new_id out;
        else
            exec sp_executesql @sql;
    end try
    begin catch
        if @on_error = N'return'
        begin
            set @err_detail =
                N'error ' + cast(error_number() as nvarchar(20)) +
                N': ' + error_message();

            if @quoted_result_table is not null
            begin
                set @stmt =
                    N'insert into ' + @quoted_result_table +
                    N' ([status], [detail], [identity]) values (N''ERROR'', @detail, null);';

                exec sp_executesql @stmt, N'@detail nvarchar(2000)', @detail = @err_detail;
            end
            else
                select
                    [status] = 'ERROR',
                    [detail] = @err_detail,
                    [identity] = cast(null as bigint);
            return;
        end;

        declare @msg nvarchar(2000) = error_message();
        throw 50005, @msg, 1;
    end catch;

    if @quoted_result_table is not null
    begin
        set @stmt =
            N'insert into ' + @quoted_result_table +
            N' ([status], [detail], [identity]) values (N''INSERTED'', @detail, @id);';

        declare @ok_detail nvarchar(2000) = N'1 row inserted into ' + @quoted_table;

        exec sp_executesql @stmt,
            N'@detail nvarchar(2000), @id bigint',
            @detail = @ok_detail, @id = @new_id;
    end
    else
        select
            [status] = 'INSERTED',
            [detail] = N'1 row inserted into ' + @quoted_table,
            [identity] = @new_id;
end;
go