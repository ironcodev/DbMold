-- =============================================
-- $(SchemaName).drop_unique_constraint
-- =============================================
-- Drops a unique constraint from a JSON specification. Idempotent: a missing
-- table, missing constraint (or no match) is a silent no-op.
--
-- Input (@spec nvarchar(max)):
--   {
--     "name":       "UQ_products_code", -- optional (constraint name)
--     "table":      "products",         -- optional (required with "definition")
--     "definition": [ "code",           -- optional (alternative to "name");
--                     { "name": "price", "sort": "desc" } ],  -- exact key columns
--     "dryRun":     false,              -- optional
--     "timeout":    10000               -- optional; accepted for consistency
--                                       -- (no app-lock is taken)
--   }
--
--   "table" accepts 'Table', 'Schema.Table', or 'Db.Schema.Table'.
--   "definition" entries are a plain name (ascending) or an object
--   {"name": ..., "sort": "asc"|"desc"}, and must match in order, including
--   the asc/desc direction.
--
--   Only UNIQUE CONSTRAINTS (sys.key_constraints.type = 'UQ') are candidates.
--   Plain unique indexes are never touched.
--
-- Resolution:
--   - "definition" + "table": drops the single unique constraint on that table
--     whose key columns equal the definition exactly (order + direction).
--   - "name" + "table": drops that unique constraint if it exists; otherwise a
--     silent no-op.
--   - "name" only: searches the whole database for that constraint name.
--     0 matches -> no-op; 1 match -> drop; 2+ matches -> error (specify "table").
--   - "definition" requires "table"; "name" and "definition" are mutually
--     exclusive.
--
-- Result: one row (status, detail).
--   status  'DROPPED' | 'NO CHANGE' | 'DRY RUN'
--   detail  human summary, or the SQL for a dry run.
--
-- Behavior:
--   - A missing table, missing constraint, or no match is a silent no-op.
--   - A "definition" that names a column the table does not have simply matches
--     nothing (silent no-op).
--   - A "definition" matching more than one unique constraint -> error
--     (specify "name").
--   - DDL: alter table <Schema>.<Tbl> drop constraint <Name>;
--     (a unique constraint has no "drop ... if exists" form).
--   - Uses a transaction; no application lock (the drop takes a Sch-M lock).
--   - Temp tables ("table": "#t") are supported: their catalogs are read from
--     tempdb and the DDL targets "tempdb.dbo.[#t]".
--
-- Error states:
--   50000  invalid JSON specification
--   50000  neither "name" nor "definition" given
--   50000  "name" and "definition" are both given
--   50000  "definition" without "table"
--   50000  a definition key column has an invalid sort order
--   50000  "definition" matches more than one unique constraint
--   50000  "name" matches more than one unique constraint
--
-- Examples:
--   exec $(SchemaName).drop_unique_constraint @spec = N'{
--     "name": "UQ_products_code", "table": "products" }';
--
--   exec $(SchemaName).drop_unique_constraint @spec = N'{
--     "table": "products",
--     "definition": [ "code", { "name": "price", "sort": "desc" } ] }';
--
-- Depends on:
--      $(SchemaName).is_empty
--      $(SchemaName).parse_table_name
--      $(SchemaName)._index_column_info
-- =============================================
create or alter procedure $(SchemaName).drop_unique_constraint
    @spec nvarchar(max)
