-- =============================================
-- $(SchemaName).index_exists
-- =============================================
-- Returns 1 if the table has an index matching the given filters, 0
-- otherwise.
--
-- @table accepts the same forms as index_info/table_exists:
--   'Table', 'Schema.Table', 'Db.Schema.Table', '[sales].[My.Table]'.
--
-- @columns (optional) is a JSON array of key columns, e.g. N'["Code"]'.
-- @index_name (optional) is an index name.
--
--   - @columns only   -> 1 if any index has those key columns.
--   - @index_name only-> 1 if an index with that name exists.
--   - both            -> 1 if an index matches BOTH filters.
--   - neither         -> 1 if the table has at least one index.
--
-- Constraint-backed indexes (primary key / unique constraint) are also
-- reported; query index_info directly to distinguish them.
-- =============================================
CREATE OR ALTER FUNCTION $(SchemaName).index_exists
(
    @table      $(SchemaName).object_name,
    @columns    nvarchar(max) = NULL,
    @index_name sysname = NULL
)
RETURNS bit
AS
BEGIN
    IF $(SchemaName).is_empty(@table) = 1
        RETURN 0;

    RETURN CASE
        WHEN EXISTS (SELECT 1 FROM $(SchemaName).index_info(@table, @columns, @index_name))
            THEN 1
        ELSE 0
    END;
END;
GO
