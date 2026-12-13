-- =============================================
-- $(SchemaName).check_constraint_exists
-- =============================================
-- Returns 1 if the table has a CHECK CONSTRAINT matching the given filters,
-- 0 otherwise.
--
-- Signature:
--   create or alter function $(SchemaName).check_constraint_exists
--   (
--       @table      $(SchemaName).object_name,
--       @definition nvarchar(max) = null,
--       @name       sysname = null
--   )
--   returns bit
--
-- @table accepts the same forms as index_info/table_exists:
--   'Table', 'Schema.Table', 'Db.Schema.Table', '[sales].[My.Table]'.
--
-- @definition (optional) is a raw CHECK expression string (not JSON), e.g.
--   N'Age >= 0' or N'StartDate <= EndDate'. It is compared with
--   check_constraint_equals(cc.definition, @definition). A @definition that normalizes
--   to the empty string (blank / whitespace only) is treated as
--   "no definition filter".
-- @name (optional) is a check-constraint name.
--
-- Filters:
--   @definition only  -> 1 if any check constraint on the table has an equal
--                        normalized definition.
--   @name only        -> 1 if a check constraint with that name exists.
--   both              -> 1 if a single check constraint matches BOTH filters.
--   neither           -> 1 if the table has at least one check constraint.
--
--   Input                          Result
--   @table null/empty              0
--   table does not exist           0
--   no check constraint matches    0
--
-- Examples:
--   $(SchemaName).check_constraint_exists(N'dbo.Users', null, N'CK_Users_Age')
--   $(SchemaName).check_constraint_exists(N'dbo.Users', N'Age >= 0', null)
--   $(SchemaName).check_constraint_exists(N'sales.Products', N'Price > 0', N'CK_Products_Price')
--   $(SchemaName).check_constraint_exists(N'dbo.Users', null, null)
--
-- Notes:
--   - Never raises: any input yields 0 or 1, never an error.
--   - Current database only: a scalar UDF cannot use dynamic SQL to inspect
--     another database, so a specification for another database yields 0.
--     Temp tables (#t) therefore always yield 0.
--   - The comparison is structural, not semantic: expressions that differ
--     only in whitespace, identifier quoting, parentheses or letter case
--     compare equal, and grouping parentheses are collapsed (e.g.
--     'a and (b or c)' vs '(a and b) or c'). See
--     check_constraint_equals for the exact rules.
--   - Only rows in sys.check_constraints are considered; a DEFAULT or FOREIGN
--     KEY constraint with the same name never satisfies this predicate.
--
-- Depends on:
--      $(SchemaName).is_empty
--      $(SchemaName).parse_table_name
--      $(SchemaName).check_constraint_equals
-- =============================================
create or alter function $(SchemaName).check_constraint_exists
(
    @table      $(SchemaName).object_name,
    @definition nvarchar(max) = null,
    @name       sysname = null
)
returns bit
as
begin
    if $(SchemaName).is_empty(@table) = 1
        return 0;

    declare
        @object_id             int,
        @db                    sysname,
        @schema                sysname,
        @table_name            sysname,
        @has_definition        bit = 0,
        @result                bit = 0;

    declare @table_info table
    (
        [object_id] int,
        [db]        sysname,
        [schema]    sysname,
        [table]     sysname
    );

    insert into @table_info
    (
        [object_id],
        [db],
        [schema],
        [table]
    )
    select
        top (1)
        [object_id],
        [db],
        [schema],
        [table]
    from $(SchemaName).parse_table_name(@table);

    select top (1)
        @object_id  = [object_id],
        @db         = [db],
        @schema     = [schema],
        @table_name = [table]
    from @table_info;

    if @db is null or @schema is null or @table_name is null
        return 0;

    -- Scalar UDFs cannot use dynamic SQL to inspect another database.
    if @db <> db_name()
        return 0;

    if @object_id is null
        return 0;

    -- Blank / whitespace-only input normalizes to the empty string and is
    -- treated as "no definition filter".
    if @definition is not null
    begin
        if isnull(@definition, N'') <> N''
            set @has_definition = 1;
    end

    set @result = case
        when exists
        (
            select 1
            from sys.check_constraints cc
            where cc.parent_object_id = @object_id
              and (@name is null or cc.name = @name)
              and (@has_definition = 0
                   or $(SchemaName).check_constraint_equals(cc.definition, @definition) = 1)
        )
            then 1
        else 0
    end;

    return @result;
end
go

create or alter function $(SchemaName).cc_exists
(
    @table      $(SchemaName).object_name,
    @definition nvarchar(max) = null,
    @name       sysname = null
)
returns bit
as
begin
    return $(SchemaName).check_constraint_exists(@table, @definition, @name);
end
go