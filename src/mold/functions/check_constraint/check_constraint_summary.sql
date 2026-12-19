-- =============================================
-- $(SchemaName).check_constraint_summary
-- =============================================
-- Returns table
--
--  Input
--      name                type                    desc
-- ===================== ========================= ============================
--      @table          $(SchemaName).object_name   table name
--      @definition     nvarchar(max)               check constraint definition
--      @name           sysname                     constraint name (optional)
--
-- Notes:
--  - @definition is a CHECK expression string, e.g.
--   N'Age >= 0' or N'StartDate <= EndDate'. It is compared with
--   check_constraint_equals(cc.definition, @definition). A @definition that normalizes
--   to the empty string (blank / whitespace only) is treated as
--   "no definition filter".
--  - @name is a check-constraint name. if provided, check constraint must also
--   match @name.
--
-- Filters:
--   @definition only  -> if any check constraint on the table has a definition
--                        equal to the given definition.
--   @name only        -> if a check constraint with that name exists.
--   both              -> if a single check constraint matches BOTH definition and name.
--   neither           -> returns empty row.
--
-- Examples:
--   select * from $(SchemaName).check_constraint_summary(N'dbo.Users', null, N'CK_Users_Age')
--   select * from $(SchemaName).check_constraint_summary(N'dbo.Users', N'Age >= 0', null)
--   select * from $(SchemaName).check_constraint_summary(N'sales.Products', N'Price > 0', N'CK_Products_Price')
--   select * from $(SchemaName).check_constraint_summary(N'dbo.Users', null, null)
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
--      $(SchemaName).is_empty
--      $(SchemaName).parse_table_name
--      $(SchemaName).check_constraint_equals
-- =============================================
create or alter function $(SchemaName).check_constraint_summary
(
    @table      $(SchemaName).object_name,
    @definition nvarchar(max) = null,
    @name       sysname = null
)
returns table
as
return
    (
        select
            constraint_object_id,
            constraint_name,
            parent_column,
            disabled,
            options
        from
        (
            select
                constraint_object_id,
                constraint_name,
                parent_column,

                disabled,

                options                 = N'{' +
                    N' "ms_shipped": '              + case when ms_shipped = 1              then 'true' else 'false' end +
                    N',"not_for_replication": '     + case when not_for_replication = 1     then 'true' else 'false' end +
                    N',"not_trusted": '             + case when not_trusted = 1             then 'true' else 'false' end +
                    N',"published": '               + case when published = 1               then 'true' else 'false' end +
                    N',"schema_published": '        + case when schema_published = 1        then 'true' else 'false' end +
                    N',"system_named": '            + case when system_named = 1            then 'true' else 'false' end +
                    N',"uses_database_collation": ' + case when uses_database_collation = 1 then 'true' else 'false' end +
                N' }'
            from    m.check_constraint_info(@table, @definition, @name)
        ) q
    )
go

create or alter function $(SchemaName).cc_summary
(
    @table      $(SchemaName).object_name,
    @definition nvarchar(max) = null,
    @name       sysname = null
)
returns table
as
    return (select * from $(SchemaName).check_constraint_summary(@table, @definition, @name));
go