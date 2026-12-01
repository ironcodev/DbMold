-- =============================================
-- $(SchemaName).drop_index
-- =============================================
-- Drops a b-tree index from a JSON specification. Idempotent: a missing
-- index (or no match) is a silent no-op.
--
-- Input (@spec nvarchar(max)):
--   {
--     "name":      "IX_products_code", -- optional (index name)
--     "table":     "products",         -- optional (required with "columns")
--     "columns":   [ "code" ],         -- optional (alternative to "name")
--     "forceDrop": false,              -- optional; allow dropping a PK/unique constraint
--     "dryRun":    false,              -- optional
--     "timeout": 10000                 -- optional; accepted for consistency
--                                      -- (no app-lock is taken)
--   }
--
--   "table" accepts 'Table', 'Schema.Table', or 'Db.Schema.Table'.
--   "columns" entries may end with " DESC" and must be matched in order.
--
-- Resolution:
--   - "columns" (requires "table"): drops the single index on that table whose
--     key columns match.
--   - "name" + "table": drops that index if it exists; otherwise a silent
--     no-op.
--   - "name" only: searches the whole database for that name. 0 matches ->
--     no-op; 1 match -> drop; 2+ matches -> error (specify "table").
--   - "name" and "columns" are mutually exclusive.
--
-- Result: one row (status, detail).
--   status  'DROPPED' | 'NO CHANGE' | 'DRY RUN'
--   detail  human summary, or the SQL for a dry run.
--
-- Behavior:
--   - A missing table, missing index, or no match is a silent no-op.
--   - A primary-key or unique-constraint backing index is refused by default.
--     With "forceDrop": true it is dropped via ALTER TABLE ... DROP CONSTRAINT.
--   - Uses a transaction; no application lock (DROP INDEX takes a Sch-M lock).
-- =============================================
CREATE OR ALTER PROCEDURE $(SchemaName).drop_index
    @spec nvarchar(max)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT OFF;

    DECLARE
        @name       sysname,
        @table      nvarchar(1000),
        @force_drop bit = 0,
        @dry_run    bit = 0,
        @timeout    int = 10000;

    IF @spec IS NULL OR ISJSON(@spec) <> 1
        THROW 50000, N'drop_index: invalid JSON specification.', 1;

    SELECT
        @name       = j.[name],
        @table      = j.[table],
        @force_drop = ISNULL(TRY_CAST(JSON_VALUE(@spec, N'$.forceDrop') AS bit), 0),
        @dry_run    = ISNULL(TRY_CAST(JSON_VALUE(@spec, N'$.dryRun')  AS bit), 0),
        @timeout    = ISNULL(TRY_CAST(JSON_VALUE(@spec, N'$.timeout') AS int), 10000)
    FROM OPENJSON(@spec)
    WITH
    (
        [name]  sysname        N'$.name',
        [table] nvarchar(1000) N'$.table'
    ) j;

    DECLARE @has_name bit =
        CASE WHEN @name IS NULL OR $(SchemaName).is_empty(@name) = 1 THEN 0 ELSE 1 END;
    DECLARE @has_table bit =
        CASE WHEN @table IS NULL OR $(SchemaName).is_empty(@table) = 1 THEN 0 ELSE 1 END;
    DECLARE @has_columns bit =
        CASE WHEN EXISTS (SELECT 1 FROM OPENJSON(@spec, N'$.columns')) THEN 1 ELSE 0 END;

    IF @has_name = 0 AND @has_columns = 0
        THROW 50000, N'drop_index: either "name" or "columns" is required.', 1;

    IF @has_name = 1 AND @has_columns = 1
        THROW 50000, N'drop_index: "name" and "columns" are mutually exclusive.', 1;

    IF @has_columns = 1 AND @has_table = 0
        THROW 50000, N'drop_index: "columns" requires "table".', 1;

    -- Resolve the table once when provided.
    DECLARE @table_id int, @db sysname, @schema sysname, @tbl sysname;

    IF @has_table = 1
    BEGIN
        SELECT
            @table_id = p.[object_id],
            @db       = p.[db],
            @schema   = p.[schema],
            @tbl      = p.[table]
        FROM $(SchemaName).parse_table_name(@table) p;

        IF @db IS NULL SET @db = DB_NAME();
        IF @schema IS NULL SET @schema = N'dbo';
    END;

    DECLARE @matched TABLE
    (
        schema_name          sysname,
        table_name           sysname,
        index_name           sysname,
        is_primary_key       bit,
        is_unique_constraint bit
    );

    IF @has_columns = 1
    BEGIN
        -- Missing table -> silent no-op.
        IF @table_id IS NULL
        BEGIN
            SELECT status = N'NO CHANGE', detail = N'index does not exist';
            RETURN;
        END;

        DECLARE @key_list nvarchar(max);

        SELECT @key_list = STRING_AGG(
                   QUOTENAME(e.col) + CASE WHEN b.is_desc = 1 THEN N' DESC' ELSE N'' END,
                   N', ') WITHIN GROUP (ORDER BY CONVERT(int, k.[key]))
        FROM OPENJSON(@spec, N'$.columns') k
        CROSS APPLY (SELECT v = LTRIM(RTRIM(k.[value]))) a
        CROSS APPLY (SELECT is_desc = CASE WHEN UPPER(RIGHT(a.v, 5)) = N' DESC' THEN 1 ELSE 0 END) b
        CROSS APPLY (SELECT base = CASE WHEN b.is_desc = 1 THEN LEFT(a.v, LEN(a.v) - 5) ELSE a.v END) d
        CROSS APPLY (SELECT col = LTRIM(RTRIM(REPLACE(REPLACE(d.base, N'[', N''), N']', N'')))) e;

        -- Match b-tree indexes by their key columns (including constraint-backed).
        INSERT @matched (schema_name, table_name, index_name, is_primary_key, is_unique_constraint)
        SELECT schema_name, table_name, index_name, is_primary_key, is_unique_constraint
        FROM $(SchemaName).index_info(@table, NULL)
        WHERE [type] IN (1, 2)
          AND LOWER(key_columns) = LOWER(@key_list);
    END
    ELSE IF @has_name = 1 AND @has_table = 1
    BEGIN
        IF @table_id IS NULL
        BEGIN
            SELECT status = N'NO CHANGE', detail = N'index does not exist';
            RETURN;
        END;

        INSERT @matched (schema_name, table_name, index_name, is_primary_key, is_unique_constraint)
        SELECT schema_name, table_name, index_name, is_primary_key, is_unique_constraint
        FROM $(SchemaName).index_info(@table, @name);
    END
    ELSE -- name only: search the whole database
    BEGIN
        INSERT @matched (schema_name, table_name, index_name, is_primary_key, is_unique_constraint)
        SELECT s.name, o.name, i.name, i.is_primary_key, i.is_unique_constraint
        FROM sys.indexes i
        INNER JOIN sys.objects o ON o.object_id = i.object_id AND o.type = N'U'
        INNER JOIN sys.schemas s ON s.schema_id = o.schema_id
        WHERE i.name = @name
          AND i.index_id > 0
          AND i.is_hypothetical = 0;
    END;

    -- Evaluate matches.
    IF NOT EXISTS (SELECT 1 FROM @matched)
    BEGIN
        SELECT status = N'NO CHANGE', detail = N'index does not exist';
        RETURN;
    END;

    IF (SELECT COUNT(*) FROM @matched) > 1
    BEGIN
        IF @has_columns = 1
            THROW 50000, N'drop_index: the columns match more than one index; specify "name".', 1;
        ELSE
            THROW 50000, N'drop_index: the name matches more than one index; specify "table".', 1;
    END;

    DECLARE
        @target_schema sysname,
        @target_table  sysname,
        @target_index  sysname,
        @target_is_pk  bit,
        @target_is_uq  bit;

    SELECT
        @target_schema = schema_name,
        @target_table  = table_name,
        @target_index  = index_name,
        @target_is_pk  = is_primary_key,
        @target_is_uq  = is_unique_constraint
    FROM @matched;

    DECLARE @ddl nvarchar(max);

    IF @target_is_pk = 1 OR @target_is_uq = 1
    BEGIN
        IF @force_drop = 0
            THROW 50000, N'drop_index: the index backs a primary key or unique constraint; set "forceDrop": true to drop it via ALTER TABLE ... DROP CONSTRAINT.', 1;

        SET @ddl = N'ALTER TABLE ' + QUOTENAME(@target_schema) + N'.' + QUOTENAME(@target_table)
                 + N' DROP CONSTRAINT ' + QUOTENAME(@target_index) + N';';
    END
    ELSE
    BEGIN
        SET @ddl = N'DROP INDEX IF EXISTS ' + QUOTENAME(@target_index)
                 + N' ON ' + QUOTENAME(@target_schema) + N'.' + QUOTENAME(@target_table) + N';';
    END;

    IF @dry_run = 1
    BEGIN
        SELECT status = N'DRY RUN', detail = @ddl;
        RETURN;
    END;

    DECLARE @started_transaction bit = 0;

    BEGIN TRY
        IF @@TRANCOUNT = 0
        BEGIN
            BEGIN TRANSACTION;
            SET @started_transaction = 1;
        END;

        EXEC sp_executesql @ddl;

        IF @started_transaction = 1
            COMMIT TRANSACTION;

        SELECT status = N'DROPPED', detail = N'index dropped';
    END TRY
    BEGIN CATCH
        IF @started_transaction = 1
        BEGIN
            IF XACT_STATE() <> 0
                ROLLBACK TRANSACTION;
        END;

        THROW;
    END CATCH;
END;
GO
