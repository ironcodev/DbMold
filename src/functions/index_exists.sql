-- =============================================
-- $(SchemaName).index_exists
-- =============================================
-- Returns 1 if the table has a b-tree index with the given name, 0
-- otherwise.
--
-- @table accepts the same forms as index_info/table_exists:
--   'Table', 'Schema.Table', 'Db.Schema.Table', '[sales].[My.Table]'.
--
-- Only current-database user tables are recognized. Constraint-backed
-- indexes (primary key / unique constraint) are also reported, because
-- they appear in sys.indexes; callers that need to distinguish them
-- should query index_info directly.
-- =============================================
CREATE OR ALTER FUNCTION $(SchemaName).index_exists
(
    @table      $(SchemaName).object_name,
    @index_name sysname
)
RETURNS bit
AS
BEGIN
    IF $(SchemaName).is_empty(@table) = 1
        OR $(SchemaName).is_empty(@index_name) = 1
        RETURN 0;

    RETURN CASE
        WHEN EXISTS (SELECT 1 FROM $(SchemaName).index_info(@table, @index_name))
            THEN 1
        ELSE 0
    END;
END;
GO
