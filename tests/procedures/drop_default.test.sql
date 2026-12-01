-- =============================================
-- Tests for $(SchemaName).drop_default
-- =============================================

CREATE OR ALTER PROCEDURE dbo.drop_default_setup
AS
BEGIN
    IF OBJECT_ID('dbo.__sstr_dd_tbl', 'U') IS NOT NULL
        DROP TABLE dbo.__sstr_dd_tbl;

    CREATE TABLE dbo.__sstr_dd_tbl
    (
        Id              int          NOT NULL,
        NoDefault       int          NULL,
        WithDefault     int          NOT NULL DEFAULT (0),
        WithNamedDefault int         NOT NULL CONSTRAINT DF___sstr_dd_named DEFAULT (7),
        WithStringDefault nvarchar(50) NOT NULL DEFAULT (N'hello')
    );
END
GO

CREATE OR ALTER PROCEDURE dbo.drop_default_teardown
AS
BEGIN
    IF OBJECT_ID('dbo.__sstr_dd_tbl', 'U') IS NOT NULL
        DROP TABLE dbo.__sstr_dd_tbl;
END
GO

-- 1. Drops an existing default.
CREATE OR ALTER PROCEDURE sstr.drop_default_should_drop_existing_default
AS
BEGIN
    EXEC dbo.drop_default_setup;

    EXEC $(SchemaName).drop_default @spec = N'{
        "name": "dbo.__sstr_dd_tbl.WithDefault"
    }';

    DECLARE @result bit = $(SchemaName).default_exists(N'dbo.__sstr_dd_tbl.WithDefault', NULL);
    EXEC Assert.Equals @result, 0;

    EXEC dbo.drop_default_teardown;
END
GO

-- 2. Drops a custom-named default.
CREATE OR ALTER PROCEDURE sstr.drop_default_should_drop_named_default
AS
BEGIN
    EXEC dbo.drop_default_setup;

    EXEC $(SchemaName).drop_default @spec = N'{
        "name": "dbo.__sstr_dd_tbl.WithNamedDefault"
    }';

    DECLARE @count int =
        (SELECT COUNT(*) FROM sys.default_constraints
         WHERE name = N'DF___sstr_dd_named'
           AND parent_object_id = OBJECT_ID('dbo.__sstr_dd_tbl'));

    EXEC Assert.Equals @count, 0;

    EXEC dbo.drop_default_teardown;
END
GO

-- 3. Drops a string default.
CREATE OR ALTER PROCEDURE sstr.drop_default_should_drop_string_default
AS
BEGIN
    EXEC dbo.drop_default_setup;

    EXEC $(SchemaName).drop_default @spec = N'{
        "name": "dbo.__sstr_dd_tbl.WithStringDefault"
    }';

    DECLARE @result bit = $(SchemaName).default_exists(N'dbo.__sstr_dd_tbl.WithStringDefault', NULL);
    EXEC Assert.Equals @result, 0;

    EXEC dbo.drop_default_teardown;
END
GO

-- 4. Idempotent: a column without a default is a silent no-op.
CREATE OR ALTER PROCEDURE sstr.drop_default_should_be_noop_when_no_default
AS
BEGIN
    EXEC dbo.drop_default_setup;

    EXEC $(SchemaName).drop_default @spec = N'{
        "name": "dbo.__sstr_dd_tbl.NoDefault"
    }';

    EXEC Assert.IsTrue 1;

    -- No exception was thrown; reaching here is the assertion.
    EXEC dbo.drop_default_teardown;
END
GO

-- 5. Idempotent: dropping twice is safe.
CREATE OR ALTER PROCEDURE sstr.drop_default_should_be_idempotent
AS
BEGIN
    EXEC dbo.drop_default_setup;

    EXEC $(SchemaName).drop_default @spec = N'{
        "name": "dbo.__sstr_dd_tbl.WithDefault"
    }';
    EXEC $(SchemaName).drop_default @spec = N'{
        "name": "dbo.__sstr_dd_tbl.WithDefault"
    }';

    DECLARE @result bit = $(SchemaName).default_exists(N'dbo.__sstr_dd_tbl.WithDefault', NULL);
    EXEC Assert.Equals @result, 0;

    EXEC dbo.drop_default_teardown;
END
GO

-- 6. Missing table -> silent no-op.
CREATE OR ALTER PROCEDURE sstr.drop_default_should_be_noop_for_missing_table
AS
BEGIN
    EXEC $(SchemaName).drop_default @spec = N'{
        "name": "dbo.__sstr_no_such_table.Col"
    }';

    EXEC Assert.IsTrue 1;
    -- No exception was thrown.
END
GO

-- 7. Missing column -> silent no-op.
CREATE OR ALTER PROCEDURE sstr.drop_default_should_be_noop_for_missing_column
AS
BEGIN
    EXEC dbo.drop_default_setup;

    EXEC $(SchemaName).drop_default @spec = N'{
        "name": "dbo.__sstr_dd_tbl.NoSuchColumn"
    }';

    EXEC Assert.IsTrue 1;
    -- No exception was thrown.
    EXEC dbo.drop_default_teardown;
END
GO

-- 8. Invalid JSON -> error.
CREATE OR ALTER PROCEDURE sstr.drop_default_should_error_for_invalid_json
AS
BEGIN
    DECLARE @caught bit = 0;
    BEGIN TRY
        EXEC $(SchemaName).drop_default @spec = N'not json';
    END TRY
    BEGIN CATCH
        SET @caught = 1;
    END CATCH
    EXEC Assert.Equals @caught, 1;
END
GO

-- 9. NULL name -> error.
CREATE OR ALTER PROCEDURE sstr.drop_default_should_error_for_null_name
AS
BEGIN
    DECLARE @caught bit = 0;
    BEGIN TRY
        EXEC $(SchemaName).drop_default @spec = N'{}';
    END TRY
    BEGIN CATCH
        SET @caught = 1;
    END CATCH
    EXEC Assert.Equals @caught, 1;
END
GO

-- 10. Empty name -> error.
CREATE OR ALTER PROCEDURE sstr.drop_default_should_error_for_empty_name
AS
BEGIN
    DECLARE @caught bit = 0;
    BEGIN TRY
        EXEC $(SchemaName).drop_default @spec = N'{ "name": "" }';
    END TRY
    BEGIN CATCH
        SET @caught = 1;
    END CATCH
    EXEC Assert.Equals @caught, 1;
END
GO

-- 11. Dry run returns SQL without dropping.
CREATE OR ALTER PROCEDURE sstr.drop_default_should_dry_run_without_dropping
AS
BEGIN
    EXEC dbo.drop_default_setup;

    EXEC $(SchemaName).drop_default @spec = N'{
        "name": "dbo.__sstr_dd_tbl.WithDefault",
        "dryRun": true
    }';

    DECLARE @still_there bit = $(SchemaName).default_exists(N'dbo.__sstr_dd_tbl.WithDefault', NULL);
    EXEC Assert.Equals @still_there, 1;

    EXEC dbo.drop_default_teardown;
END
GO
