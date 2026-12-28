/*=============================================
  $(SchemaName).record_delete
  =============================================

  Deletes rows from a table that satisfy a JSON WHERE predicate.
  The predicate is compiled by $(SchemaName)._build_where_clause and
  executed as a single DELETE statement; the number of affected rows is
  reported in the result row.

  Input (@spec nvarchar(max)):
    {
      "table":      "dbo.Products",         -- target table; schema-, db- and temp-qualified forms supported
      "predicate":  { "price": [{ "between": [1000,1500] }, { "is_available": false }] },
                                           -- JSON object or array; see _build_where_node
      "dryRun":     false,                  -- optional; if true, emit the generated DELETE instead of executing it
      "onError":    "throw",                -- optional; "throw" (default) or "return"
      "resultTable": "#tmp_results"         -- optional; write the result row into this table instead of returning it
    }

  Result: one row (status, detail, deleted_rows).
    status        'DELETED' | 'DRY RUN' | 'ERROR'
    detail        human summary, the generated SQL for a dry run, or
                  "error <number>: <message>" when onError = "return"
    deleted_rows  number of rows deleted (NULL on dry run and on error)

  Notes:
    - @spec is validated with $(SchemaName)._validate_json_spec (@type = 'object'),
      so null/empty/whitespace specs and non-object roots are rejected.
    - Unknown properties are rejected; only "table", "predicate", "dryRun",
      "onError" and "resultTable" are accepted.
    - "table" is resolved with $(SchemaName).parse_table_name, which handles
      'Table', 'Schema.Table', 'Db.Schema.Table', bracketed names and
      temp tables (#x / ##x). An unresolvable name is rejected; a missing
      table raises "Table not found.".
    - "predicate" is compiled via $(SchemaName)._build_where_clause, which
      rejects empty conditions, dangling/leading logical connectors and
      nesting deeper than 32 levels. Column identifiers inside the
      predicate are validated by $(SchemaName)._validate_where_expression.
    - The DELETE is executed via sp_executesql; @@rowcount is captured
      immediately afterwards and reported as deleted_rows.
    - NULL semantics follow normal SQL three-valued logic: a row whose
      compared column is NULL does not satisfy a `>`, `<`, `=` etc.
      predicate, so it will not be deleted.
    - "resultTable" is an optional string naming a table that must have
      columns [status], [detail], [deleted_rows]. When supplied, the
      result row is inserted into that table and no result set is returned
      via select.
    - "onError": when "throw" (default), SQL execution failures are
      re-raised as 50008. When "return", the failure is reported as an
      'ERROR' row instead (and 50008 is not raised). Validation failures
      (spec, table, predicate) always throw regardless of onError.
    - "dryRun": the generated DELETE statement is returned in "detail"
      with status 'DRY RUN'; no rows are deleted.

  Raises:
    50000  spec failed JSON/object validation (_validate_json_spec)
    50001  a predicate expression failed validation (_validate_where_expression)
    50002  predicate could not be compiled (_build_where_node)
    50003  predicate could not be built into a WHERE clause (_build_where_clause)
    50008  record_delete-specific validation failure:
             - required property missing ("table" or "predicate")
             - unknown property present
             - "table" not a non-empty string
             - "predicate" not a JSON object or array
             - "dryRun" not a boolean
             - "onError" not "throw" or "return"
             - "resultTable" not a string
             - table name could not be resolved / table does not exist
             - resultTable not found or missing required columns
    50009  DELETE execution failed when onError = "throw" (constraint
           violation, permission error, etc.)

Examples:
    exec $(SchemaName).record_delete @spec = N'{
      "table": "dbo.Products",
      "predicate": { "price": [{ "between": [1000,1500] }, { "is_available": false }] }
    }';

    declare @result table (
      [status] varchar(20),
      [detail] nvarchar(max),
      [deleted_rows] int
    );

    insert into @result
    exec $(SchemaName).record_delete @spec = N'{
      "table": "dbo.Products",
      "predicate": { "discontinued": true },
      "onError": "return"
    }';

    select * from @result;

Depends on:
    $(SchemaName)._validate_json_spec
    $(SchemaName).parse_table_name
    $(SchemaName)._build_where_clause
    $(SchemaName)._validate_where_expression
    $(SchemaName).quote_name
============================================= */
create or alter proc $(SchemaName).record_delete
    @spec nvarchar(max)
