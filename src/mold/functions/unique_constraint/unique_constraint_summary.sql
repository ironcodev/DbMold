-- =============================================
-- $(SchemaName).unique_constraint_summary
-- =============================================
-- Returns summarized unique constraint information as a table if given
-- column/table/constraint name matches, otherwise returns no rows.
--
--  Input
--   name             type                         desc
-- ========== ========================= ============================
--   @name    $(SchemaName).object_name column/table/constraint name
--                                      (may also be 'Table(col1, col2)')
--
-- Notes:
--  - Current database only.
--  - Temp tables not supported.
--  - Check is done against sys.unique_constraints joined to the backing
--    unique index and its key columns.
--  - @name is ...
--      - a column name (together with its table), e.g. Users.Email
--      - a table name
--      - a unique-constraint name.
--      - a column list, e.g. 'dbo.Users(Email, TenantId)'
--
-- Depends on:
--      $(SchemaName).unique_constraint_info
--      $(SchemaName)._normalize_unique_constraint_for_compare
-- =============================================
create or alter function $(SchemaName).unique_constraint_summary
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

            [definition],

            options                 = N'{' +
                N' "enforced": '                + case when enforced = 1                then 'true' else 'false' end +
                N' "ms_shipped": '              + case when ms_shipped = 1              then 'true' else 'false' end +
                N',"published": '               + case when published = 1               then 'true' else 'false' end +
                N',"schema_published": '        + case when schema_published = 1        then 'true' else 'false' end +
                N',"system_named": '            + case when system_named = 1            then 'true' else 'false' end +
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