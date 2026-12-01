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

    CREATE UNIQUE NONCLUSTERED INDEX UX_ixex_code  ON dbo.__sstr_ixex_tbl (Code);
    CREATE NONCLUSTERED INDEX IX_ixex_price ON dbo.__sstr_ixex_tbl (Price DESC);
END
GO

CREATE OR ALTER PROCEDURE dbo.index_exists_teardown
AS
BEGIN
    IF OBJECT_ID('dbo.__sstr_ixex_tbl', 'U') IS NOT NULL
        DROP TABLE dbo.__sstr_ixex_tbl;
END
GO

-- 1. Returns 1 for an existing index (by name).
CREATE OR ALTER PROCEDURE sstr.index_exists_should_return_1_for_existing_index
AS
BEGIN
    EXEC dbo.index_exists_setup;

    DECLARE @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', NULL, N'UX_ixex_code');
    EXEC Assert.Equals @result, 1;

    EXEC dbo.index_exists_teardown;
END
GO

-- 2. Returns 0 for a missing index (by name).
CREATE OR ALTER PROCEDURE sstr.index_exists_should_return_0_for_missing_index
AS
BEGIN
    EXEC dbo.index_exists_setup;

    DECLARE @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', NULL, N'IX_no_such');
    EXEC Assert.Equals @result, 0;

    EXEC dbo.index_exists_teardown;
END
GO

-- 3. Returns 0 for a missing table.
CREATE OR ALTER PROCEDURE sstr.index_exists_should_return_0_for_missing_table
AS
BEGIN
    DECLARE @result bit = $(SchemaName).index_exists(N'dbo.__sstr_no_table', NULL, N'UX_ixex_code');
    EXEC Assert.Equals @result, 0;
END
GO

-- 4. Returns 0 for a NULL table.
CREATE OR ALTER PROCEDURE sstr.index_exists_should_return_0_for_null_table
AS
BEGIN
    DECLARE @result bit = $(SchemaName).index_exists(NULL, NULL, N'UX_ixex_code');
    EXEC Assert.Equals @result, 0;
END
GO

-- 5. Returns 0 for an empty table.
CREATE OR ALTER PROCEDURE sstr.index_exists_should_return_0_for_empty_table
AS
BEGIN
    DECLARE @result bit = $(SchemaName).index_exists(N'', NULL, N'UX_ixex_code');
    EXEC Assert.Equals @result, 0;
END
GO

-- 6. Returns 1 for an index matching the given columns.
CREATE OR ALTER PROCEDURE sstr.index_exists_should_match_by_columns
AS
BEGIN
    EXEC dbo.index_exists_setup;

    DECLARE @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'["Code"]', NULL);
    EXEC Assert.Equals @result, 1;

    EXEC dbo.index_exists_teardown;
END
GO

-- 7. Returns 0 when no index matches the given columns.
CREATE OR ALTER PROCEDURE sstr.index_exists_should_return_0_for_nonmatching_columns
AS
BEGIN
    EXEC dbo.index_exists_setup;

    DECLARE @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'["Id"]', NULL);
    EXEC Assert.Equals @result, 0;

    EXEC dbo.index_exists_teardown;
END
GO

-- 8. Columns matching respects the DESC direction.
CREATE OR ALTER PROCEDURE sstr.index_exists_should_respect_desc_direction
AS
BEGIN
    EXEC dbo.index_exists_setup;

    DECLARE @desc bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'[{"name":"Price","sort":"desc"}]', NULL);
    EXEC Assert.Equals @desc, 1;

    DECLARE @asc bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'["Price"]', NULL);
    EXEC Assert.Equals @asc, 0;

    EXEC dbo.index_exists_teardown;
END
GO

-- 9. No filters -> 1 when the table has at least one index.
CREATE OR ALTER PROCEDURE sstr.index_exists_should_return_1_when_table_has_any_index
AS
BEGIN
    EXEC dbo.index_exists_setup;

    DECLARE @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', NULL, NULL);
    EXEC Assert.Equals @result, 1;

    EXEC dbo.index_exists_teardown;
END
GO

-- 10. Name + columns both match the same index -> 1.
CREATE OR ALTER PROCEDURE sstr.index_exists_should_combine_name_and_columns
AS
BEGIN
    EXEC dbo.index_exists_setup;

    DECLARE @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'["Code"]', N'UX_ixex_code');
    EXEC Assert.Equals @result, 1;

    EXEC dbo.index_exists_teardown;
END
GO

-- 11. Name + columns disagree -> 0.
CREATE OR ALTER PROCEDURE sstr.index_exists_should_return_0_when_filters_disagree
AS
BEGIN
    EXEC dbo.index_exists_setup;

    DECLARE @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'[{"name":"Price","sort":"desc"}]', N'UX_ixex_code');
    EXEC Assert.Equals @result, 0;

    EXEC dbo.index_exists_teardown;
END
GO

-- 12. Recognizes an object-form column with an explicit ascending sort.
CREATE OR ALTER PROCEDURE sstr.index_exists_should_recognize_explicit_asc
AS
BEGIN
    EXEC dbo.index_exists_setup;

    -- UX_ixex_code is ascending on Code.
    DECLARE @code bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'[{"name":"Code","sort":"asc"}]', NULL);
    EXEC Assert.Equals @code, 1;

    -- IX_ixex_price is descending on Price, so ascending Price must not match it.
    DECLARE @price bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'[{"name":"Price","sort":"asc"}]', NULL);
    EXEC Assert.Equals @price, 0;

    EXEC dbo.index_exists_teardown;
END
GO