as
begin
    set nocount on;

    declare @validated_spec nvarchar(max);
    declare @validated int;

    exec @validated = $(SchemaName)._validate_json_spec
        @owner = N'record_delete',
        @type = 'object',
        @spec = @spec,
        @validated_spec = @validated_spec out;

    if @validated = 0
        throw 50008, 'A record_delete specification is required.', 1;

    declare @table nvarchar(max);
    declare @predicate nvarchar(max);
    declare @dry_run bit = 0;
    declare @on_error nvarchar(20) = N'throw';
    declare @result_table nvarchar(max);

    declare @table_type int;
    declare @predicate_type int;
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
            (N'table', N'predicate', N'dryrun', N'onerror', N'resulttable')
    )
        throw 50008, 'Unsupported property in record_delete specification.', 1;

    -- table (required, non-empty string)
    if (select count(*) from @properties where lower(property_name) = N'table') <> 1
        throw 50008, 'The record_delete specification must contain exactly one table property.', 1;

    select @table = property_value, @table_type = property_type
    from @properties where lower(property_name) = N'table';

    if @table_type <> 1 or len(ltrim(rtrim(@table))) = 0
        throw 50008, 'The table property must be a non-empty string.', 1;

    -- predicate (required, object or array)
    if (select count(*) from @properties where lower(property_name) = N'predicate') <> 1
        throw 50008, 'The record_delete specification must contain exactly one predicate property.', 1;

    select @predicate = property_value, @predicate_type = property_type
    from @properties where lower(property_name) = N'predicate';

    if @predicate_type not in (4, 5)
        throw 50008, 'The predicate property must be a JSON object or array.', 1;

    -- dryRun (optional, boolean)
    select @dry_run_type = property_type
    from @properties where lower(property_name) = N'dryrun';

    if @dry_run_type is not null and @dry_run_type <> 3
        throw 50008, 'The dryRun property must be a boolean.', 1;

    select @dry_run = case when property_type = 3 and property_value = N'true' then 1 else 0 end
    from @properties where lower(property_name) = N'dryrun';

    -- onError (optional, 'throw' | 'return')
    select @on_error_type = property_type, @on_error = lower(property_value)
    from @properties where lower(property_name) = N'onerror';

    if @on_error_type is not null
       and (@on_error_type <> 1 or @on_error not in (N'throw', N'return'))
        throw 50008, 'The onError property must be ''throw'' or ''return''.', 1;

    -- resultTable (optional, string)
    select @result_table = property_value, @result_table_type = property_type
    from @properties where lower(property_name) = N'resulttable';

    if @result_table_type is not null and @result_table_type <> 1
        throw 50008, 'The resultTable property must be a string.', 1;

    if @result_table_type = 1 and len(ltrim(rtrim(@result_table))) = 0
        throw 50008, 'The resultTable property cannot be empty.', 1;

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

    select @object_id = [object_id], @quoted_table = [quoted_table]
    from @table_info;

    if @quoted_table is null
        throw 50008, 'Invalid table name.', 1;

    if @object_id is null
        throw 50008, 'Table not found.', 1;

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
            or not exists (select 1 from tempdb.sys.columns where object_id = @rt_object_id and name = N'deleted_rows')
                throw 50008, 'The resultTable must have columns [status], [detail], [deleted_rows].', 1;
        end
        else
        begin
            if not exists (select 1 from sys.columns where object_id = @rt_object_id and name = N'status')
            or not exists (select 1 from sys.columns where object_id = @rt_object_id and name = N'detail')
            or not exists (select 1 from sys.columns where object_id = @rt_object_id and name = N'deleted_rows')
                throw 50008, 'The resultTable must have columns [status], [detail], [deleted_rows].', 1;
        end;
    end;

    -- Build the WHERE clause from the predicate.
    declare @where_clause nvarchar(max);

    exec $(SchemaName)._build_where_clause
        @json = @predicate,
        @result = @where_clause out;

    if @where_clause is null or len(ltrim(rtrim(@where_clause))) = 0
        throw 50008, 'The predicate produced an empty WHERE clause.', 1;

    declare @stmt nvarchar(max);
    declare @sql nvarchar(max) =
        N'delete from ' + @quoted_table + N' where ' + @where_clause + N';';

    -- Dry run: emit SQL without executing.
    if @dry_run = 1
    begin
        if @quoted_result_table is not null
        begin
            set @stmt =
                N'insert into ' + @quoted_result_table +
                N' ([status], [detail], [deleted_rows]) values (N''DRY RUN'', @detail, null);';

            exec sp_executesql @stmt, N'@detail nvarchar(max)', @detail = @sql;
        end
        else
            select
                [status] = 'DRY RUN',
                [detail] = @sql,
                [deleted_rows] = cast(null as int);

        return;
    end;

    -- Execute.
    declare @deleted int = 0;

    begin try
        exec sp_executesql @sql;
        set @deleted = @@rowcount;
    end try
    begin catch
        declare @err_detail nvarchar(max) =
            N'error ' + cast(error_number() as nvarchar(20)) +
            N': ' + error_message();

        if @on_error = N'return'
        begin
            if @quoted_result_table is not null
            begin
                set @stmt =
                    N'insert into ' + @quoted_result_table +
                    N' ([status], [detail], [deleted_rows]) values (N''ERROR'', @detail, null);';

                exec sp_executesql @stmt, N'@detail nvarchar(max)', @detail = @err_detail;
            end
            else
                select
                    [status] = 'ERROR',
                    [detail] = @err_detail,
                    [deleted_rows] = cast(null as int);

            return;
        end;

        throw 50009, @err_detail, 1;
    end catch;

    -- Success.
    declare @ok_detail nvarchar(max) =
        cast(@deleted as nvarchar(20)) + N' row(s) deleted from ' + @quoted_table;

    if @quoted_result_table is not null
    begin
        set @stmt =
            N'insert into ' + @quoted_result_table +
            N' ([status], [detail], [deleted_rows]) values (N''DELETED'', @detail, @rows);';

        exec sp_executesql @stmt,
            N'@detail nvarchar(max), @rows int',
            @detail = @ok_detail, @rows = @deleted;
    end
    else
        select
            [status] = 'DELETED',
            [detail] = @ok_detail,
            [deleted_rows] = @deleted;
end;
go