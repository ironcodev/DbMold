/*=============================================
  $(SchemaName).record_update
  =============================================

  Updates rows in a table that satisfy a JSON WHERE predicate.
  The predicate is compiled by $(SchemaName)._build_where_clause; the
  SET assignments are built from the JSON "set" object and executed as
  a single UPDATE statement. The number of affected rows is reported.

  Input (@spec nvarchar(max)):
    {
      "table":      "dbo.Products",        -- target table; schema-, db- and temp-qualified
      "predicate":  { "price": { "between": [1000,1500] } },
                                           -- JSON object or array; see _build_where_node
      "set":        { "is_available": false, "modified_date": "`getdate()`" },
                                           -- column -> value, see value grammar below
      "dryRun":     false,                 -- optional; if true, emit the generated UPDATE
      "onError":    "throw",               -- optional; "throw" (default) or "return"
      "resultTable": "#tmp_results"        -- optional; write result row into this table
    }

  Result: one row (status, detail, updated_rows).
    status        'UPDATED' | 'DRY RUN' | 'ERROR'
    detail        human summary, the generated SQL for a dry run, or
                  "error <number>: <message>" when onError = "return"
    updated_rows  number of rows updated (NULL on dry run and on error)

  Value grammar for "set":
    - JSON string:
        * If wrapped in single backticks (`expr`), the content is
          treated as a T-SQL expression and validated for parseability
          against the target table.
        * If wrapped in double backticks (``text``), the content is
          treated as a string literal.
        * Otherwise, the value is interpreted based on the target
          column's type:
            - string-ish columns (char, varchar, nchar, nvarchar,
              text, ntext, xml, uniqueidentifier, sql_variant):
              the value is used as a string literal (quotes escaped).
            - other columns: the value is treated as a T-SQL
              expression and validated for parseability.
    - JSON number  : emitted as-is.
    - JSON boolean : emitted as 1 or 0.
    - JSON null    : emitted as SQL NULL.
    - JSON array / object : rejected.

  Notes:
    - @spec validated with $(SchemaName)._validate_json_spec (@type = 'object').
    - Unknown properties rejected; only "table", "predicate", "set",
      "dryRun", "onError" and "resultTable" are accepted.
    - "table" resolved with $(SchemaName).parse_table_name.
    - "predicate" compiled via $(SchemaName)._build_where_clause.
    - Column names inside "set" are validated by
      $(SchemaName)._validate_where_expression and then quoted; the
      qualified form returned by the validator is not used as the
      assignment target — the raw column name is quoted instead.
    - "set" must be a non-empty object.
    - Expression values are validated for parseability (syntax only)
      via $(SchemaName)._parse_sql_expression with the target table in
      scope. This resolves column references inside the expression and
      rejects malformed SQL (including statement separators).
    - "resultTable" (optional): the result row is written into that
      table; columns [status], [detail], [updated_rows] required.
    - "onError": "throw" (default) re-raises SQL execution failures
      as 50009. "return" reports the failure as an 'ERROR' row.
    - "dryRun": returns the generated UPDATE in "detail" with status
      'DRY RUN'; no rows are modified.

  Raises:
    50000  spec failed JSON/object validation (_validate_json_spec)
    50001  a predicate expression or set column failed validation
    50002  predicate could not be compiled (_build_where_node)
    50003  predicate could not be built into a WHERE clause (_build_where_clause)
    50008  record_update-specific validation failure (missing/unknown
           properties, wrong types, table/resultTable not found, empty
           set or WHERE clause)
    50009  UPDATE execution failed when onError = "throw"
    50010  a set expression failed parse validation (_parse_sql_expression)

Examples:
    exec $(SchemaName).record_update @spec = N'{
      "table": "dbo.Products",
      "predicate": { "price": { "between": [1000,1500] } },
      "set": {
        "is_available": false,
        "modified_date": "`getdate()`"
      }
    }';

    exec $(SchemaName).record_update @spec = N'{
      "table": "dbo.Products",
      "predicate": { "price": { "between": [1000,1500] } },
      "set": { "price": "`price + price * 0.10`" }
    }';

    exec $(SchemaName).record_update @spec = N'{
      "table": "dbo.Products",
      "predicate": { "price": { "between": [1000,1500] } },
      "set": { "in_stock": true, "desc": "``move to stock``" }
    }';

Depends on:
    $(SchemaName)._validate_json_spec
    $(SchemaName).parse_table_name
    $(SchemaName)._build_where_clause
    $(SchemaName)._validate_where_expression
    $(SchemaName)._parse_sql_expression
    $(SchemaName).column_info
    $(SchemaName).quote_name
============================================= */
create or alter proc $(SchemaName).record_update
    @spec nvarchar(max)
