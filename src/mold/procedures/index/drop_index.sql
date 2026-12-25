-- =============================================
-- $(SchemaName).drop_index
-- =============================================
-- Drops a b-tree index from a JSON specification. Idempotent: a missing
-- index (or no match) is a silent no-op.
--
-- Input (@spec nvarchar(max)):
/*
   {
     "name":      "IX_products_code", -- optional (index name)
     "table":     "products",         -- optional (required with "columns")
     "columns":   [ "code" ],         -- optional (alternative to "name")
     "forceDrop": false,              -- optional; allow dropping a PK/unique constraint
     "dryRun":    false,              -- optional
     "timeout": 10000                 -- optional; accepted for consistency
                                      -- (no app-lock is taken)
   }
*/
--
--   "table" accepts 'Table', 'Schema.Table', or 'Db.Schema.Table'.
--   "columns" entries are a plain name (ascending) or an object
--   {"name": ..., "sort": "asc"|"desc"}, and must match in order.
--
-- Resolution:
--   - "columns" (requires "table"): drops the single index on that table whose
--     key columns match.
--   - "name" + "table": drops that index if it exists; otherwise a silent
--     no-op.
--   - "name" only: searches the whole database for that name. 0 matches ->
--     no-op; 1 match -> drop; 2+ matches -> error (specify "table").
--   - "name" and "columns" are mutually exclusive.
--
-- Result: one row (status, detail).
--   status  'DROPPED' | 'NO CHANGE' | 'DRY RUN'
--   detail  human summary, or the SQL for a dry run.
--
-- Behavior:
--   - A missing table, missing index, or no match is a silent no-op.
--   - A primary-key or unique-constraint backing index is refused by default.
--     With "forceDrop": true it is dropped via alter table ... drop constraint.
--   - Uses a transaction; no application lock (drop index takes a Sch-M lock).
--
-- Raises:
--   50000  invalid @spec (neither name nor columns supplied, name and columns
--          mutually exclusive, columns without table, invalid sort order,
--          columns/name match more than one index, or PK/unique constraint
--          without forceDrop)
--
-- Examples:
/*
   exec $(SchemaName).drop_index @spec = N'{
     "name": "IX_Products_Code",
     "table": "sales.Products"
   }';

   exec $(SchemaName).drop_index @spec = N'{
     "table": "sales.Products",
     "columns": [ "Code" ]
   }';
*/
--
-- Depends on:
--      $(SchemaName)._validate_json_spec
--      $(SchemaName).is_empty
--      $(SchemaName).parse_table_name
--      $(SchemaName)._index_column_info
--      $(SchemaName).index_info
-- =============================================
create or alter procedure $(SchemaName).drop_index
    @spec nvarchar(max)
