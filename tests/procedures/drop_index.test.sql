-- =============================================
-- Tests for $(SchemaName).drop_index
-- =============================================

CREATE OR ALTER PROCEDURE dbo.drop_index_setup
AS
BEGIN
    IF OBJECT_ID('dbo.__sstr_di_tbl2', 'U') IS NOT NULL
        DROP TABLE dbo.__sstr_di_tbl2;
    IF OBJECT_ID('dbo.__sstr_di_tbl1', 'U') IS NOT NULL
        DROP TABLE dbo.__sstr_di_tbl1;

    CREATE TABLE dbo.__sstr_di_tbl1
    (
        Id    int          NOT NULL CONSTRAINT PK___sstr_di_tbl1 PRIMARY KEY,
        Code  nvarchar(50) NULL,
        Price int          NULL
    );

    CREATE UNIQUE NONCLUSTERED INDEX UX_di_code  ON dbo.__sstr_di_tbl1 (Code);
    CREATE NONCLUSTERED INDEX IX_di_price ON dbo.__sstr_di_tbl1 (Price DESC);
    CREATE NONCLUSTERED INDEX IX_dup       ON dbo.__sstr_di_tbl1 (Price);

    CREATE TABLE dbo.__sstr_di_tbl2
    (
        Id    int          NOT NULL,
        Code  nvarchar(50) NULL
    );

    CREATE NONCLUSTERED INDEX IX_dup ON dbo.__sstr_di_tbl2 (Code);
END
GO

CREATE OR ALTER PROCEDURE dbo.drop_index_teardown
AS
BEGIN
    IF OBJECT_ID('dbo.__sstr_di_tbl2', 'U') IS NOT NULL
        DROP TABLE dbo.__sstr_di_tbl2;
    IF OBJECT_ID('dbo.__sstr_di_tbl1', 'U') IS NOT NULL
        DROP TABLE dbo.__sstr_di_tbl1;
END
GO

-- 1. Drops by name + table.
CREATE OR ALTER PROCEDURE sstr.drop_index_should_drop_by_name_and_table
AS
BEGIN
    EXEC dbo.drop_index_setup;

    EXEC $(SchemaName).drop_index @spec = N'{
        "name": "IX_di_price",
        "table": "dbo.__sstr_di_tbl1"
    }';

    DECLARE @gone bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', NULL, N'IX_di_price');
    EXEC Assert.Equals @gone, 0;

    DECLARE @kept bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', NULL, N'UX_di_code');
    EXEC Assert.Equals @kept, 1;

    EXEC dbo.drop_index_teardown;
END
GO

-- 2. Drops by name only when the name is unique.
CREATE OR ALTER PROCEDURE sstr.drop_index_should_drop_by_name_only_when_unique
AS
BEGIN
    EXEC dbo.drop_index_setup;

    EXEC $(SchemaName).drop_index @spec = N'{ "name": "UX_di_code" }';

    DECLARE @gone bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', NULL, N'UX_di_code');
    EXEC Assert.Equals @gone, 0;

    EXEC dbo.drop_index_teardown;
END
GO

-- 3. Name only + multiple matches -> error.
CREATE OR ALTER PROCEDURE sstr.drop_index_should_error_when_name_only_is_ambiguous
AS
BEGIN
    EXEC dbo.drop_index_setup;

    DECLARE @caught bit = 0;
    BEGIN TRY
        EXEC $(SchemaName).drop_index @spec = N'{ "name": "IX_dup" }';
    END TRY
    BEGIN CATCH
        SET @caught = 1;
    END CATCH
    EXEC Assert.Equals @caught, 1;

    EXEC dbo.drop_index_teardown;
END
GO

-- 4. Name + table disambiguates a shared name.
CREATE OR ALTER PROCEDURE sstr.drop_index_should_disambiguate_with_table
AS
BEGIN
    EXEC dbo.drop_index_setup;

    EXEC $(SchemaName).drop_index @spec = N'{
        "name": "IX_dup",
        "table": "dbo.__sstr_di_tbl2"
    }';

    DECLARE @dropped bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl2', NULL, N'IX_dup');
    EXEC Assert.Equals @dropped, 0;

    DECLARE @kept bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', NULL, N'IX_dup');
    EXEC Assert.Equals @kept, 1;

    EXEC dbo.drop_index_teardown;
END
GO