as
begin
    set nocount on;

    declare @validated_spec nvarchar(max);
    declare @validated int;

    exec @validated = $(SchemaName)._validate_json_spec
        @owner = N'record_update',
        @type = 'object',
        @spec = @spec,
        @validated_spec = @validated_spec out;

    if @validated = 0
        throw 50008, 'A record_update specification is required.', 1;

    declare @table nvarchar(max);
    declare @predicate nvarchar(max);
    declare @set_json nvarchar(max);
    declare @dry_run bit = 0;
    declare @on_error nvarchar(20) = N'throw';
    declare @result_table nvarchar(max);

    declare @table_type int;
    declare @predicate_type int;
    declare @set_type int;
    declare @dry_run_type int;
    declare @on_error_type int;
    declare @result_table_type int;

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
        where lower(property_name) not in
            (N'table', N'predicate', N'set', N'dryrun', N'onerror', N'resulttable')
    )
        throw 50008, 'Unsupported property in record_update specification.', 1;

    -- table
    if (select count(*) from @properties where lower(property_name) = N'table') <> 1
        throw 50008, 'The record_update specification must contain exactly one table property.', 1;

    select @table = property_value, @table_type = property_type
    from @properties where lower(property_name) = N'table';

    if @table_type <> 1 or len(ltrim(rtrim(@table))) = 0
        throw 50008, 'The table property must be a non-empty string.', 1;

    -- predicate
    if (select count(*) from @properties where lower(property_name) = N'predicate') <> 1
        throw 50008, 'The record_update specification must contain exactly one predicate property.', 1;

    select @predicate = property_value, @predicate_type = property_type
    from @properties where lower(property_name) = N'predicate';

    if @predicate_type not in (4, 5)
        throw 50008, 'The predicate property must be a JSON object or array.', 1;

    -- set
    if (select count(*) from @properties where lower(property_name) = N'set') <> 1
        throw 50008, 'The record_update specification must contain exactly one set property.', 1;

    select @set_json = property_value, @set_type = property_type
    from @properties where lower(property_name) = N'set';

    if @set_type <> 5
        throw 50008, 'The set property must be a JSON object.', 1;

    -- dryRun
    select @dry_run_type = property_type
    from @properties where lower(property_name) = N'dryrun';

    if @dry_run_type is not null and @dry_run_type <> 3
        throw 50008, 'The dryRun property must be a boolean.', 1;

    select @dry_run = case when property_type = 3 and property_value = N'true' then 1 else 0 end
    from @properties where lower(property_name) = N'dryrun';

    -- onError
    select @on_error_type = property_type, @on_error = lower(property_value)
    from @properties where lower(property_name) = N'onerror';

    if @on_error_type is not null
       and (@on_error_type <> 1 or @on_error not in (N'throw', N'return'))
        throw 50008, 'The onError property must be ''throw'' or ''return''.', 1;

    -- resultTable
    select @result_table = property_value, @result_table_type = property_type
    from @properties where lower(property_name) = N'resulttable';

    if @result_table_type is not null and @result_table_type <> 1
        throw 50008, 'The resultTable property must be a string.', 1;

    if @result_table_type = 1 and len(ltrim(rtrim(@result_table))) = 0
        throw 50008, 'The resultTable property cannot be empty.', 1;

    -- Resolve table.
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
        throw 50008, 'Invalid table name.', 1;

    if @object_id is null
        throw 50008, 'Table not found.', 1;

    -- Load column metadata for the target table.
    declare @columns table
    (
        column_name sysname primary key,
        type_name   sysname,
        column_type nvarchar(517)
    );

    insert into @columns (column_name, type_name, column_type)
    select
        ci.column_name,
        ci.type_name,
        ci.[type]
    from $(SchemaName).column_info(
        quotename(@schema) + N'.' + quotename(@table_only)
    ) ci;

    -- Types whose values are treated as string literals unless backticked.
    declare @string_types table (type_name sysname primary key);
    insert into @string_types (type_name) values
        (N'char'), (N'varchar'), (N'nchar'), (N'nvarchar'),
        (N'text'), (N'ntext'), (N'xml'), (N'uniqueidentifier'), (N'sql_variant');

    -- Resolve resultTable.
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
        declare @rt_db sysname;

        select
            @rt_object_id = [object_id],
            @rt_db = [db],
            @quoted_result_table = [quoted_table]
        from @result_table_info;

        if @quoted_result_table is null
            throw 50008, 'Invalid resultTable name.', 1;

        if @rt_object_id is null
            throw 50008, 'The resultTable was not found.', 1;

        if @rt_db = N'tempdb'
        begin
            if not exists (select 1 from tempdb.sys.columns where object_id = @rt_object_id and name = N'status')
            or not exists (select 1 from tempdb.sys.columns where object_id = @rt_object_id and name = N'detail')
            or not exists (select 1 from tempdb.sys.columns where object_id = @rt_object_id and name = N'updated_rows')
                throw 50008, 'The resultTable must have columns [status], [detail], [updated_rows].', 1;
        end
        else
        begin
            if not exists (select 1 from sys.columns where object_id = @rt_object_id and name = N'status')
            or not exists (select 1 from sys.columns where object_id = @rt_object_id and name = N'detail')
            or not exists (select 1 from sys.columns where object_id = @rt_object_id and name = N'updated_rows')
                throw 50008, 'The resultTable must have columns [status], [detail], [updated_rows].', 1;
        end;
    end;

    -- Build WHERE clause.
    declare @where_clause nvarchar(max);

    exec $(SchemaName)._build_where_clause
        @json = @predicate,
        @result = @where_clause out;

    if @where_clause is null or len(ltrim(rtrim(@where_clause))) = 0
        throw 50008, 'The predicate produced an empty WHERE clause.', 1;

    -- Build SET clause from the set object.
    declare @set_parts table
    (
        part_id int identity(1, 1) primary key,
        assignment nvarchar(max)
    );

    declare @col_key nvarchar(4000);
    declare @col_value nvarchar(max);
    declare @col_type int;

    -- Loop-scoped scratch variables (declared outside the loop).
    declare @safe_col nvarchar(max);
    declare @val_sql nvarchar(max);
    declare @expr nvarchar(max);
    declare @safe_expr nvarchar(max);
    declare @column_type_name sysname;

    declare set_cursor cursor local fast_forward for
        select [key], [value], [type]
        from openjson(@set_json);

    open set_cursor;
    fetch next from set_cursor into @col_key, @col_value, @col_type;

    while @@fetch_status = 0
    begin
        set @safe_col = null;
        set @val_sql = null;
        set @expr = null;
        set @safe_expr = null;
        set @column_type_name = null;

        -- Validate the column name as an identifier.
        exec $(SchemaName)._validate_where_expression
            @expression = @col_key,
            @result = @safe_col out;

        set @column_type_name =
            (select type_name from @columns where column_name = @col_key);

        if @col_type = 0
            set @val_sql = N'NULL';
        else if @col_type = 2
            set @val_sql = @col_value;
        else if @col_type = 3
            set @val_sql = case @col_value when N'true' then N'1' else N'0' end;
        else if @col_type = 1
        begin
            -- Double-backtick: force string literal.
            if len(@col_value) >= 4 and left(@col_value, 2) = N'``' and right(@col_value, 2) = N'``'
                set @val_sql = N'N''' + replace(substring(@col_value, 3, len(@col_value) - 4), N'''', N'''''') + N'''';
            -- Single-backtick: expression.
            else if len(@col_value) >= 2 and left(@col_value, 1) = N'`' and right(@col_value, 1) = N'`'
            begin
                set @expr = substring(@col_value, 2, len(@col_value) - 2);

                exec $(SchemaName)._parse_sql_expression
                    @expression = @expr,
                    @table = @quoted_table,
                    @result = @safe_expr out;

                set @val_sql = @safe_expr;
            end
            -- Plain string: literal if column is stringish, else expression.
            else if @column_type_name in (select type_name from @string_types)
                set @val_sql = N'N''' + replace(@col_value, N'''', N'''''') + N'''';
            else
            begin
                exec $(SchemaName)._parse_sql_expression
                    @expression = @col_value,
                    @table = @quoted_table,
                    @result = @safe_expr out;

                set @val_sql = @safe_expr;
            end;
        end
        else
            throw 50008, 'Values in the set object must be primitives or null.', 1;

        insert into @set_parts (assignment)
        values (quotename(@col_key) + N' = ' + @val_sql);

        fetch next from set_cursor into @col_key, @col_value, @col_type;
    end;

    close set_cursor;
    deallocate set_cursor;

    if not exists (select 1 from @set_parts)
        throw 50008, 'The set object cannot be empty.', 1;

    declare @set_clause nvarchar(max);

    select @set_clause = string_agg(
        cast(assignment as nvarchar(max)),
        N', '
    ) within group (order by part_id)
    from @set_parts;

    declare @sql nvarchar(max) =
        N'update ' + @quoted_table +
        N' set ' + @set_clause +
        N' where ' + @where_clause + N';';

    -- Dry run.
    if @dry_run = 1
    begin
        if @quoted_result_table is not null
        begin
            declare @stmt_dry nvarchar(max) =
                N'insert into ' + @quoted_result_table +
                N' ([status], [detail], [updated_rows]) values (N''DRY RUN'', @detail, null);';

            exec sp_executesql @stmt_dry, N'@detail nvarchar(max)', @detail = @sql;
        end
        else
            select
                [status] = 'DRY RUN',
                [detail] = @sql,
                [updated_rows] = cast(null as int);

        return;
    end;

    -- Execute.
    declare @updated int = 0;

    begin try
        exec sp_executesql @sql;
        set @updated = @@rowcount;
    end try
    begin catch
        declare @err_detail nvarchar(max) =
            N'error ' + cast(error_number() as nvarchar(20)) +
            N': ' + error_message();

        if @on_error = N'return'
        begin
            if @quoted_result_table is not null
            begin
                declare @stmt_err nvarchar(max) =
                    N'insert into ' + @quoted_result_table +
                    N' ([status], [detail], [updated_rows]) values (N''ERROR'', @detail, null);';

                exec sp_executesql @stmt_err, N'@detail nvarchar(max)', @detail = @err_detail;
            end
            else
                select
                    [status] = 'ERROR',
                    [detail] = @err_detail,
                    [updated_rows] = cast(null as int);

            return;
        end;

        throw 50009, @err_detail, 1;
    end catch;

    declare @ok_detail nvarchar(max) =
        cast(@updated as nvarchar(20)) + N' row(s) updated in ' + @quoted_table;

    if @quoted_result_table is not null
    begin
        declare @stmt_ok nvarchar(max) =
            N'insert into ' + @quoted_result_table +
            N' ([status], [detail], [updated_rows]) values (N''UPDATED'', @detail, @rows);';

        exec sp_executesql @stmt_ok,
            N'@detail nvarchar(max), @rows int',
            @detail = @ok_detail, @rows = @updated;
    end
    else
        select
            [status] = 'UPDATED',
            [detail] = @ok_detail,
            [updated_rows] = @updated;
end;
go