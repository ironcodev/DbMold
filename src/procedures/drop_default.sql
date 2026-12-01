-- =============================================
-- $(SchemaName).drop_default
-- =============================================
-- Drops the DEFAULT constraint on a column from a JSON specification.
-- Idempotent: a missing column, table, or default is a silent no-op.
--
-- Input (@spec nvarchar(max)):
--   {
--     "name":    "sales.Products.Price",   -- required, full column reference
--     "dryRun":  false,                     -- optional, default false
--     "timeout": 10000                      -- optional, lock timeout ms
--   }
--
--   "name" accepts 'Table.Column', 'Schema.Table.Column',
--   'Db.Schema.Table.Column', or '[sales].[My.Table].[My.Column]'.
--
-- Result: one row (status, detail).
--   status  'DROPPED' | 'NO CHANGE' | 'DRY RUN'
--   detail  human summary, or the SQL for a dry run.
--
-- Behavior:
--   - A missing table or column is a silent no-op ('NO CHANGE').
--   - A column without a default constraint is a silent no-op ('NO CHANGE').
--   - When a default constraint exists, it is dropped.
--   - Owns a transaction and an application lock on the table.
-- =============================================
CREATE OR ALTER PROCEDURE $(SchemaName).drop_default
    @spec nvarchar(max)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT OFF;

    DECLARE
        @column_ref nvarchar(1035),
        @dry_run bit = 0,
        @timeout int = 10000;

    IF @spec IS NULL OR ISJSON(@spec) <> 1
        THROW 50000, N'drop_default: invalid JSON specification.', 1;

    SELECT
        @column_ref = j.[name],
        @dry_run = ISNULL(TRY_CAST(JSON_VALUE(@spec, N'$.dryRun') AS bit), 0),
        @timeout = ISNULL(TRY_CAST(JSON_VALUE(@spec, N'$.timeout') AS int), 10000)
    FROM OPENJSON(@spec)
    WITH
    (
        [name] nvarchar(1035) N'$.name'
    ) j;

    IF @column_ref IS NULL OR $(SchemaName).is_empty(@column_ref) = 1
        THROW 50000, N'drop_default: "name" is required.', 1;

    DECLARE
        @db sysname,
        @schema sysname,
        @table sysname,
        @col sysname,
        @table_id int;

    SELECT
        @table_id = p.[object_id],
        @db = p.[db],
        @schema = p.[schema],
        @table = p.[table],
        @col = p.[column]
    FROM $(SchemaName).parse_column_name(@column_ref) p;

    IF @col IS NULL OR @schema IS NULL OR @table IS NULL
        THROW 50000, N'drop_default: invalid column reference.', 1;

    IF @db <> DB_NAME()
        THROW 50000, N'drop_default: cross-database column references are not supported.', 1;

    -- Missing table (hence missing column): silent no-op.
    IF @table_id IS NULL
    BEGIN
        SELECT status = N'NO CHANGE', detail = N'default does not exist';
        RETURN;
    END;

    DECLARE @column_id int;

    SELECT @column_id = [column_id]
    FROM sys.columns
    WHERE [object_id] = @table_id
        AND [name] = @col;

    -- Missing column: silent no-op.
    IF @column_id IS NULL
    BEGIN
        SELECT status = N'NO CHANGE', detail = N'default does not exist';
        RETURN;
    END;

    DECLARE
        @full_table nvarchar(1000) = QUOTENAME(@schema) + N'.' + QUOTENAME(@table),
        @lock_resource nvarchar(255) =
            N'drop_default:' + QUOTENAME(@db) + N'.' + QUOTENAME(@schema) + N'.' + QUOTENAME(@table),
        @lock_rc int,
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
                THROW 50020, N'drop_default: the caller transaction is not committable.', 1;

            SAVE TRANSACTION drop_default_savepoint;
            SET @savepoint_created = 1;
        END;

        EXEC @lock_rc = sp_getapplock
            @Resource    = @lock_resource,
            @LockMode    = N'Exclusive',
            @LockOwner   = N'Transaction',
            @LockTimeout = @timeout;

        IF @lock_rc < 0
            THROW 50003, N'drop_default: could not acquire lock within timeout.', 1;

        -- Re-read the default under the lock, in case a concurrent call
        -- removed it while this one was waiting.
        DECLARE @default_name sysname;

        SELECT @default_name = dc.[name]
        FROM sys.default_constraints dc
        WHERE dc.parent_object_id = @table_id
            AND dc.parent_column_id = @column_id;

        -- Column has no default: silent no-op.
        IF @default_name IS NULL
        BEGIN
            IF @started_transaction = 1
                COMMIT TRANSACTION;

            SELECT status = N'NO CHANGE', detail = N'default does not exist';
            RETURN;
        END;

        DECLARE @sql nvarchar(max) =
            N'ALTER TABLE ' + @full_table
          + N' DROP CONSTRAINT ' + QUOTENAME(@default_name) + N';';

        IF @dry_run = 1
        BEGIN
            IF @started_transaction = 1
                COMMIT TRANSACTION;

            SELECT status = N'DRY RUN', detail = @sql;
            RETURN;
        END;

        EXEC sp_executesql @sql;

        IF @started_transaction = 1
            COMMIT TRANSACTION;

        SELECT status = N'DROPPED', detail = N'default dropped';
    END TRY
    BEGIN CATCH
        IF @started_transaction = 1
        BEGIN
            IF XACT_STATE() <> 0
                ROLLBACK TRANSACTION;
        END
        ELSE IF @savepoint_created = 1 AND XACT_STATE() = 1
        BEGIN
            ROLLBACK TRANSACTION drop_default_savepoint;
        END;

        THROW;
    END CATCH;
END;
GO