-- 5. Name + table when the index is missing -> silent no-op.
CREATE OR ALTER PROCEDURE sstr.drop_index_should_be_noop_when_index_missing
AS
BEGIN
    EXEC dbo.drop_index_setup;

    EXEC $(SchemaName).drop_index @spec = N'{
        "name": "IX_no_such",
        "table": "dbo.__sstr_di_tbl1"
    }';

    -- Reaching here proves no error was thrown.
    DECLARE @kept bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', NULL, N'UX_di_code');
    EXEC Assert.Equals @kept, 1;

    EXEC dbo.drop_index_teardown;
END
GO

-- 6. Name only when the name is missing -> silent no-op.
CREATE OR ALTER PROCEDURE sstr.drop_index_should_be_noop_when_name_missing
AS
BEGIN
    EXEC dbo.drop_index_setup;

    EXEC $(SchemaName).drop_index @spec = N'{ "name": "IX_no_such" }';

    DECLARE @kept bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', NULL, N'UX_di_code');
    EXEC Assert.Equals @kept, 1;

    EXEC dbo.drop_index_teardown;
END
GO

-- 7. Drops by table + columns.
CREATE OR ALTER PROCEDURE sstr.drop_index_should_drop_by_columns
AS
BEGIN
    EXEC dbo.drop_index_setup;

    EXEC $(SchemaName).drop_index @spec = N'{
        "table": "dbo.__sstr_di_tbl1",
        "columns": [ { "name": "Price", "sort": "desc" } ]
    }';

    DECLARE @gone bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', NULL, N'IX_di_price');
    EXEC Assert.Equals @gone, 0;

    DECLARE @kept bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', NULL, N'IX_dup');
    EXEC Assert.Equals @kept, 1;

    EXEC dbo.drop_index_teardown;
END
GO

-- 8. Columns with no matching index -> silent no-op.
CREATE OR ALTER PROCEDURE sstr.drop_index_should_be_noop_when_columns_do_not_match
AS
BEGIN
    EXEC dbo.drop_index_setup;

    EXEC $(SchemaName).drop_index @spec = N'{
        "table": "dbo.__sstr_di_tbl1",
        "columns": [ "NoSuchColumn" ]
    }';

    DECLARE @kept bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', NULL, N'UX_di_code');
    EXEC Assert.Equals @kept, 1;

    EXEC dbo.drop_index_teardown;
END
GO

-- 9. Refuses to drop a primary-key backing index.
CREATE OR ALTER PROCEDURE sstr.drop_index_should_refuse_primary_key
AS
BEGIN
    EXEC dbo.drop_index_setup;

    DECLARE @caught bit = 0;
    BEGIN TRY
        EXEC $(SchemaName).drop_index @spec = N'{
            "name": "PK___sstr_di_tbl1",
            "table": "dbo.__sstr_di_tbl1"
        }';
    END TRY
    BEGIN CATCH
        SET @caught = 1;
    END CATCH
    EXEC Assert.Equals @caught, 1;

    EXEC dbo.drop_index_teardown;
END
GO

-- 10. Neither name nor columns -> error.
CREATE OR ALTER PROCEDURE sstr.drop_index_should_error_when_neither_name_nor_columns
AS
BEGIN
    DECLARE @caught bit = 0;
    BEGIN TRY
        EXEC $(SchemaName).drop_index @spec = N'{}';
    END TRY
    BEGIN CATCH
        SET @caught = 1;
    END CATCH
    EXEC Assert.Equals @caught, 1;
END
GO

-- 11. Columns without table -> error.
CREATE OR ALTER PROCEDURE sstr.drop_index_should_error_when_columns_without_table
AS
BEGIN
    DECLARE @caught bit = 0;
    BEGIN TRY
        EXEC $(SchemaName).drop_index @spec = N'{ "columns": [ "Code" ] }';
    END TRY
    BEGIN CATCH
        SET @caught = 1;
    END CATCH
    EXEC Assert.Equals @caught, 1;
END
GO

-- 12. Name and columns together -> error.
CREATE OR ALTER PROCEDURE sstr.drop_index_should_error_when_name_and_columns
AS
BEGIN
    DECLARE @caught bit = 0;
    BEGIN TRY
        EXEC $(SchemaName).drop_index @spec = N'{
            "name": "IX_di_price",
            "table": "dbo.__sstr_di_tbl1",
            "columns": [ "Price" ]
        }';
    END TRY
    BEGIN CATCH
        SET @caught = 1;
    END CATCH
    EXEC Assert.Equals @caught, 1;
END
GO

