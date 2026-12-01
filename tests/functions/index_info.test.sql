-- =============================================
-- Tests for $(SchemaName).index_info
-- =============================================

CREATE OR ALTER PROCEDURE dbo.index_info_setup
AS
BEGIN
    IF OBJECT_ID('dbo.__sstr_ixinfo_tbl', 'U') IS NOT NULL
        DROP TABLE dbo.__sstr_ixinfo_tbl;

    CREATE TABLE dbo.__sstr_ixinfo_tbl
    (
        Id    int          NOT NULL CONSTRAINT PK___sstr_ixinfo_tbl PRIMARY KEY,
        Code  nvarchar(50) NULL,
        Price int          NULL
    );

    CREATE UNIQUE NONCLUSTERED INDEX UX_ixinfo_code  ON dbo.__sstr_ixinfo_tbl (Code);
    CREATE NONCLUSTERED INDEX IX_ixinfo_price ON dbo.__sstr_ixinfo_tbl (Price DESC) INCLUDE (Code);
END
GO

CREATE OR ALTER PROCEDURE dbo.index_info_teardown
AS
BEGIN
    IF OBJECT_ID('dbo.__sstr_ixinfo_tbl', 'U') IS NOT NULL
        DROP TABLE dbo.__sstr_ixinfo_tbl;
END
GO

-- 1. Reports the key columns, including the DESC marker.
CREATE OR ALTER PROCEDURE sstr.index_info_should_report_key_columns
AS
BEGIN
    EXEC dbo.index_info_setup;

    DECLARE @keys nvarchar(max) =
        (SELECT key_columns FROM $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', NULL, N'IX_ixinfo_price'));
    EXEC Assert.MaxEquals @keys, N'[Price] DESC';

    EXEC dbo.index_info_teardown;
END
GO

-- 2. Reports INCLUDE columns.
CREATE OR ALTER PROCEDURE sstr.index_info_should_report_include_columns
AS
BEGIN
    EXEC dbo.index_info_setup;

    DECLARE @inc nvarchar(max) =
        (SELECT include_columns FROM $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', NULL, N'IX_ixinfo_price'));
    EXEC Assert.MaxEquals @inc, N'[Code]';

    EXEC dbo.index_info_teardown;
END
GO

-- 3. Reports the unique flag.
CREATE OR ALTER PROCEDURE sstr.index_info_should_report_unique_flag
AS
BEGIN
    EXEC dbo.index_info_setup;

    DECLARE @u bit = (SELECT is_unique FROM $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', NULL, N'UX_ixinfo_code'));
    EXEC Assert.Equals @u, 1;

    DECLARE @nu bit = (SELECT is_unique FROM $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', NULL, N'IX_ixinfo_price'));
    EXEC Assert.Equals @nu, 0;

    EXEC dbo.index_info_teardown;
END
GO

-- 4. Reports the primary-key backing index.
CREATE OR ALTER PROCEDURE sstr.index_info_should_report_primary_key
AS
BEGIN
    EXEC dbo.index_info_setup;

    DECLARE @is_pk bit =
        (SELECT is_primary_key FROM $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', NULL, N'PK___sstr_ixinfo_tbl'));
    EXEC Assert.Equals @is_pk, 1;

    DECLARE @type tinyint =
        (SELECT [type] FROM $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', NULL, N'PK___sstr_ixinfo_tbl'));
    EXEC Assert.Equals @type, 1;

    EXEC dbo.index_info_teardown;
END
GO

-- 5. Returns no rows for a missing index.
CREATE OR ALTER PROCEDURE sstr.index_info_should_return_empty_for_missing_index
AS
BEGIN
    EXEC dbo.index_info_setup;

    DECLARE @count int =
        (SELECT COUNT(*) FROM $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', NULL, N'IX_no_such'));
    EXEC Assert.Equals @count, 0;

    EXEC dbo.index_info_teardown;
END
GO

-- 6. Returns all indexes when no filter is given.
CREATE OR ALTER PROCEDURE sstr.index_info_should_return_all_indexes_when_no_filter
AS
BEGIN
    EXEC dbo.index_info_setup;

    DECLARE @count int =
        (SELECT COUNT(*) FROM $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', NULL, NULL));
    EXEC Assert.Equals @count, 3;   -- PK + UX + IX

    EXEC dbo.index_info_teardown;
END
GO

-- 7. Matches an index by its key columns.
CREATE OR ALTER PROCEDURE sstr.index_info_should_match_by_columns
AS
BEGIN
    EXEC dbo.index_info_setup;

    DECLARE @name sysname =
        (SELECT index_name FROM $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'["Code"]', NULL));
    EXEC Assert.Equals @name, N'UX_ixinfo_code';

    EXEC dbo.index_info_teardown;
END
GO

-- 8. Columns matching respects the DESC direction.
CREATE OR ALTER PROCEDURE sstr.index_info_should_respect_desc_direction
AS
BEGIN
    EXEC dbo.index_info_setup;

    DECLARE @name sysname =
        (SELECT index_name FROM $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'[{"name":"Price","sort":"desc"}]', NULL));
    EXEC Assert.Equals @name, N'IX_ixinfo_price';

    EXEC dbo.index_info_teardown;
END
GO

-- 9. Columns matching includes constraint-backed indexes.
CREATE OR ALTER PROCEDURE sstr.index_info_should_include_constraint_backed_by_columns
AS
BEGIN
    EXEC dbo.index_info_setup;

    DECLARE @is_pk bit =
        (SELECT is_primary_key FROM $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'["Id"]', NULL));
    EXEC Assert.Equals @is_pk, 1;

    EXEC dbo.index_info_teardown;
END
GO

-- 10. Returns no rows when no index matches the columns.
CREATE OR ALTER PROCEDURE sstr.index_info_should_return_empty_for_nonmatching_columns
AS
BEGIN
    EXEC dbo.index_info_setup;

    DECLARE @count int =
        (SELECT COUNT(*) FROM $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'["NoSuchColumn"]', NULL));
    EXEC Assert.Equals @count, 0;

    EXEC dbo.index_info_teardown;
END
GO

-- 11. Name + columns both apply.
CREATE OR ALTER PROCEDURE sstr.index_info_should_combine_name_and_columns
AS
BEGIN
    EXEC dbo.index_info_setup;

    DECLARE @match int =
        (SELECT COUNT(*) FROM $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'[{"name":"Price","sort":"desc"}]', N'IX_ixinfo_price'));
    EXEC Assert.Equals @match, 1;

    DECLARE @mismatch int =
        (SELECT COUNT(*) FROM $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'["Code"]', N'IX_ixinfo_price'));
    EXEC Assert.Equals @mismatch, 0;

    EXEC dbo.index_info_teardown;
END
GO
