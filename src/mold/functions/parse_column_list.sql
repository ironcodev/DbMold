-- =============================================
-- $(SchemaName).parse_column_list
-- =============================================
-- parses a string assuming it contains a single column name,
-- or a list of column names enclosed by paranthesis,
-- and returns its db, schema, table, column parts as a list of rows.
--
-- Supports temp tables as well.
-- does not check validity of db, schema, table, column.
-- mainly used in primary key/foreign key references
--
-- Input formats:
--      single column:
--          'Table.Column'                  -> {DB_NAME()}.dbo.Table.Column
--          '#Table.Column'                 -> tempdb.dbo.#Table.Column
--          '##Table.Column'                -> tempdb.dbo.##Table.Column
--          'Schema.Table.Column'           -> {DB_NAME()}.Schema.Table.Column
--          'Db.Schema.Table.Column'        -> Db.Schema.Table.Column
--          '[sales].[My.Table].[My.Column]'-> {DB_NAME()}.sales.[My.Table].[My.Column]
--
--      multiple columns:
--          'Table(Col1, Col2)'                  -> {DB_NAME()}.dbo.Table(Col1, Col2)
--          '#Table(Col1, Col2)'                 -> tempdb.dbo.#Table(Col1, Col2)
--          '##Table(Col1, Col2)'                -> tempdb.dbo.##Table(Col1, Col2)
--          'Schema.Table(Col1, Col2)'           -> {DB_NAME()}.Schema.Table(Col1, Col2)
--          'Db.Schema.Table(Col1, Col2)'        -> Db.Schema.Table(Col1, Col2)
--          '[sales].[My.Table].[My(Col1, Col2)]'-> {DB_NAME()}.sales.[My.Table].[My(Col1, Col2)]
--
-- Returned table:
-- (
--		[object_id]		int null,
--		[db] 			sysname null,
--		[schema] 		sysname null,
--		[table] 		sysname null,
--		[column] 		sysname null,
--		[real_table]	sysname null,
--		[quoted_table]	$(SchemaName).object_name null,
--		[quoted_column]	$(SchemaName).object_name null,
--      [ord]           int
-- )
--
-- Dependens on:
--      $(SchemaName).trim_right
--      $(SchemaName).parse_table_name
--      $(SchemaName).parse_column_name
-- =============================================
CREATE OR ALTER FUNCTION $(SchemaName).parse_column_list
(
    @name nvarchar(2000)
)
RETURNS TABLE
AS
RETURN
    WITH
        parsed AS
        (
            SELECT
                ends_with_rparen =
                    CASE
                        WHEN LEN(@name) >= 1 AND RIGHT(@name, 1) = N')' THEN 1
                        ELSE 0
                    END
        ),
        nums AS
        (
            SELECT TOP (LEN(@name))
                n = ROW_NUMBER() OVER (ORDER BY (SELECT NULL))
            FROM sys.all_objects a CROSS JOIN sys.all_objects b
        ),
        positions AS
        (
            SELECT
                n = nums.n,
                ch = SUBSTRING(@name, nums.n, 1)
            FROM nums
        ),
        depth_calc AS
        (
            SELECT
                n, ch,
                depth = SUM(
                    CASE
                        WHEN ch = N']' THEN 1
                        WHEN ch = N'[' THEN -1
                        ELSE 0
                    END
                ) OVER (ORDER BY n ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING)
            FROM positions
        ),
        matching_open AS
        (
            SELECT TOP (1) n AS open_pos
            FROM depth_calc
            WHERE ch = N'('
                AND ISNULL(depth, 0) = 0
                AND (SELECT ends_with_rparen FROM parsed) = 1
            ORDER BY n DESC
        ),
        parts AS
        (
            SELECT
                table_part =
                    CASE
                        WHEN (SELECT open_pos FROM matching_open) IS NOT NULL THEN
                            $(SchemaName).trim_right(
                                LEFT(@name, (SELECT open_pos FROM matching_open) - 1),
                                N'.', 0)
                        ELSE @name
                    END,
                column_part =
                    CASE
                        WHEN (SELECT open_pos FROM matching_open) IS NOT NULL THEN
                            SUBSTRING(@name,
                                (SELECT open_pos FROM matching_open) + 1,
                                LEN(@name) - (SELECT open_pos FROM matching_open) - 1)
                        ELSE NULL
                    END
            FROM parsed
        ),
        tbl AS
        (
            SELECT
                pt.[object_id],
                pt.[db],
                pt.[schema],
                pt.[table],
                pt.[real_table],
                pt.[quoted_table],
                pt.[quoted_column],
                pp.column_part
            FROM parts pp
            CROSS APPLY $(SchemaName).parse_table_name(pp.table_part) pt
        )
    -- Branch 1: multi-column form.
    SELECT
        [object_id]     = t.object_id,
        [db]            = t.[db],
        [schema]        = t.[schema],
        [table]         = t.[table],
        [column]        = LTRIM(RTRIM(j.[value])),
        [real_table]    = t.[real_table],
        [quoted_table]  = t.[quoted_table],
        [quoted_column] = t.[quoted_column],
        [ord]           = j.[key] + 1
    FROM tbl t
    CROSS APPLY OPENJSON(
        N'[' + ISNULL(
            N'"' + REPLACE(REPLACE(t.column_part, N'"', N'""'), N',', N'","') + N'"',
            N'null'
        ) + N']'
    ) j
    WHERE t.column_part IS NOT NULL

    UNION ALL

    -- Branch 2: single-column form.
    SELECT
        [object_id]     = pc.[object_id],
        [db]            = pc.[db],
        [schema]        = pc.[schema],
        [table]         = pc.[table],
        [column]        = pc.[column],
        [real_table]    = pc.[real_table],
        [quoted_table]  = pc.[quoted_table],
        [quoted_column] = pc.[quoted_column],
        [ord]           = 1
    FROM $(SchemaName).parse_column_name(@name) pc
    WHERE NOT EXISTS (SELECT 1 FROM parts WHERE column_part IS NOT NULL)
        AND pc.[column] IS NOT NULL;
GO