-- =============================================
-- $(SchemaName).create_index
-- =============================================
-- Creates or converges a b-tree index on a table from a JSON specification.
-- Idempotent: re-running the same @spec is safe.
--
-- Input (@spec nvarchar(max)):
--   {
--     "name":      "IX_products_code",   -- optional (see default below)
--     "table":     "products",           -- required: Tbl | Schema.Tbl | Db.Schema.Tbl
--     "columns":   [ "code" ],           -- required; each may end with " ASC" or " DESC"
--     "include":   [ "price" ],          -- optional; INCLUDE columns (nonclustered only)
--     "unique":    false,                -- optional, default false
--     "clustered": false,                -- optional, default false
--     "filter":    "code IS NOT NULL",   -- optional; filtered-index WHERE predicate
--     "filegroup": "PRIMARY",            -- optional; omit to inherit the table's filegroup
--     "rebuild":   false,                -- optional; force a rebuild even when unchanged
--     "dryRun":    false,                -- optional
--     "timeout":   10000,                -- optional, lock timeout ms
--     "options": {
--       "fillfactor": 0,                 -- 0 = server default
--       "pad_index": false,
--       "statistics_norecompute": false,
--       "sort_in_tempdb": false,
--       "ignore_dup_key": false,         -- requires "unique": true
--       "online": false,
--       "allow_row_locks": true,
--       "allow_page_locks": true,
--       "optimize_for_sequential_key": false,
--       "data_compression": "NONE"       -- NONE (default) | ROW | PAGE; NONE omits the clause
--     }
--   }
--
--   Default name: IX_<table>_<col1>X<col2>... (truncated to 128 chars with a
--   hash suffix when too long).
--
-- Result: one row (status, detail).
--   status  'CREATED' | 'ALTERED' | 'NO CHANGE' | 'DRY RUN'
--   detail  human summary, or the SQL for a dry run.
--
-- Behavior:
--   - Absent index      -> CREATE.
--   - Present & identical -> NO CHANGE (unless "rebuild": true).
--   - Present & different  -> rebuild atomically via DROP_EXISTING = ON.
--
-- Convergence notes:
--   - The index is keyed by its NAME (explicit, or the derived default).
--   - Only catalog-visible attributes participate in convergence. The
--     build-time-only options -- "sort_in_tempdb" and "online" -- are NOT
--     stored by SQL Server, so they are applied only when the index is
--     actually created or rebuilt; they never, by themselves, trigger a
--     rebuild.
--   - "data_compression": "NONE" is the default and means "no compression,
--     do not specify it"; it does not participate in convergence. ROW and
--     PAGE are compared and applied on create/rebuild.
--   - "filter" is compared after stripping outer parentheses, brackets and
--     case (best-effort; write bracket-quoted identifiers in the filter to
--     match SQL Server's stored form exactly).
--   - "filegroup" and clustered <-> nonclustered changes cannot be done via
--     DROP_EXISTING, so a mismatch is refused rather than silently ignored.
--
-- Reserved error states:
--   50000  invalid @spec (missing table/columns, bad option, bad enum, ...)
--   50001  target table does not exist
--   50003  could not acquire app lock within timeout
--   50010  existing index cannot be converged (clustered/filegroup/constraint)
--   50011  table already has a clustered index
--   50020  caller transaction is not committable
-- =============================================
CREATE OR ALTER PROCEDURE $(SchemaName).create_index
    @spec nvarchar(max)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT OFF;

    ------------------------------------------------------------------
    -- 1. Parse @spec
    ------------------------------------------------------------------
    DECLARE
        @name       sysname,
        @table      nvarchar(1000),
        @unique     bit,
        @clustered  bit,
        @filter     nvarchar(max),
        @filegroup  sysname,
        @rebuild    bit,
        @dry_run    bit,
        @timeout    int;

    DECLARE
        @fillfactor      int,
        @pad_index       bit,
        @stats_norecompute bit,
        @sort_tempdb     bit,
        @ignore_dup_key  bit,
        @online          bit,
        @allow_row_locks bit,
        @allow_page_locks bit,
        @opt_seq_key     bit,
        @data_compression nvarchar(10);

    IF @spec IS NULL OR ISJSON(@spec) <> 1
        THROW 50000, N'create_index: invalid JSON specification.', 1;

    SELECT
        @name       = j.[name],
        @table      = j.[table],
        @unique     = ISNULL(j.[unique], 0),
        @clustered  = ISNULL(j.[clustered], 0),
        @filter     = j.[filter],
        @filegroup  = j.[filegroup],
        @rebuild    = ISNULL(TRY_CAST(JSON_VALUE(@spec, N'$.rebuild') AS bit), 0),
        @dry_run    = ISNULL(TRY_CAST(JSON_VALUE(@spec, N'$.dryRun')  AS bit), 0),
        @timeout    = ISNULL(TRY_CAST(JSON_VALUE(@spec, N'$.timeout') AS int), 10000)
    FROM OPENJSON(@spec)
    WITH
    (
        [name]      sysname        N'$.name',
        [table]     nvarchar(1000) N'$.table',
        [unique]    bit            N'$.unique',
        [clustered] bit            N'$.clustered',
        [filter]    nvarchar(max)  N'$.filter',
        [filegroup] sysname        N'$.filegroup'
    ) j;

    SELECT
        @fillfactor       = ISNULL(TRY_CAST(JSON_VALUE(@spec, N'$.options.fillfactor') AS int), 0),
        @pad_index        = ISNULL(TRY_CAST(JSON_VALUE(@spec, N'$.options.pad_index') AS bit), 0),
        @stats_norecompute= ISNULL(TRY_CAST(JSON_VALUE(@spec, N'$.options.statistics_norecompute') AS bit), 0),
        @sort_tempdb      = ISNULL(TRY_CAST(JSON_VALUE(@spec, N'$.options.sort_in_tempdb') AS bit), 0),
        @ignore_dup_key   = ISNULL(TRY_CAST(JSON_VALUE(@spec, N'$.options.ignore_dup_key') AS bit), 0),
        @online           = ISNULL(TRY_CAST(JSON_VALUE(@spec, N'$.options.online') AS bit), 0),
        @allow_row_locks  = ISNULL(TRY_CAST(JSON_VALUE(@spec, N'$.options.allow_row_locks') AS bit), 1),
        @allow_page_locks = ISNULL(TRY_CAST(JSON_VALUE(@spec, N'$.options.allow_page_locks') AS bit), 1),
        @opt_seq_key      = ISNULL(TRY_CAST(JSON_VALUE(@spec, N'$.options.optimize_for_sequential_key') AS bit), 0),
        @data_compression = ISNULL(JSON_VALUE(@spec, N'$.options.data_compression'), N'NONE');

    IF @table IS NULL OR $(SchemaName).is_empty(@table) = 1
        THROW 50000, N'create_index: "table" is required.', 1;

    IF NOT EXISTS (SELECT 1 FROM OPENJSON(@spec, N'$.columns'))
        THROW 50000, N'create_index: "columns" must be a non-empty array.', 1;

    ------------------------------------------------------------------
    -- 2. Validate option values
    ------------------------------------------------------------------
    IF UPPER(@data_compression) NOT IN (N'NONE', N'ROW', N'PAGE')
        THROW 50000, N'create_index: "options.data_compression" must be NONE, ROW, or PAGE.', 1;

    IF @fillfactor <> 0 AND (@fillfactor < 1 OR @fillfactor > 100)
        THROW 50000, N'create_index: "options.fillfactor" must be between 1 and 100, or 0 for the server default.', 1;

    IF @ignore_dup_key = 1 AND @unique = 0
        THROW 50000, N'create_index: "options.ignore_dup_key" requires "unique": true.', 1;

    ------------------------------------------------------------------
    -- 3. Resolve table
    ------------------------------------------------------------------
    DECLARE @db sysname, @schema sysname, @tbl sysname, @table_id int;

    SELECT
        @table_id = p.[object_id],
        @db       = p.[db],
        @schema   = p.[schema],
        @tbl      = p.[table]
    FROM $(SchemaName).parse_table_name(@table) p;

    IF @db IS NULL SET @db = DB_NAME();
    IF @schema IS NULL SET @schema = N'dbo';

    IF @table_id IS NULL
        THROW 50001, N'create_index: target table does not exist.', 1;

    DECLARE @full_table nvarchar(1000) = QUOTENAME(@schema) + N'.' + QUOTENAME(@tbl);

    ------------------------------------------------------------------
    -- 4. Parse and validate columns (key + include)
    ------------------------------------------------------------------
    DECLARE @key_cols TABLE (ord int, name sysname, is_desc bit);
    DECLARE @inc_cols TABLE (ord int, name sysname);

    INSERT @key_cols (ord, name, is_desc)
    SELECT
        ord     = CONVERT(int, k.[key]) + 1,
        name    = c.name,
        is_desc = b.is_desc
    FROM OPENJSON(@spec, N'$.columns') k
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
    INNER JOIN sys.columns c
        ON c.object_id = @table_id
       AND c.name = e.col;

    IF (SELECT COUNT(*) FROM @key_cols) <> (SELECT COUNT(*) FROM OPENJSON(@spec, N'$.columns'))
        THROW 50000, N'create_index: one or more key columns do not exist on the table.', 1;

    IF (SELECT COUNT(*) FROM @key_cols) = 0
        THROW 50000, N'create_index: "columns" must be a non-empty array.', 1;

    IF EXISTS (SELECT 1 FROM @key_cols GROUP BY name HAVING COUNT(*) > 1)
        THROW 50000, N'create_index: a key column is listed more than once.', 1;

    IF JSON_QUERY(@spec, N'$.include') IS NOT NULL
    BEGIN
        INSERT @inc_cols (ord, name)
        SELECT
            ord  = CONVERT(int, k.[key]) + 1,
            name = c.name
        FROM OPENJSON(@spec, N'$.include') k
        CROSS APPLY (SELECT col = LTRIM(RTRIM(REPLACE(REPLACE(k.[value], N'[', N''), N']', N'')))) e
        INNER JOIN sys.columns c
            ON c.object_id = @table_id
           AND c.name = e.col;

        IF (SELECT COUNT(*) FROM @inc_cols) <> (SELECT COUNT(*) FROM OPENJSON(@spec, N'$.include'))
            THROW 50000, N'create_index: one or more include columns do not exist on the table.', 1;
    END;

    IF @clustered = 1 AND EXISTS (SELECT 1 FROM @inc_cols)
        THROW 50000, N'create_index: "include" cannot be used with a clustered index.', 1;

    IF EXISTS (SELECT 1 FROM @inc_cols ic JOIN @key_cols kc ON ic.name = kc.name)
        THROW 50000, N'create_index: a column cannot be both a key and an include column.', 1;

    ------------------------------------------------------------------
    -- 5. Build column lists + default name
    ------------------------------------------------------------------
    DECLARE @key_list nvarchar(max), @inc_list nvarchar(max);

    SELECT @key_list = STRING_AGG(
               QUOTENAME(name) + CASE WHEN is_desc = 1 THEN N' DESC' ELSE N'' END,
               N', ') WITHIN GROUP (ORDER BY ord)
    FROM @key_cols;

    SELECT @inc_list = STRING_AGG(QUOTENAME(name), N', ') WITHIN GROUP (ORDER BY ord)
    FROM @inc_cols;

    IF @name IS NULL
    BEGIN
        DECLARE @base nvarchar(500);

        SELECT @base = N'IX_' + @tbl + N'_' + STRING_AGG(name, N'X') WITHIN GROUP (ORDER BY ord)
        FROM @key_cols;

        IF LEN(@base) <= 128
            SET @name = @base;
        ELSE
            SET @name = LEFT(@base, 119) + N'_'
                      + RIGHT(CONVERT(varchar(64), HASHBYTES('SHA2_256', @base), 2), 8);
    END;

    ------------------------------------------------------------------
    -- 6. Build the WITH clause (only non-default options are emitted)
    ------------------------------------------------------------------
    DECLARE @with_base nvarchar(max) = N'';

    IF @fillfactor > 0
        SET @with_base += N'FILLFACTOR = ' + CONVERT(nvarchar(10), @fillfactor) + N', ';
    IF @pad_index = 1
        SET @with_base += N'PAD_INDEX = ON, ';
    IF @stats_norecompute = 1
        SET @with_base += N'STATISTICS_NORECOMPUTE = ON, ';
    IF @sort_tempdb = 1
        SET @with_base += N'SORT_IN_TEMPDB = ON, ';
    IF @ignore_dup_key = 1
        SET @with_base += N'IGNORE_DUP_KEY = ON, ';
    IF @online = 1
        SET @with_base += N'ONLINE = ON, ';
    IF @allow_row_locks = 0
        SET @with_base += N'ALLOW_ROW_LOCKS = OFF, ';
    IF @allow_page_locks = 0
        SET @with_base += N'ALLOW_PAGE_LOCKS = OFF, ';
    IF @opt_seq_key = 1
        SET @with_base += N'OPTIMIZE_FOR_SEQUENTIAL_KEY = ON, ';

    -- DATA_COMPRESSION is only emitted for ROW / PAGE. NONE is the default
    -- and means "no compression, do not specify it", so it is omitted.
    IF UPPER(@data_compression) IN (N'ROW', N'PAGE')
        SET @with_base += N'DATA_COMPRESSION = ' + UPPER(@data_compression) + N', ';

    IF @with_base <> N''
        SET @with_base = LEFT(@with_base, LEN(@with_base) - 2);

    DECLARE @head nvarchar(max) =
        N'CREATE '
        + CASE WHEN @unique = 1 THEN N'UNIQUE ' ELSE N'' END
        + CASE WHEN @clustered = 1 THEN N'CLUSTERED ' ELSE N'NONCLUSTERED ' END
        + N'INDEX ' + QUOTENAME(@name)
        + N' ON ' + @full_table
        + N' (' + @key_list + N')'
        + CASE WHEN @inc_list IS NOT NULL THEN N' INCLUDE (' + @inc_list + N')' ELSE N'' END
        + CASE WHEN @filter IS NOT NULL THEN N' WHERE ' + @filter ELSE N'' END;

    DECLARE @ddl nvarchar(max) =
        @head
        + CASE WHEN @with_base <> N'' THEN N' WITH (' + @with_base + N')' ELSE N'' END
        + CASE WHEN @filegroup IS NOT NULL THEN N' ON ' + QUOTENAME(@filegroup) ELSE N'' END + N';';

    DECLARE @ddl_rebuild nvarchar(max) =
        @head
        + N' WITH (' + CASE WHEN @with_base <> N'' THEN @with_base + N', ' ELSE N'' END + N'DROP_EXISTING = ON)'
        + CASE WHEN @filegroup IS NOT NULL THEN N' ON ' + QUOTENAME(@filegroup) ELSE N'' END + N';';

    ------------------------------------------------------------------
    -- 7. Applock + transaction
    ------------------------------------------------------------------
    DECLARE @lock_resource nvarchar(255) =
        N'create_index:' + QUOTENAME(@db) + N'.' + QUOTENAME(@schema) + N'.' + QUOTENAME(@tbl);

    DECLARE @lock_rc int,
            @started_transaction bit = 0,
            @savepoint_created bit = 0;

    BEGIN TRY
        IF @@TRANCOUNT = 0
        BEGIN
            BEGIN TRANSACTION;
            SET @started_transaction = 1;
        END
        ELSE
        BEGIN
            IF XACT_STATE() <> 1
                THROW 50020, N'create_index: the caller transaction is not committable.', 1;

            SAVE TRANSACTION create_index_savepoint;
            SET @savepoint_created = 1;
        END;

        EXEC @lock_rc = sp_getapplock
            @Resource    = @lock_resource,
            @LockMode    = N'Exclusive',
            @LockOwner   = N'Transaction',
            @LockTimeout = @timeout;

        IF @lock_rc < 0
            THROW 50003, N'create_index: could not acquire lock within timeout.', 1;

        ------------------------------------------------------------------
        -- 8. Read the existing index (if any) under the lock
        ------------------------------------------------------------------
        DECLARE @existing TABLE
        (
            [type]                         tinyint,
            is_unique                      bit,
            is_primary_key                 bit,
            is_unique_constraint           bit,
            is_disabled                    bit,
            has_filter                     bit,
            filter_definition              nvarchar(max),
            fill_factor                    tinyint,
            is_padded                      bit,
            ignore_dup_key                 bit,
            allow_row_locks                bit,
            allow_page_locks               bit,
            optimize_for_sequential_key    bit,
            no_recompute                   bit,
            data_space_name                sysname,
            data_compression               tinyint,
            key_columns                    nvarchar(max),
            include_columns                nvarchar(max)
        );

        INSERT @existing
        SELECT
            [type],
            is_unique,
            is_primary_key,
            is_unique_constraint,
            is_disabled,
            has_filter,
            filter_definition,
            fill_factor,
            is_padded,
            ignore_dup_key,
            allow_row_locks,
            allow_page_locks,
            optimize_for_sequential_key,
            no_recompute,
            data_space_name,
            data_compression,
            key_columns,
            include_columns
        FROM $(SchemaName).index_info(@table, NULL, @name);

        ------------------------------------------------------------------
        -- 9. CREATE path
        ------------------------------------------------------------------
        IF NOT EXISTS (SELECT 1 FROM @existing)
        BEGIN
            IF @clustered = 1
                AND EXISTS (SELECT 1 FROM sys.indexes
                            WHERE object_id = @table_id AND type = 1 AND is_hypothetical = 0)
                THROW 50011, N'create_index: the table already has a clustered index.', 1;

            IF @dry_run = 1
            BEGIN
                IF @started_transaction = 1
                    COMMIT TRANSACTION;

                SELECT status = N'DRY RUN', detail = @ddl;
                RETURN;
            END;

            EXEC sp_executesql @ddl;

            IF @started_transaction = 1
                COMMIT TRANSACTION;

            SELECT status = N'CREATED', detail = N'index created';
            RETURN;
        END;

        ------------------------------------------------------------------
        -- 10. Converge path
        ------------------------------------------------------------------
        DECLARE
            @ex_type          tinyint,
            @ex_is_unique     bit,
            @ex_is_pk         bit,
            @ex_is_uq         bit,
            @ex_is_disabled   bit,
            @ex_has_filter    bit,
            @ex_filter        nvarchar(max),
            @ex_fillfactor    tinyint,
            @ex_is_padded     bit,
            @ex_ignore_dup    bit,
            @ex_allow_row     bit,
            @ex_allow_page    bit,
            @ex_opt_seq       bit,
            @ex_norecompute   bit,
            @ex_space         sysname,
            @ex_compression   tinyint,
            @ex_keys          nvarchar(max),
            @ex_inc           nvarchar(max);

        SELECT
            @ex_type          = [type],
            @ex_is_unique     = is_unique,
            @ex_is_pk         = is_primary_key,
            @ex_is_uq         = is_unique_constraint,
            @ex_is_disabled   = is_disabled,
            @ex_has_filter    = has_filter,
            @ex_filter        = filter_definition,
            @ex_fillfactor    = fill_factor,
            @ex_is_padded     = is_padded,
            @ex_ignore_dup    = ignore_dup_key,
            @ex_allow_row     = allow_row_locks,
            @ex_allow_page    = allow_page_locks,
            @ex_opt_seq       = optimize_for_sequential_key,
            @ex_norecompute   = no_recompute,
            @ex_space         = data_space_name,
            @ex_compression   = data_compression,
            @ex_keys          = key_columns,
            @ex_inc           = include_columns
        FROM @existing;

        IF @ex_is_pk = 1 OR @ex_is_uq = 1
            THROW 50010, N'create_index: the name collides with a primary key or unique constraint.', 1;

        IF @ex_type NOT IN (1, 2)
            THROW 50010, N'create_index: the existing object is not a b-tree index.', 1;

        IF (@ex_type = 1 AND @clustered = 0) OR (@ex_type = 2 AND @clustered = 1)
            THROW 50010, N'create_index: cannot change an index between clustered and nonclustered; drop it manually first.', 1;

        IF @filegroup IS NOT NULL AND UPPER(@ex_space) <> UPPER(@filegroup)
            THROW 50010, N'create_index: the index is on a different filegroup; drop it manually before moving it.', 1;

        DECLARE @spec_compression tinyint =
            CASE UPPER(@data_compression)
                WHEN N'ROW'  THEN 1
                WHEN N'PAGE' THEN 2
                ELSE NULL
            END;

        DECLARE @diff bit = 0;

        IF LOWER(ISNULL(@ex_keys, N'')) <> LOWER(@key_list)
            OR LOWER(ISNULL(@ex_inc, N'')) <> LOWER(ISNULL(@inc_list, N''))
            OR @ex_is_unique <> @unique
            OR @ex_has_filter <> CASE WHEN @filter IS NULL THEN 0 ELSE 1 END
            OR $(SchemaName)._normalize_default(LOWER(REPLACE(REPLACE(ISNULL(@ex_filter, N''), N'[', N''), N']', N'')))
               <> $(SchemaName)._normalize_default(LOWER(REPLACE(REPLACE(ISNULL(@filter,  N''), N'[', N''), N']', N'')))
            OR (@fillfactor > 0 AND CASE WHEN @ex_fillfactor = 0 THEN 100 ELSE @ex_fillfactor END <> @fillfactor)
            OR @ex_is_padded <> @pad_index
            OR @ex_ignore_dup <> @ignore_dup_key
            OR @ex_allow_row <> @allow_row_locks
            OR @ex_allow_page <> @allow_page_locks
            OR @ex_opt_seq <> @opt_seq_key
            OR @ex_norecompute <> @stats_norecompute
            OR (@spec_compression IS NOT NULL AND (@ex_compression IS NULL OR @ex_compression <> @spec_compression))
            OR @ex_is_disabled = 1
        BEGIN
            SET @diff = 1;
        END;

        IF @rebuild = 0 AND @diff = 0
        BEGIN
            IF @started_transaction = 1
                COMMIT TRANSACTION;

            SELECT status = N'NO CHANGE', detail = N'index already matches spec';
            RETURN;
        END;

        IF @dry_run = 1
        BEGIN
            IF @started_transaction = 1
                COMMIT TRANSACTION;

            SELECT status = N'DRY RUN', detail = @ddl_rebuild;
            RETURN;
        END;

        EXEC sp_executesql @ddl_rebuild;

        IF @started_transaction = 1
            COMMIT TRANSACTION;

        SELECT
            status = N'ALTERED',
            detail = CASE WHEN @diff = 1 THEN N'index updated' ELSE N'index rebuilt' END;
    END TRY
    BEGIN CATCH
        IF @started_transaction = 1
        BEGIN
            IF XACT_STATE() <> 0
                ROLLBACK TRANSACTION;
        END
        ELSE IF @savepoint_created = 1 AND XACT_STATE() = 1
        BEGIN
            ROLLBACK TRANSACTION create_index_savepoint;
        END;

        THROW;
    END CATCH;
END;
GO
