-- =============================================
-- $(SchemaName).check_constraint_summary
-- =============================================
-- Returns summarized check constraint information as a table
--  if given table has a CHECK CONSTRAINT matching given,
--  column/table/constraint name, otherwise returns nothing (no rows).
--
--  Input
--   name             type                         desc
-- ========== ========================= ============================
--   @name    $(SchemaName).object_name column/table/constraint name
--
-- Notes:
--  - Current database only.
--  - Temp tables not supported.
--  - Check is done against rows in sys.check_constraints.
--  - @name is ...
--      - a column name (together with its table), e.g. Users.Age
--      - a table name
--      - a check-constraint name.
--
-- Filters:
--   @name
--      - column name      -> 1 if at least one check constraint found on the given column.
--      - table name       -> 1 if at least one check constraint found on the given table.
--      - constraint name  -> 1 if a check constraint matching given name is found.
--
-- Depends on:
--      $(SchemaName).check_constraint_info
-- =============================================
create or alter function $(SchemaName).check_constraint_summary
(
    @name      $(SchemaName).object_name
)
returns table
as
return
    (
        select
            constraint_object_id,
            constraint_name,
            parent_object,
            parent_column,

            $(SchemaName)._normalize_check_constraint_for_compare(definition) as [definition],

            disabled,

            options                 = N'{' +
                 N' "ms_shipped": '              + case when ms_shipped = 1              then 'true' else 'false' end +
                N', "not_for_replication": '     + case when not_for_replication = 1     then 'true' else 'false' end +
                N', "not_trusted": '             + case when not_trusted = 1             then 'true' else 'false' end +
                N', "published": '               + case when published = 1               then 'true' else 'false' end +
                N', "schema_published": '        + case when schema_published = 1        then 'true' else 'false' end +
                N', "system_named": '            + case when system_named = 1            then 'true' else 'false' end +
                N', "uses_database_collation": ' + case when uses_database_collation = 1 then 'true' else 'false' end +
            N' }'
        from $(SchemaName).check_constraint_info(@name)
    )
go

create or alter function $(SchemaName).cc_summary
(
    @name $(SchemaName).object_name
)
returns table
as
    return (select * from $(SchemaName).check_constraint_summary(@name));
go