as
begin
    set nocount on;
    set xact_abort off;

    declare
        @name       sysname,
        @table      nvarchar(1000),
        @force_drop bit = 0,
        @dry_run    bit = 0,
        @timeout    int = 10000,
        @vjr        int,
        @_spec      nvarchar(max);

    exec @vjr = $(SchemaName)._validate_json_spec N'drop_index', N'object', @spec, @_spec out;

    if @vjr = 0
        return;

    select
        @name       = j.[name],
        @table      = j.[table],
        @force_drop = isnull(try_cast(json_value(@_spec, N'$.forceDrop') as bit), 0),
        @dry_run    = isnull(try_cast(json_value(@_spec, N'$.dryRun')  as bit), 0),
        @timeout    = isnull(try_cast(json_value(@_spec, N'$.timeout') as int), 10000)
    from openjson(@_spec)
    with
    (
        [name]  sysname        N'$.name',
        [table] nvarchar(1000) N'$.table'
    ) j;

    declare @has_name bit =
        case when $(SchemaName).is_empty(@name) = 1 then 0 else 1 end;
    declare @has_table bit =
        case when $(SchemaName).is_empty(@table) = 1 then 0 else 1 end;
    declare @has_columns bit =
        case when exists (select 1 from openjson(@_spec, N'$.columns')) then 1 else 0 end;

    if @has_name = 0 and @has_columns = 0
        throw 50000, N'drop_index: either "name" or "columns" is required.', 1;

    if @has_name = 1 and @has_columns = 1
        throw 50000, N'drop_index: "name" and "columns" are mutually exclusive.', 1;

    if @has_columns = 1 and @has_table = 0
        throw 50000, N'drop_index: "columns" requires "table".', 1;

    -- Resolve the table once when provided.
    declare @table_id int, @db sysname, @schema sysname, @tbl sysname;

    if @has_table = 1
    begin
        select
            @table_id = p.[object_id],
            @db       = p.[db],
            @schema   = p.[schema],
            @tbl      = p.[table]
        from $(SchemaName).parse_table_name(@table) p;

        if @db is null set @db = db_name();
        if @schema is null set @schema = N'dbo';
    end;

    declare @matched table
    (
        schema_name          sysname,
        table_name           sysname,
        index_name           sysname,
        is_primary_key       bit,
        is_unique_constraint bit
    );

    if @has_columns = 1
    begin
        -- Missing table -> silent no-op.
        if @table_id is null
        begin
            select status = N'NO CHANGE', detail = N'table does not exist';
            return;
        end;

        -- Validate sort order (the helper cannot raise).
        if exists
        (
            select 1
            from openjson(@_spec, N'$.columns') k
            cross apply $(SchemaName)._index_column_info(k.[value]) ci
            where ci.sort_order_valid = 0
        )
            throw 50000, N'drop_index: a key column has an invalid sort order (expected "asc" or "desc").', 1;

        -- Delegate key-column matching to index_info.
        insert @matched (schema_name, table_name, index_name, is_primary_key, is_unique_constraint)
        select schema_name, table_name, index_name, is_primary_key, is_unique_constraint
        from $(SchemaName).index_info(@table + N'(' + (
                select string_agg(
                    case
                        when ci.sort_order = N'DESC' then ci.[name] + N' DESC'
                        else ci.[name]
                    end,
                    N', ') within group (order by convert(int, k.[key]))
                from openjson(@_spec, N'$.columns') k
                cross apply $(SchemaName)._index_column_info(k.[value]) ci
            ) + N')', null)
        where [type] in (1, 2);
    end
    else if @has_name = 1 and @has_table = 1
    begin
        if @table_id is null
        begin
            select status = N'NO CHANGE', detail = N'index does not exist on given table';
            return;
        end;

        insert @matched (schema_name, table_name, index_name, is_primary_key, is_unique_constraint)
        select schema_name, table_name, index_name, is_primary_key, is_unique_constraint
        from $(SchemaName).index_info(@table, @name)
        where [table_name] = @tbl;
    end
    else -- name only: search the whole database
    begin
        insert @matched (schema_name, table_name, index_name, is_primary_key, is_unique_constraint)
        select s.name, o.name, i.name, i.is_primary_key, i.is_unique_constraint
        from sys.indexes i
        inner join sys.objects o on o.object_id = i.object_id and o.type = N'U'
        inner join sys.schemas s on s.schema_id = o.schema_id
        where i.name = @name
          and i.index_id > 0
          and i.is_hypothetical = 0;
    end;

    -- Evaluate matches.
    if not exists (select 1 from @matched)
    begin
        select status = N'NO CHANGE', detail = N'index does not exist';
        return;
    end;

    if (select count(*) from @matched) > 1
    begin
        if @has_columns = 1
            throw 50000, N'drop_index: the columns match more than one index; specify "name".', 1;
        else
            throw 50000, N'drop_index: the name matches more than one index; specify "table".', 1;
    end;

    declare
        @target_schema sysname,
        @target_table  sysname,
        @target_index  sysname,
        @target_is_pk  bit,
        @target_is_uq  bit;

    select
        @target_schema = schema_name,
        @target_table  = table_name,
        @target_index  = index_name,
        @target_is_pk  = is_primary_key,
        @target_is_uq  = is_unique_constraint
    from @matched;

    declare @ddl nvarchar(max);

    if @target_is_pk = 1 or @target_is_uq = 1
    begin
        if @force_drop = 0
            throw 50000, N'drop_index: the index backs a primary key or unique constraint; set "forceDrop": true to drop it via alter table ... drop constraint.', 1;

        set @ddl = N'alter table ' + quotename(@target_schema) + N'.' + quotename(@target_table)
                 + N' drop constraint ' + quotename(@target_index) + N';';
    end
    else
    begin
        set @ddl = N'drop index if exists ' + quotename(@target_index)
                 + N' on ' + quotename(@target_schema) + N'.' + quotename(@target_table) + N';';
    end;

    if @dry_run = 1
    begin
        select status = N'DRY RUN', detail = @ddl;
        return;
    end;

    declare @started_transaction bit = 0;

    begin try
        if @@trancount = 0
        begin
            begin transaction;
            set @started_transaction = 1;
        end;

        exec sp_executesql @ddl;

        if @started_transaction = 1
            commit transaction;

        select status = N'DROPPED', detail = N'index dropped';
    end try
    begin catch
        if @started_transaction = 1
        begin
            if xact_state() <> 0
                rollback transaction;
        end;

        throw;
    end catch;
end;
go

/* =============================================
   $(SchemaName).drop_ix
   =============================================
   Thin wrapper; all behavior and errors are those of $(SchemaName).drop_index.

   Example:
     exec $(SchemaName).drop_ix @spec = N'{
       "name": "IX_Products_Code",
       "table": "sales.Products"
     }';
   ============================================= */
create or alter procedure $(SchemaName).drop_ix
    @spec nvarchar(max)
as
begin
    set nocount on;

    exec $(SchemaName).drop_index @spec
end
go