-- =============================================
-- $(SchemaName)._index_column_info
-- =============================================
-- Parses a single index key-column element into a name and sort order.
--
-- @column accepts one of:
--   'Code'                           -> name = 'Code',  sort = ASC
--   '[Code]'                         -> name = 'Code',  sort = ASC
--   '{"name":"Price","sort":"desc"}' -> name = 'Price', sort = DESC
--   '{"name":"Price"}'               -> name = 'Price', sort = ASC (default)
--   '{"name":"Price","sort":"foo"}'  -> name = 'Price', sort = FOO, valid = 0
--
-- A plain string is always treated as the column name with ascending sort;
-- there is no trailing " ASC"/" DESC" suffix. Sort order is expressed with
-- the object form only.
--
-- Returns a single row:
--   name              sysname      -- bracket-stripped, trimmed column name
--   sort_order        nvarchar(20) -- 'ASC' | 'DESC' | raw (uppercased) sort
--   sort_order_valid  bit          -- 0 when sort is neither ASC nor DESC
--
-- The function never raises. Callers decide how to handle sort_order_valid = 0
-- (procedures can THROW; table-valued functions stay lenient).
-- =============================================
CREATE OR ALTER FUNCTION $(SchemaName)._index_column_info
(
    @column nvarchar(max)
)
RETURNS TABLE
AS
RETURN
(
    SELECT
        [name]           = CAST(LTRIM(RTRIM(REPLACE(REPLACE(p.raw_name, N'[', N''), N']', N''))) AS sysname),
        sort_order       = CAST(ISNULL(sn.sort_norm, N'ASC') AS nvarchar(20)),
        sort_order_valid = CASE
                               WHEN sn.sort_norm IS NULL OR sn.sort_norm IN (N'ASC', N'DESC')
                                   THEN CAST(1 AS bit)
                               ELSE CAST(0 AS bit)
                           END
    FROM (SELECT raw = @column) r
    CROSS APPLY (SELECT is_object = CASE WHEN LEFT(LTRIM(r.raw), 1) = N'{' THEN 1 ELSE 0 END) o
    CROSS APPLY
    (
        SELECT
            raw_name = CASE WHEN o.is_object = 1 THEN JSON_VALUE(r.raw, N'$.name') ELSE r.raw END,
            raw_sort = CASE WHEN o.is_object = 1 THEN JSON_VALUE(r.raw, N'$.sort') ELSE NULL END
    ) p
    CROSS APPLY (SELECT sort_norm = UPPER(LTRIM(RTRIM(p.raw_sort)))) sn
);
GO
