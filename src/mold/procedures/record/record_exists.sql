/*=============================================
  $(SchemaName).record_exists
  =============================================

  Checks whether at least one row in the given table satisfies the
  given WHERE condition. The condition is expressed as JSON and is
  compiled by $(SchemaName)._build_where_clause; only the existence
  predicate is evaluated (no rows are returned).

  Input (@spec nvarchar(max)):
    {
      "table":     "dbo.Products",      -- table name; supports schema-, db- and temp-qualified forms
      "predicate": { "price": { ">": 100 } }, -- JSON object or array; see _build_where_node
      "dryRun":    false                -- optional; if true, emit the generated SQL instead of executing it
    }

  Result: @result bit out = 1 if a matching row exists, else 0.
  On dryRun = true the generated SQL is returned as a single-column
  result set and @result remains 0.

  Notes:
    - @spec is validated with $(SchemaName)._validate_json_spec (@type = 'object'),
      so null/empty/whitespace specs and non-object roots are rejected.
    - Unknown properties are rejected; only "table", "predicate" and "dryRun"
      are accepted.
    - "table" is resolved with $(SchemaName).parse_table_name, which handles
      'Table', 'Schema.Table', 'Db.Schema.Table', bracketed names and
      temp tables (#x / ##x). An unresolvable name is rejected; a missing
      table raises "Table not found.".
    - "predicate" is compiled via $(SchemaName)._build_where_clause, which
      rejects empty conditions, dangling/leading logical connectors and
      nesting deeper than 32 levels.
    - The existence check is emitted as
        select @exists_out = case when exists (select 1 from <table> where <clause>) then 1 else 0 end;
      and executed via sp_executesql, so no row data is materialized.
    - NULL semantics follow normal SQL three-valued logic: a row whose
      compared column is NULL does not satisfy a `>`, `<`, `=` etc.
      predicate, so it will not be reported as existing.

  Raises:
    50000  spec failed JSON/object validation (_validate_json_spec)
    50001  a predicate expression failed validation (_validate_where_expression)
    50002  predicate could not be compiled (_build_where_node)
    50004  record_exists-specific validation failure:
             - required property missing ("table" or "predicate")
             - unknown property present
             - "table" not a non-empty string
             - "predicate" not a JSON object or array
             - "dryRun" not a boolean
             - table name could not be resolved / table does not exist
             - generated WHERE clause was empty

Examples:
    declare @exists bit;

    exec $(SchemaName).record_exists @spec = N'{
      "table": "Products",
      "predicate": { "price": { ">": 100 } }
    }', @result = @exists out;

    if @exists = 1
        print 'at least one product above 100 exists';

    exec $(SchemaName).record_exists @spec = N'{
      "table": "dbo.Products",
      "predicate": [
        { "price": { "between": [100, 200] } },
        "or",
        { "category": { "in": ["books", "music"] } }
      ]
    }', @result = @exists out;

    -- inspect the SQL that would be executed without running it:
    exec $(SchemaName).record_exists @spec = N'{
      "table": "Products",
      "predicate": { "sku": "ABC-123" },
      "dryRun": true
    }', @result = @exists out;

Depends on:
    $(SchemaName)._validate_json_spec
    $(SchemaName).parse_table_name
    $(SchemaName)._build_where_clause
    $(SchemaName)._build_where_node
    $(SchemaName)._validate_where_expression
============================================= */
create or alter proc $(SchemaName).record_exists
    @spec nvarchar(max),
    @result bit out
as
begin
    set nocount on;

    set @result = 0;

    declare @validated_spec nvarchar(max);

    -- Validates JSON and object shape; returns 0 for null/empty/whitespace spec.
    declare @validated int;

    exec @validated = $(SchemaName)._validate_json_spec
        @owner = N'record_exists',
        @type = 'object',
        @spec = @spec,
        @validated_spec = @validated_spec out;

    if @validated = 0
        throw 50004, 'A record_exists specification is required.', 1;

    declare @table nvarchar(max);
    declare @predicate nvarchar(max);
    declare @table_type int;
    declare @condition_type int;

    declare @properties table
    (
        property_name nvarchar(4000),
        property_value nvarchar(max),
        property_type int
    );

    insert into @properties (property_name, property_value, property_type)
    select [key], [value], [type]
    from openjson(@validated_spec);

    -- Only the supported properties are allowed.
    if exists
    (
        select 1
        from @properties
        where lower(property_name) not in (N'table', N'predicate', N'dryrun')
    )
        throw 50004, 'Unsupported property in record_exists specification.', 1;

    -- Table is required and must be a non-empty string.
    if (select count(*) from @properties where lower(property_name) = N'table') <> 1
        throw 50004, 'The record_exists specification must contain exactly one table property.', 1;

    select
        @table = property_value,
        @table_type = property_type
    from @properties
    where lower(property_name) = N'table';

    if @table_type <> 1 or len(ltrim(rtrim(@table))) = 0
        throw 50004, 'The table property must be a non-empty string.', 1;

    -- predicate is required and must be a JSON object or array.
    if (select count(*) from @properties where lower(property_name) = N'predicate') <> 1
        throw 50004, 'The record_exists specification must contain exactly one predicate property.', 1;

    select
        @predicate = property_value,
        @condition_type = property_type
    from @properties
    where lower(property_name) = N'predicate';

    if @condition_type not in (4, 5)
        throw 50004, 'The predicate property must be a JSON object or array.', 1;

    -- Optional dryRun flag.
    declare @dry_run bit = 0;

    select
        @dry_run = case property_type
            when 3 then case property_value when N'true' then 1 else 0 end
            else null
        end
    from @properties
    where lower(property_name) = N'dryrun';

    if exists
    (
        select 1
        from @properties
        where lower(property_name) = N'dryrun'
          and (property_type <> 3)
    )
        throw 50004, 'The dryRun property must be a boolean.', 1;

    -- Resolve and validate the table name.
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
    declare @real_table sysname;

    select
        @object_id = [object_id],
        @quoted_table = [quoted_table],
        @real_table = [real_table]
    from @table_info;

    if @quoted_table is null
        throw 50004, 'Invalid table name.', 1;

    if @object_id is null
        throw 50004, 'Table not found.', 1;

    -- Build the WHERE clause from the predicate.
    declare @where_clause nvarchar(max);

    exec $(SchemaName)._build_where_clause
        @json = @predicate,
        @result = @where_clause out;

    if @where_clause is null or len(ltrim(rtrim(@where_clause))) = 0
        throw 50004, 'The predicate produced an empty WHERE clause.', 1;

    declare @sql nvarchar(max) =
        N'select @exists_out = case when exists (select 1 from ' +
        @quoted_table +
        N' where ' + @where_clause + N') then 1 else 0 end;';

    if @dry_run = 1
    begin
        select @sql;
        return;
    end;

    declare @exists bit = 0;

    exec sp_executesql
        @sql,
        N'@exists_out bit out',
        @exists_out = @exists out;

    set @result = @exists;
end;
go