-- 13. Dry run does not drop.
CREATE OR ALTER PROCEDURE sstr.drop_index_should_dry_run_without_dropping
AS
BEGIN
    EXEC dbo.drop_index_setup;

    EXEC $(SchemaName).drop_index @spec = N'{
        "name": "UX_di_code",
        "table": "dbo.__sstr_di_tbl1",
        "dryRun": true
    }';

    DECLARE @still_there bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', NULL, N'UX_di_code');
    EXEC Assert.Equals @still_there, 1;

    EXEC dbo.drop_index_teardown;
END
GO

-- 14. forceDrop: true drops a primary key.
CREATE OR ALTER PROCEDURE sstr.drop_index_should_force_drop_primary_key
AS
BEGIN
    EXEC dbo.drop_index_setup;

    EXEC $(SchemaName).drop_index @spec = N'{
        "name": "PK___sstr_di_tbl1",
        "table": "dbo.__sstr_di_tbl1",
        "forceDrop": true
    }';

    DECLARE @gone bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', NULL, N'PK___sstr_di_tbl1');
    EXEC Assert.Equals @gone, 0;

    EXEC dbo.drop_index_teardown;
END
GO

-- 15. forceDrop: true drops a unique constraint.
CREATE OR ALTER PROCEDURE sstr.drop_index_should_force_drop_unique_constraint
AS
BEGIN
    EXEC dbo.drop_index_setup;

    ALTER TABLE dbo.__sstr_di_tbl1 ADD CONSTRAINT UQ___sstr_di_tbl1_Price UNIQUE (Price);

    EXEC $(SchemaName).drop_index @spec = N'{
        "name": "UQ___sstr_di_tbl1_Price",
        "table": "dbo.__sstr_di_tbl1",
        "forceDrop": true
    }';

    DECLARE @gone bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', NULL, N'UQ___sstr_di_tbl1_Price');
    EXEC Assert.Equals @gone, 0;

    EXEC dbo.drop_index_teardown;
END
GO

-- 16. Columns matching a PK with forceDrop: false -> refused.
CREATE OR ALTER PROCEDURE sstr.drop_index_should_refuse_pk_by_columns
AS
BEGIN
    EXEC dbo.drop_index_setup;

    DECLARE @caught bit = 0;
    BEGIN TRY
        EXEC $(SchemaName).drop_index @spec = N'{
            "table": "dbo.__sstr_di_tbl1",
            "columns": [ "Id" ]
        }';
    END TRY
    BEGIN CATCH
        SET @caught = 1;
    END CATCH
    EXEC Assert.Equals @caught, 1;

    EXEC dbo.drop_index_teardown;
END
GO

-- 17. Columns matching a PK with forceDrop: true -> dropped.
CREATE OR ALTER PROCEDURE sstr.drop_index_should_force_drop_pk_by_columns
AS
BEGIN
    EXEC dbo.drop_index_setup;

    EXEC $(SchemaName).drop_index @spec = N'{
        "table": "dbo.__sstr_di_tbl1",
        "columns": [ "Id" ],
        "forceDrop": true
    }';

    DECLARE @gone bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', NULL, N'PK___sstr_di_tbl1');
    EXEC Assert.Equals @gone, 0;

    EXEC dbo.drop_index_teardown;
END
GO

-- 18. Columns matching both a PK and a plain index -> ambiguous error.
CREATE OR ALTER PROCEDURE sstr.drop_index_should_error_when_columns_match_multiple
AS
BEGIN
    EXEC dbo.drop_index_setup;

    CREATE NONCLUSTERED INDEX IX_di_id ON dbo.__sstr_di_tbl1 (Id);

    DECLARE @caught bit = 0;
    BEGIN TRY
        EXEC $(SchemaName).drop_index @spec = N'{
            "table": "dbo.__sstr_di_tbl1",
            "columns": [ "Id" ]
        }';
    END TRY
    BEGIN CATCH
        SET @caught = 1;
    END CATCH
    EXEC Assert.Equals @caught, 1;

    EXEC dbo.drop_index_teardown;
END
GO

-- 19. Invalid sort order -> error.
CREATE OR ALTER PROCEDURE sstr.drop_index_should_error_for_invalid_sort
AS
BEGIN
    EXEC dbo.drop_index_setup;

    DECLARE @caught bit = 0;
    BEGIN TRY
        EXEC $(SchemaName).drop_index @spec = N'{
            "table": "dbo.__sstr_di_tbl1",
            "columns": [ { "name": "Price", "sort": "bogus" } ]
        }';
    END TRY
    BEGIN CATCH
        SET @caught = 1;
    END CATCH
    EXEC Assert.Equals @caught, 1;

    EXEC dbo.drop_index_teardown;
END
GO