as
begin
    set nocount on;
    set xact_abort off;

    declare
        @name    sysname,
        @table   nvarchar(1000),
        @dry_run bit = 0,
        @timeout int = 10000,
        @vjr     int,
        @_spec   nvarchar(max);

    exec @vjr = $(SchemaName)._validate_json_spec N'drop_unique_constraint', N'object', @spec, @_spec out;

    if @vjr = 0
        return;

    select
        @name    = j.[name],
        @table   = j.[table],
        @dry_run = isnull(TRY_CAST(json_value(@_spec, N'$.dryRun')  as bit), 0),
        @timeout = isnull(TRY_CAST(json_value(@_spec, N'$.timeout') as int), 10000)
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
    declare @has_definition bit =
        case when exists (select 1 from openjson(@_spec, N'$.definition')) then 1 else 0 end;

    if @has_name = 0 and @has_definition = 0
        throw 50000, N'drop_unique_constraint: either "name" or "definition" is required.', 1;

    if @has_name = 1 and @has_definition = 1
        throw 50000, N'drop_unique_constraint: "name" and "definition" are mutually exclusive.', 1;

    if @has_definition = 1 and @has_table = 0
        throw 50000, N'drop_unique_constraint: "definition" requires "table".', 1;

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

        if @schema is null set @schema = N'dbo';
    end;

    declare @matched table
    (
        constraint_schema sysname,
        table_name        sysname,
        constraint_name   sysname
    );

    if @has_definition = 1
    begin
        -- Missing table -> silent no-op.
        if @table_id is null
        begin
            select status = N'NO CHANGE', detail = N'unique constraint does not exist';
            return;
        end;

        -- Validate sort order (the helper cannot raise).
        if exists
        (
            select 1
            from openjson(@_spec, N'$.definition') k
            cross apply $(SchemaName)._index_column_info(k.[value]) ci
            where ci.sort_order_valid = 0
        )
            throw 50000, N'drop_unique_constraint: a key column has an invalid sort order (expected "asc" or "desc").', 1;

        -- Expected key list, built exactly like create_index does.
        declare @expected nvarchar(max) =
        (
            select string_agg(quotename(ci.[name]) + case when ci.sort_order = N'DESC' then N' DESC' else N'' end, N', ')
                   within group (order by cast(k.[key] as int))
            from openjson(@_spec, N'$.definition') k
            cross apply $(SchemaName)._index_column_info(k.[value]) ci
        );

        -- Actual key list of each unique constraint on the table.
        declare @actual table
        (
            constraint_name sysname,
            columns_list    nvarchar(max)
        );

        insert @actual (constraint_name, columns_list)
        select
            kc.name,
            string_agg(quotename(c.name) + case when ic.is_descending_key = 1 then N' DESC' else N'' end, N', ')
                   within group (order by ic.key_ordinal)
        from       sys.key_constraints kc
          inner join sys.tables        t  on  t.object_id  = kc.parent_object_id
          inner join sys.schemas       s  on  s.schema_id  = t.schema_id
          inner join sys.index_columns ic on  ic.object_id = kc.parent_object_id
                                            and ic.index_id  = kc.unique_index_id
          inner join sys.columns       c  on  c.object_id  = ic.object_id
                                            and c.column_id  = ic.column_id
        where kc.type = N'UQ'
          and t.object_id = @table_id
          and ic.key_ordinal > 0
          and ic.is_included_column = 0
        group by kc.name;

        insert @matched (constraint_schema, table_name, constraint_name)
        select @schema, @tbl, a.constraint_name
        from @actual a
        where a.columns_list = @expected;
    end
    else if @has_table = 1
    begin
        if @table_id is null
        begin
            select status = N'NO CHANGE', detail = N'unique constraint does not exist';
            return;
        end;

        insert @matched (constraint_schema, table_name, constraint_name)
        select s.name, t.name, kc.name
        from       sys.key_constraints kc
          inner join sys.tables        t on t.object_id = kc.parent_object_id
          inner join sys.schemas       s on s.schema_id = t.schema_id
        where kc.type = N'UQ'
          and t.object_id = @table_id
          and kc.name = @name;
    end
    else -- name only: search the whole database
    begin
        insert @matched (constraint_schema, table_name, constraint_name)
        select s.name, t.name, kc.name
        from       sys.key_constraints kc
          inner join sys.tables         t on t.object_id = kc.parent_object_id
          inner join sys.schemas        s on s.schema_id = t.schema_id
        where kc.type = N'UQ'
          and kc.name = @name;
    end;

    -- Evaluate matches.
    if not exists (select 1 from @matched)
    begin
        select status = N'NO CHANGE', detail = N'unique constraint does not exist';
        return;
    end;

    if (select count(*) from @matched) > 1
    begin
        if @has_definition = 1
            throw 50000, N'drop_unique_constraint: the definition matches more than one unique constraint; specify "name".', 1;
        else
            throw 50000, N'drop_unique_constraint: the name matches more than one unique constraint; specify "table".', 1;
    end;

    declare
        @target_schema     sysname,
        @target_table      sysname,
        @target_constraint sysname;

    select
        @target_schema     = constraint_schema,
        @target_table      = table_name,
        @target_constraint = constraint_name
    from @matched;

    -- A temp table's constraint lives in tempdb, where a bare two-part name
    -- does not resolve; target it with a tempdb-qualified name so collation
    -- and server defaults (delimiter, quoted identifier) do not change the
    -- meaning of the DDL.
    declare @target_full nvarchar(1000) =
        case
            when left(@target_table, 1) = N'#'
                then N'tempdb.' + quotename(@target_schema) + N'.' + quotename(@target_table)
            else quotename(@target_schema) + N'.' + quotename(@target_table)
        end;

    declare @ddl nvarchar(max) =
        N'alter table ' + @target_full
        + N' drop constraint ' + quotename(@target_constraint) + N';';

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

        select status = N'DROPPED', detail = N'unique constraint dropped';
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

create or alter procedure $(SchemaName).drop_uc
    @spec nvarchar(max)
as
begin
    set nocount on;

    exec $(SchemaName).drop_unique_constraint @spec;
end
go