-- =============================================
-- $(SchemaName).drop_check_constraint
-- =============================================
-- Drops a check constraint from a JSON specification. Idempotent: a missing
-- table, missing constraint (or no match) is a silent no-op.
--
-- Input (@spec nvarchar(max)):
--   {
--     "name":       "CK_products_price", -- optional (constraint name)
--     "table":      "products",          -- optional; required with "definition"
--     "definition": "[price] > 0",       -- optional alternative to "name";
--                                        -- raw check expression
--     "dryRun":     false,               -- optional
--     "timeout":    10000                -- optional; accepted for consistency
--                                        -- (no app-lock is taken)
--   }
--
--   "table" accepts 'Table', 'Schema.Table', or 'Db.Schema.Table'.
--   "definition" is the raw check expression (the text after CHECK); it is
--   compared after $(SchemaName)._normalize_check_constraint, i.e. ignoring
--   letter case, whitespace, identifier quoting and parentheses.
--   An empty "definition" is treated as absent; a non-string "definition"
--   (array / object) yields null and is treated as absent as well.
--
--   Only CHECK CONSTRAINTS (sys.check_constraints) are candidates. Defaults,
--   foreign keys and indexes are never touched.
--
-- Resolution:
--   - "definition" + "table": drops the single check constraint on that table
--     whose normalized definition equals the normalized "definition".
--     0 matches -> silent no-op; 2+ matches -> error (specify "name").
--   - "name" + "table": drops that check constraint if it exists; otherwise a
--     silent no-op.
--   - "name" only: searches the whole database for that constraint name.
--     0 matches -> no-op; 1 match -> drop; 2+ matches -> error (specify "table").
--   - "definition" requires "table"; "name" and "definition" are mutually
--     exclusive; neither -> error.
--
-- Result: one row (status, detail).
--   status  'DROPPED' | 'NO CHANGE' | 'DRY RUN'
--   detail  human summary, or the SQL for a dry run.
--
-- Behavior:
--   - A missing table, missing constraint, or no match is a silent no-op.
--     A "definition" for a missing table is a no-op too ("check constraint
--     does not exist").
--   - DDL: alter table <Schema>.<Tbl> drop constraint <Name>;
--     (a check constraint has no "drop ... if exists" form).
--   - Uses a transaction; no application lock (the drop takes a Sch-M lock).
--   - Temp tables ("table": "#t") are supported: their catalogs are read from
--     tempdb and the DDL targets "tempdb.<schema>.<#t>". A temp table must be
--     named with "table"; a "name"-only search covers the current database.
--
-- Error states:
--   50000  invalid JSON specification
--   50000  neither "name" nor "definition" given
--   50000  "name" and "definition" are both given
--   50000  "definition" without "table"
--   50000  "definition" matches more than one check constraint
--   50000  "name" matches more than one check constraint
--
-- Examples:
--   exec $(SchemaName).drop_check_constraint @spec = N'{
--     "name": "CK_products_price", "table": "products" }';
--
--   exec $(SchemaName).drop_check_constraint @spec = N'{
--     "table": "products", "definition": "[price] > 0" }';
--
-- Depends on:
--      $(SchemaName).is_empty
--      $(SchemaName).parse_table_name
--      $(SchemaName).check_constraint_equals
-- =============================================
create or alter procedure $(SchemaName).drop_check_constraint
    @spec nvarchar(max)
