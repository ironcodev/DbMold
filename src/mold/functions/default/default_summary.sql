-- =============================================
-- $(SchemaName).default_info
-- =============================================
-- Returns table
--
--  Input
--      name                type                    desc
-- ===================== ========================= ============================
--      @column          $(SchemaName).object_name   column name
--
-- Notes:
--
-- Filters:
--   @definition only  -> if any check constraint on the table has a definition
--                        equal to the given definition.
--   @name only        -> if a check constraint with that name exists.
--   both              -> if a single check constraint matches BOTH definition and name.
--   neither           -> returns empty row.
--
-- Examples:
--   select * from $(SchemaName).check_constraint_info(N'dbo.Users', null, N'CK_Users_Age')
--   select * from $(SchemaName).check_constraint_info(N'dbo.Users', N'Age >= 0', null)
--   select * from $(SchemaName).check_constraint_info(N'sales.Products', N'Price > 0', N'CK_Products_Price')
--   select * from $(SchemaName).check_constraint_info(N'dbo.Users', null, null)
--
-- Notes:
--  - Current database only.
--  - Temp tables (#t) not supported.
--  - The comparison is structural, not semantic: expressions that differ
--     only in whitespace, identifier quoting, parentheses or letter case
--     compare equal, and grouping parentheses are collapsed (e.g.
--     'a and (b or c)' vs '(a and b) or c'). See
--   - Check is done against rows in sys.check_constraints.
--
-- Depends on:
--      $(SchemaName).default_info
-- =============================================
create or alter function $(SchemaName).default_summary
(
    @name $(SchemaName).object_name
)
returns table
return
    (
        select
            constraint_object_id,
            constraint_name,
            parent_object,
            parent_column,

            $(SchemaName)._normalize_default_for_compare(definition) as [definition],

            options                 = N'{' +
                 N' "ms_shipped": '              + case when ms_shipped = 1              then 'true' else 'false' end +
                N', "published": '               + case when published = 1               then 'true' else 'false' end +
                N', "schema_published": '        + case when schema_published = 1        then 'true' else 'false' end +
                N', "system_named": '            + case when system_named = 1            then 'true' else 'false' end +
            N' }'
        from $(SchemaName).default_info(@name)
    )
go

create or alter function $(SchemaName).def_summary
(
    @name $(SchemaName).object_name
)
returns table
as
    return (select * from $(SchemaName).default_summary(@name));
go