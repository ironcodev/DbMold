
-- =============================================
-- $(SchemaName).table_dependencies
-- =============================================
-- Returns catalog-discoverable objects that depend on a table.
--
-- Input formats:
--   'Table'                 -> dbo.Table
--   'Schema.Table'          -> Schema.Table
--   'Db.Schema.Table'       -> Db.Schema.Table
--   '[sales].[My.Table]'    -> sales.[My.Table]
--
-- Parameters:
--   @table             Table name.
--   @dependency_type   Optional filter:
--                        NULL       -> all dependencies
--                        structural -> structural dependencies
--                        logical    -> logical dependencies
--
-- Returns:
--   dependency         nvarchar(1000) -- object name, schema-qualified
--   type               nvarchar(64)   -- dependency object type
--   dependency_type    nvarchar(10)   -- structural | logical
--   direction          nvarchar(16)   -- incoming | outgoing | both |
--                                     -- attached | references
--   is_schema_bound    bit            -- schema-bound SQL reference
--
-- Dependency types:
--   foreign key, default, check, primary key, unique,
--   index, trigger, security policy, view, module
--
-- Structural dependencies:
--   Objects represented by actual schema relationships or objects
--   attached to the target table, including constraints, indexes,
--   triggers, and schema-bound SQL references.
--
-- Logical dependencies:
--   Non-schema-bound SQL references to the target table.
--
-- Direction:
--   incoming   - foreign key references the target table.
--   outgoing   - foreign key belongs to the target table.
--   both       - self-referencing foreign key.
--   attached   - object belongs to or is associated with the target table.
--   references - SQL object references the target table.
--
-- Notes:
--   - Foreign keys are reported once, identified by their child table
--     and constraint name.
--   - Primary keys and unique constraints are reported separately
--     from ordinary indexes.
--   - DML triggers attached to the table are reported as structural.
--   - Triggers on other tables referencing the target are reported
--     as logical dependencies.
--   - SQL modules include views, procedures, functions, and triggers.
--   - CLR modules are included where catalog dependency information
--     is available.
--   - Indexes, constraints, and triggers are structural associations,
--     but do not necessarily prevent DROP TABLE.
--   - Dynamic SQL references and application-level dependencies
--     cannot be discovered reliably.
--   - Synonyms and cross-database references are not resolved.
--   - Only dependencies in the current database are reported.
--   - Invalid @dependency_type values return no rows.
-- =============================================
CREATE OR ALTER FUNCTION $(SchemaName).table_dependencies
(
    @table $(SchemaName).object_name,
    @dependency_type varchar(10)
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
    -- Foreign keys: incoming, outgoing, and self-referencing.
    foreign_keys AS
    (
        SELECT
            dependency = QUOTENAME(OBJECT_SCHEMA_NAME(fk.parent_object_id))
                       + N'.' + QUOTENAME(OBJECT_NAME(fk.parent_object_id))
                       + N'.' + QUOTENAME(fk.name),
            type            = N'foreign key',
            dependency_type = N'structural',
            direction       = CASE
                                  WHEN fk.parent_object_id = fk.referenced_object_id
                                      THEN N'both'
                                  WHEN fk.referenced_object_id = p.object_id
                                      THEN N'incoming'
                                  ELSE N'outgoing'
                              END,
            is_schema_bound = CAST(0 AS bit)
        FROM            parsed              p
            INNER JOIN  sys.foreign_keys    fk
                ON fk.referenced_object_id = p.object_id
                OR fk.parent_object_id = p.object_id
    ),
    -- Default constraints.
    defaults AS
    (
        SELECT
            dependency = QUOTENAME(OBJECT_SCHEMA_NAME(dc.parent_object_id))
                       + N'.' + QUOTENAME(OBJECT_NAME(dc.parent_object_id))
                       + N'.' + QUOTENAME(dc.name),
            type            = N'default',
            dependency_type = N'structural',
            direction       = N'attached',
            is_schema_bound = CAST(0 AS bit)
        FROM            parsed                  p
            INNER JOIN  sys.default_constraints dc
                ON dc.parent_object_id = p.object_id
    ),
    -- CHECK constraints.
    checks AS
    (
        SELECT
            dependency = QUOTENAME(OBJECT_SCHEMA_NAME(cc.parent_object_id))
                       + N'.' + QUOTENAME(OBJECT_NAME(cc.parent_object_id))
                       + N'.' + QUOTENAME(cc.name),
            type            = N'check',
            dependency_type = N'structural',
            direction       = N'attached',
            is_schema_bound = CAST(0 AS bit)
        FROM            parsed              p
            INNER JOIN  sys.check_constraints cc
                ON cc.parent_object_id = p.object_id
    ),
    -- Primary-key and unique constraints.
    key_constraints AS
    (
        SELECT
            dependency = QUOTENAME(OBJECT_SCHEMA_NAME(kc.parent_object_id))
                       + N'.' + QUOTENAME(OBJECT_NAME(kc.parent_object_id))
                       + N'.' + QUOTENAME(kc.name),
            type            = CASE kc.type
                                  WHEN N'PK' THEN N'primary key'
                                  WHEN N'UQ' THEN N'unique'
                              END,
            dependency_type = N'structural',
            direction       = N'attached',
            is_schema_bound = CAST(0 AS bit)
        FROM            parsed                  p
            INNER JOIN  sys.key_constraints    kc
                ON kc.parent_object_id = p.object_id
    ),
    -- Ordinary indexes, excluding indexes backing PK/unique constraints.
    indexes AS
    (
        SELECT
            dependency = QUOTENAME(OBJECT_SCHEMA_NAME(i.object_id))
                       + N'.' + QUOTENAME(OBJECT_NAME(i.object_id))
                       + N'.' + QUOTENAME(i.name),
            type            = N'index',
            dependency_type = N'structural',
            direction       = N'attached',
            is_schema_bound = CAST(0 AS bit)
        FROM            parsed          p
            INNER JOIN  sys.indexes     i
                ON i.object_id = p.object_id
        WHERE i.index_id > 0
          AND i.is_hypothetical = 0
          AND i.is_primary_key = 0
          AND i.is_unique_constraint = 0
    ),
    -- DML triggers attached to the target table.
    triggers AS
    (
        SELECT
            dependency = QUOTENAME(OBJECT_SCHEMA_NAME(tr.parent_id))
                       + N'.' + QUOTENAME(OBJECT_NAME(tr.parent_id))
                       + N'.' + QUOTENAME(tr.name),
            type            = N'trigger',
            dependency_type = N'structural',
            direction       = N'attached',
            is_schema_bound = CAST(0 AS bit)
        FROM            parsed          p
            INNER JOIN  sys.triggers    tr
                ON tr.parent_id = p.object_id
    ),
    -- Security policies with predicates targeting the table.
    security_policies AS
    (
        SELECT DISTINCT
            dependency = QUOTENAME(SCHEMA_NAME(sp.schema_id))
                       + N'.' + QUOTENAME(sp.name),
            type            = N'security policy',
            dependency_type = N'structural',
            direction       = N'attached',
            is_schema_bound = CAST(0 AS bit)
        FROM            parsed                  p
            INNER JOIN  sys.security_predicates pred
                ON pred.target_object_id = p.object_id
            INNER JOIN  sys.security_policies   sp
                ON sp.object_id = pred.object_id
    ),
    -- Views and other SQL modules referencing the target table.
    modules AS
    (
        SELECT DISTINCT
            dependency = QUOTENAME(OBJECT_SCHEMA_NAME(d.referencing_id))
                       + N'.' + QUOTENAME(OBJECT_NAME(d.referencing_id)),
            type            = CASE o.type
                                  WHEN N'V' THEN N'view'
                                  WHEN N'TR' THEN N'trigger'
                                  WHEN N'TA' THEN N'trigger'
                                  ELSE N'module'
                              END,
            dependency_type = CASE d.is_schema_bound_reference
                                  WHEN 1 THEN N'structural'
                                  ELSE N'logical'
                              END,
            direction       = N'references',
            is_schema_bound = d.is_schema_bound_reference
        FROM            parsed                           p
            INNER JOIN  sys.sql_expression_dependencies d
                ON d.referenced_id = p.object_id
               AND d.referenced_class = 1
            INNER JOIN  sys.objects                      o
                ON o.object_id = d.referencing_id
        WHERE o.type IN
              (
                  N'V',   -- SQL view
                  N'P',   -- SQL stored procedure
                  N'FN',  -- SQL scalar function
                  N'IF',  -- SQL inline table-valued function
                  N'TF',  -- SQL table-valued function
                  N'PC',  -- CLR stored procedure
                  N'FS',  -- CLR scalar function
                  N'FT',  -- CLR table-valued function
                  N'TR',  -- SQL DML trigger
                  N'TA'   -- CLR DML trigger
              )
          -- Avoid reporting triggers attached to the target twice.
          AND NOT EXISTS
              (
                  SELECT 1
                  FROM sys.triggers tr
                  WHERE tr.object_id = d.referencing_id
                    AND tr.parent_id = p.object_id
              )
    ),
    all_deps AS
    (
        SELECT dependency, type, dependency_type, direction, is_schema_bound
        FROM foreign_keys

        UNION ALL

        SELECT dependency, type, dependency_type, direction, is_schema_bound
        FROM defaults

        UNION ALL

        SELECT dependency, type, dependency_type, direction, is_schema_bound
        FROM checks

        UNION ALL

        SELECT dependency, type, dependency_type, direction, is_schema_bound
        FROM key_constraints

        UNION ALL

        SELECT dependency, type, dependency_type, direction, is_schema_bound
        FROM indexes

        UNION ALL

        SELECT dependency, type, dependency_type, direction, is_schema_bound
        FROM triggers

        UNION ALL

        SELECT dependency, type, dependency_type, direction, is_schema_bound
        FROM security_policies

        UNION ALL

        SELECT dependency, type, dependency_type, direction, is_schema_bound
        FROM modules
    )
    SELECT
        dependency      = CAST(dependency AS nvarchar(1000)),
        type            = CAST(type AS nvarchar(64)),
        dependency_type = CAST(dependency_type AS nvarchar(10)),
        direction       = CAST(direction AS nvarchar(16)),
        is_schema_bound
    FROM all_deps
    WHERE dependency IS NOT NULL
      AND
      (
          @dependency_type IS NULL
          OR @dependency_type = ''
          OR dependency_type = @dependency_type
      )
);
GO
