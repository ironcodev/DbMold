-- =============================================
-- $(SchemaName).table_dependencies
-- =============================================
-- Returns every object that depends on a table: foreign keys that reference it
-- (incoming), views, and other modules (procedures, functions) that reference
-- it.
--
-- Input formats:
--   'Table'                 -> dbo.Table
--   'Schema.Table'          -> Schema.Table
--   'Db.Schema.Table'       -> Db.Schema.Table
--   '[sales].[My.Table]'    -> sales.[My.Table]
--
-- Returns:
--   dependency  nvarchar(1000)  -- object name (may be schema-qualified)
--   type        nvarchar(64)    -- 'foreign key' | 'default' | 'view' | 'module'
--
-- Notes:
--   - Reported: incoming foreign keys, views, modules (procedures, functions),
--     and the table's default constraints (type 'default'). Default constraints
--     are distinct schema objects attached to the table's columns.
--   - Not reported: indexes, statistics, triggers, and outgoing foreign keys —
--     inseparable parts of the table itself.
--   - An incoming foreign key is reported once, identified by its child table
--     and constraint name.
--   - sys.sql_expression_dependencies is authoritative for schema-bound
--     objects and best-effort for non-schema-bound ones.
-- =============================================
CREATE OR ALTER FUNCTION $(SchemaName).table_dependencies
(
    @table $(SchemaName).object_name
)
RETURNS TABLE
AS
RETURN
(
    WITH
    parsed AS
    (
        SELECT
            [object_id],
            [db],
            [schema],
            [table]
        FROM $(SchemaName).parse_table_name(@table)
        WHERE [db] = DB_NAME() AND [table] IS NOT NULL
    ),
    -- Incoming foreign keys: this table is the referenced (parent) side.
    fk AS
    (
        SELECT
            dependency = QUOTENAME(OBJECT_SCHEMA_NAME(fk.parent_object_id))
                       + N'.' + QUOTENAME(OBJECT_NAME(fk.parent_object_id))
                       + N'.' + QUOTENAME(fk.name),
            type       = N'foreign key'
        FROM            parsed           p
            INNER JOIN  sys.foreign_keys fk
                ON fk.referenced_object_id = p.object_id
    ),
    -- Default constraints on the table's columns.
    defaults AS
    (
        SELECT
            dependency = QUOTENAME(OBJECT_SCHEMA_NAME(dc.parent_object_id))
                       + N'.' + QUOTENAME(OBJECT_NAME(dc.parent_object_id))
                       + N'.' + QUOTENAME(dc.name),
            type       = N'default'
        FROM            parsed                  p
            INNER JOIN  sys.default_constraints dc
                ON dc.parent_object_id = p.object_id
    ),
    -- Views and other modules (procs, functions) that reference the table.
    modules AS
    (
        SELECT DISTINCT
            dependency = QUOTENAME(OBJECT_SCHEMA_NAME(d.referencing_id))
                       + N'.' + QUOTENAME(OBJECT_NAME(d.referencing_id)),
            type       = CASE o.type
                             WHEN N'V' THEN N'view'
                             ELSE N'module'
                         END
        FROM            parsed                           p
            INNER JOIN  sys.sql_expression_dependencies  d
                ON d.referenced_id = p.object_id
            INNER JOIN  sys.objects                      o
                ON o.object_id = d.referencing_id
        WHERE o.type IN (N'V', N'P', N'FN', N'IF', N'TF')
    ),
    all_deps AS
    (
        SELECT dependency, type FROM fk
        UNION ALL
        SELECT dependency, type FROM defaults
        UNION ALL
        SELECT dependency, type FROM modules
    )
    SELECT
        dependency,
        type
    FROM all_deps
    WHERE dependency IS NOT NULL
);
GO
