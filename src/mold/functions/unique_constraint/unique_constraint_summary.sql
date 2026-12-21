-- =============================================
-- $(SchemaName).unique_constraint_summary
-- =============================================
-- Returns summarized unique constraint information as a table if given
-- column/table/constraint name matches, otherwise returns no rows.
--
--  Input
--   name              type                       desc
-- ========== ========================= ============================
--   @name    $(SchemaName).object_name table/column(s)/constraint name
--
-- Notes:
--  - Current database only.
--  - Temp tables not supported.
--  - Check is done against sys.key_constraints joined to sys.index_columns
--  - @name is ...
--      - a table name
--      - a single column name, e.g. Users.Email
--      - a column list with sort order, e.g. 'dbo.Users(Email desc, TenantId)'
--      - a unique-constraint name.
--  - parent_columns is the key_ordinal-ordered, comma-separated column list.
--  - [definition] is that list with each column followed by ASC/DESC.
--
-- Depends on:
--      $(SchemaName).unique_constraint_info
-- =============================================
create or alter function $(SchemaName).unique_constraint_summary
(
    @name $(SchemaName).object_name
)
returns table
as
return
    (
        select
            constraint_object_id,
            constraint_name,
            parent_object,

            [definition],

            options                 = N'{' +
                 N' "enforced": '                + case when enforced = 1                then 'true' else 'false' end +
                N', "ms_shipped": '              + case when ms_shipped = 1              then 'true' else 'false' end +
                N', "published": '               + case when published = 1               then 'true' else 'false' end +
                N', "schema_published": '        + case when schema_published = 1        then 'true' else 'false' end +
                N', "system_named": '            + case when system_named = 1            then 'true' else 'false' end +
            N' }'
        from $(SchemaName).unique_constraint_info(@name)
    )
go

create or alter function $(SchemaName).uc_summary
(
    @name $(SchemaName).object_name
)
returns table
as
    return (select * from $(SchemaName).unique_constraint_summary(@name));
go