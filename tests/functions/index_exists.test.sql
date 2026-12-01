-- =============================================
-- Tests for $(SchemaName).index_exists
-- =============================================

CREATE OR ALTER PROCEDURE dbo.index_exists_setup
AS
BEGIN
    IF OBJECT_ID('dbo.__sstr_ixex_tbl', 'U') IS NOT NULL
        DROP TABLE dbo.__sstr_ixex_tbl;

    CREATE TABLE dbo.__sstr_ixex_tbl
    (
        Id    int          NOT NULL,
        Code  nvarchar(50) NULL,
        Price int          NULL
    );

    CREATE UNIQUE NONCLUSTERED INDEX UX_ixex_code ON dbo.__sstr_ixex_tbl (Code);
END
GO

CREATE OR ALTER PROCEDURE dbo.index_exists_teardown
AS
BEGIN
    IF OBJECT_ID('dbo.__sstr_ixex_tbl', 'U') IS NOT NULL
        DROP TABLE dbo.__sstr_ixex_tbl;
END
GO

-- 1. Returns 1 for an existing index.
CREATE OR ALTER PROCEDURE sstr.index_exists_should_return_1_for_existing_index
AS
BEGIN
    EXEC dbo.index_exists_setup;

    DECLARE @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'UX_ixex_code');
    EXEC Assert.Equals @result, 1;

    EXEC dbo.index_exists_teardown;
END
GO

-- 2. Returns 0 for a missing index.
CREATE OR ALTER PROCEDURE sstr.index_exists_should_return_0_for_missing_index
AS
BEGIN
    EXEC dbo.index_exists_setup;

    DECLARE @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'IX_no_such');
    EXEC Assert.Equals @result, 0;

    EXEC dbo.index_exists_teardown;
END
GO

-- 3. Returns 0 for a missing table.
CREATE OR ALTER PROCEDURE sstr.index_exists_should_return_0_for_missing_table
AS
BEGIN
    DECLARE @result bit = $(SchemaName).index_exists(N'dbo.__sstr_no_table', N'UX_ixex_code');
    EXEC Assert.Equals @result, 0;
END
GO

-- 4. Returns 0 for a NULL table.
CREATE OR ALTER PROCEDURE sstr.index_exists_should_return_0_for_null_table
AS
BEGIN
    DECLARE @result bit = $(SchemaName).index_exists(NULL, N'UX_ixex_code');
    EXEC Assert.Equals @result, 0;
END
GO

-- 5. Returns 0 for a NULL index name.
CREATE OR ALTER PROCEDURE sstr.index_exists_should_return_0_for_null_index_name
AS
BEGIN
    EXEC dbo.index_exists_setup;

    DECLARE @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', NULL);
    EXEC Assert.Equals @result, 0;

    EXEC dbo.index_exists_teardown;
END
GO

-- 6. Returns 0 for an empty table.
CREATE OR ALTER PROCEDURE sstr.index_exists_should_return_0_for_empty_table
AS
BEGIN
    DECLARE @result bit = $(SchemaName).index_exists(N'', N'UX_ixex_code');
    EXEC Assert.Equals @result, 0;
END
GO
