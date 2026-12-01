-- =============================================
-- $(SchemaName).index_info
-- =============================================
-- Returns detailed information for the indexes of a table, one row per index.
--
-- Input formats for @table:
--   'Table'                 -> dbo.Table
--   'Schema.Table'          -> Schema.Table
--   'Db.Schema.Table'       -> Db.Schema.Table
--   '[sales].[My.Table]'    -> sales.[My.Table]
--
-- @columns (optional) is a JSON array of key columns, each optionally ending
-- with " ASC" or " DESC", e.g. N'["Code","Price DESC"]'. When supplied, only
-- indexes whose key columns match (in order) are returned.
--
-- @index_name (optional) is an index name. When supplied, only that index is
-- returned.
--
-- When both @columns and @index_name are supplied, both filters apply. When
-- neither is supplied, every index of the table is returned.
--
-- Returns (one row per index):
--   object_id, db, schema_name, table_name,
--   index_id, index_name, type, type_desc,
--   is_unique, is_primary_key, is_unique_constraint, is_disabled,
--   has_filter, filter_definition,
--   fill_factor, is_padded, ignore_dup_key,
--   allow_row_locks, allow_page_locks, optimize_for_sequential_key,
--   no_recompute, data_space_name, data_compression,
--   key_columns, include_columns
--
-- Notes:
--   - Heaps (index_id = 0) and hypothetical indexes are excluded.
--   - Constraint-backed indexes (primary key / unique constraint) are also
--     reported; use is_primary_key / is_unique_constraint to tell them apart.
--   - key_columns / include_columns are QUOTENAME'd, ordered lists.
--     Key columns carry a trailing ' DESC' marker when descending.
--   - data_compression is NULL when the index's partitions disagree, and
--     is the tinyint from sys.partitions otherwise (0 = NONE, 1 = ROW,
--     2 = PAGE).
--   - no_recompute comes from sys.stats (statistics_norecompute).
--   - Catalog metadata is read from the current database only.
-- =============================================
CREATE OR ALTER FUNCTION $(SchemaName).index_info
(
    @table      $(SchemaName).object_name,
    @columns    nvarchar(max) = NULL,
    @index_name sysname = NULL
)
RETURNS TABLE
AS
RETURN
(
    WITH
    parsed AS
    (
        SELECT
            p.[object_id],
            p.[db],
            p.[schema],
            p.[table]
        FROM $(SchemaName).parse_table_name(@table) p
        WHERE p.[db] = DB_NAME()
          AND p.[table] IS NOT NULL
    ),
    spec AS
    (
        SELECT key_columns = STRING_AGG(
                   QUOTENAME(e.col) + CASE WHEN b.is_desc = 1 THEN N' DESC' ELSE N'' END,
                   N', ') WITHIN GROUP (ORDER BY CONVERT(int, k.[key]))
        FROM OPENJSON(@columns) k
        CROSS APPLY (SELECT v = LTRIM(RTRIM(k.[value]))) a
        CROSS APPLY
        (
            SELECT
                is_desc = CASE WHEN UPPER(RIGHT(a.v, 5)) = N' DESC' THEN 1 ELSE 0 END,
                is_asc  = CASE WHEN UPPER(RIGHT(a.v, 4)) = N' ASC'  THEN 1 ELSE 0 END
        ) b
        CROSS APPLY
        (
            SELECT base =
                CASE
                    WHEN b.is_desc = 1 THEN LEFT(a.v, LEN(a.v) - 5)
                    WHEN b.is_asc  = 1 THEN LEFT(a.v, LEN(a.v) - 4)
                    ELSE a.v
                END
        ) d
        CROSS APPLY (SELECT col = LTRIM(RTRIM(REPLACE(REPLACE(d.base, N'[', N''), N']', N'')))) e
    )
    SELECT
        [object_id]                     = p.[object_id],
        [db]                            = p.[db],
        [schema_name]                   = p.[schema],
        [table_name]                    = p.[table],

        [index_id]                      = i.index_id,
        [index_name]                    = i.name,
        [type]                          = i.[type],
        [type_desc]                     = i.type_desc,

        [is_unique]                     = i.is_unique,
        [is_primary_key]                = i.is_primary_key,
        [is_unique_constraint]          = i.is_unique_constraint,
        [is_disabled]                   = i.is_disabled,

        [has_filter]                    = i.has_filter,
        [filter_definition]             = i.filter_definition,

        [fill_factor]                   = i.fill_factor,
        [is_padded]                     = i.is_padded,
        [ignore_dup_key]                = i.ignore_dup_key,
        [allow_row_locks]               = i.allow_row_locks,
        [allow_page_locks]              = i.allow_page_locks,
        [optimize_for_sequential_key]   = i.optimize_for_sequential_key,

        [no_recompute]                  = st.no_recompute,
        [data_space_name]               = ds.name,
        [data_compression]              = cmp.data_compression,

        [key_columns]                   = kc.key_columns,
        [include_columns]               = inc.include_columns
    FROM            parsed          p
        INNER JOIN  sys.indexes     i   ON i.object_id = p.[object_id]
        LEFT JOIN   sys.stats       st  ON st.object_id = i.object_id
                                            AND st.stats_id = i.index_id
        LEFT JOIN   sys.data_spaces ds  ON ds.data_space_id = i.data_space_id
        OUTER APPLY
        (
            SELECT data_compression = MAX(pd.data_compression)
            FROM sys.partitions pd
            WHERE pd.object_id = i.object_id
              AND pd.index_id  = i.index_id
            HAVING COUNT(DISTINCT pd.data_compression) = 1
        ) cmp
        OUTER APPLY
        (
            SELECT key_columns = STRING_AGG(
                       QUOTENAME(c.name)
                       + CASE WHEN ic.is_descending_key = 1 THEN N' DESC' ELSE N'' END,
                       N', ') WITHIN GROUP (ORDER BY ic.key_ordinal)
            FROM            sys.index_columns ic
                INNER JOIN  sys.columns      c
                    ON c.object_id = ic.object_id
                   AND c.column_id = ic.column_id
            WHERE ic.object_id = i.object_id
              AND ic.index_id  = i.index_id
              AND ic.is_included_column = 0
              AND ic.key_ordinal > 0
        ) kc
        OUTER APPLY
        (
            SELECT include_columns = STRING_AGG(QUOTENAME(c.name), N', ')
                                         WITHIN GROUP (ORDER BY ic.index_column_id)
            FROM            sys.index_columns ic
                INNER JOIN  sys.columns      c
                    ON c.object_id = ic.object_id
                   AND c.column_id = ic.column_id
            WHERE ic.object_id = i.object_id
              AND ic.index_id  = i.index_id
              AND ic.is_included_column = 1
        ) inc
        CROSS JOIN spec
    WHERE i.index_id > 0
      AND i.is_hypothetical = 0
      AND (@index_name IS NULL OR i.name = @index_name)
      AND (@columns IS NULL OR LOWER(kc.key_columns) = LOWER(spec.key_columns))
);
GO