as
begin
    set nocount on;
    set xact_abort off;

    declare
        @vjr     int,
        @_spec   nvarchar(max);

    exec @vjr = $(SchemaName)._validate_json_spec N'drop_check_constraint', N'object', @spec, @_spec out;

    if @vjr = 0
        return;

    declare
        @name       sysname        = json_value(@_spec, N'$.name'),
        @table      nvarchar(1000) = json_value(@_spec, N'$.table'),
        @definition nvarchar(max)  = json_value(@_spec, N'$.definition'),
        @dry_run    bit            = isnull(try_cast(json_value(@_spec, N'$.dryRun')  as bit), 0),
        @timeout    int            = isnull(try_cast(json_value(@_spec, N'$.timeout') as int), 10000);

    declare @has_name bit =
        case when $(SchemaName).is_empty(@name) = 1 then 0 else 1 end;
    declare @has_table bit =
        case when $(SchemaName).is_empty(@table) = 1 then 0 else 1 end;
    declare @has_definition bit =
        case when $(SchemaName).is_empty(@definition) = 1 then 0 else 1 end;

    if @has_name = 0 and @has_definition = 0
        throw 50000, N'drop_check_constraint: either "name" or "definition" is required.', 1;

    if @has_name = 1 and @has_definition = 1
        throw 50000, N'drop_check_constraint: "name" and "definition" are mutually exclusive.', 1;

    if @has_definition = 1 and @has_table = 0
        throw 50000, N'drop_check_constraint: "definition" requires "table".', 1;

    -- Resolve the table once when provided.
    declare
        @table_id int,
        @db       sysname,
        @schema   sysname,
        @tbl      sysname,
        @is_temp  bit = 0;

    if @has_table = 1
    begin
        select
            @table_id = p.[object_id],
            @db       = p.[db],
            @schema   = p.[schema],
            @tbl      = p.[table]
        from $(SchemaName).parse_table_name(@table) p;

        if @schema is null set @schema = N'dbo';
        if left(@tbl, 1) = N'#' set @is_temp = 1;
    end;

    -- Candidate check constraints: on the target table, or (for a "name"-only
    -- search) anywhere in the current database. A temp table's catalog lives
    -- in tempdb, so it is read from tempdb.sys.
    declare @cand table
    (
        constraint_schema sysname,
        table_name        sysname,
        constraint_name   sysname,
        expression        nvarchar(max)
    );

    -- A missing table is a silent no-op (both "name" and "definition" forms).
    if @has_table = 1 and @table_id is null
    begin
        select status = N'NO CHANGE', detail = N'check constraint does not exist';
        return;
    end;

    if @has_table = 1 and @is_temp = 0
    begin
        insert @cand (constraint_schema, table_name, constraint_name, expression)
        select s.name, t.name, cc.name, cc.definition
        from       sys.check_constraints cc
          inner join sys.tables            t on t.object_id = cc.parent_object_id
          inner join sys.schemas           s on s.schema_id = t.schema_id
        where t.object_id = @table_id;
    end
    else if @has_table = 1
    begin
        insert @cand (constraint_schema, table_name, constraint_name, expression)
        select s.name, t.name, cc.name, cc.definition
        from       tempdb.sys.check_constraints cc
          inner join tempdb.sys.tables            t on t.object_id = cc.parent_object_id
          inner join tempdb.sys.schemas           s on s.schema_id = t.schema_id
        where t.object_id = @table_id;
    end
    else -- name only: search the whole database
    begin
        insert @cand (constraint_schema, table_name, constraint_name, expression)
        select s.name, t.name, cc.name, cc.definition
        from       sys.check_constraints cc
          inner join sys.tables            t on t.object_id = cc.parent_object_id
          inner join sys.schemas           s on s.schema_id = t.schema_id
        where cc.name = @name;
    end;

    declare @matched table
    (
        constraint_schema sysname,
        table_name        sysname,
        constraint_name   sysname
    );

    if @has_definition = 1
    begin
        -- Compare structural normalized forms (case, quoting, parentheses and
        -- whitespace are irrelevant).
        insert @matched (constraint_schema, table_name, constraint_name)
        select c.constraint_schema, c.table_name, c.constraint_name
        from @cand c
        where $(SchemaName).check_constraint_equals(c.expression, @definition) = 1;
    end
    else
    begin
        insert @matched (constraint_schema, table_name, constraint_name)
        select c.constraint_schema, c.table_name, c.constraint_name
        from @cand c
        where c.constraint_name = @name;
    end;

    -- Evaluate matches.
    if not exists (select 1 from @matched)
    begin
        select status = N'NO CHANGE', detail = N'check constraint does not exist';
        return;
    end;

    if (select count(*) from @matched) > 1
    begin
        if @has_definition = 1
            throw 50000, N'drop_check_constraint: the definition matches more than one check constraint; specify "name".', 1;
        else
            throw 50000, N'drop_check_constraint: the name matches more than one check constraint; specify "table".', 1;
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
    -- does not resolve; target it with a tempdb-qualified name.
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

        select status = N'DROPPED', detail = N'check constraint dropped';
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

-- =============================================
-- $(SchemaName).drop_cc
-- =============================================
-- Thin wrapper; all behavior and errors are those of
-- $(SchemaName).drop_check_constraint.
--
/* Example:
   exec $(SchemaName).drop_cc @spec = N'{
      "name": "CK_products_price", "table": "products"
    }';
*/
-- =============================================
create or alter procedure $(SchemaName).drop_cc
    @spec nvarchar(max)
as
begin
    set nocount on;

    exec $(SchemaName).drop_check_constraint @spec
end
go