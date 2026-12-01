-- =============================================
-- Tests for $(SchemaName)._index_column_info
-- =============================================

-- 1. Plain name -> ascending.
CREATE OR ALTER PROCEDURE sstr._index_column_info_should_parse_plain_name
AS
BEGIN
    DECLARE @name sysname, @sort nvarchar(20), @valid bit;
    SELECT @name = [name], @sort = sort_order, @valid = sort_order_valid
    FROM $(SchemaName)._index_column_info(N'Code');

    EXEC Assert.Equals @name, N'Code';
    EXEC Assert.Equals @sort, N'ASC';
    EXEC Assert.Equals @valid, 1;
END
GO

-- 2. Bracketed name -> brackets stripped.
CREATE OR ALTER PROCEDURE sstr._index_column_info_should_strip_brackets
AS
BEGIN
    DECLARE @name sysname, @sort nvarchar(20), @valid bit;
    SELECT @name = [name], @sort = sort_order, @valid = sort_order_valid
    FROM $(SchemaName)._index_column_info(N'[Code]');

    EXEC Assert.Equals @name, N'Code';
    EXEC Assert.Equals @sort, N'ASC';
    EXEC Assert.Equals @valid, 1;
END
GO

-- 3. Object form with descending sort.
CREATE OR ALTER PROCEDURE sstr._index_column_info_should_parse_desc_object
AS
BEGIN
    DECLARE @name sysname, @sort nvarchar(20), @valid bit;
    SELECT @name = [name], @sort = sort_order, @valid = sort_order_valid
    FROM $(SchemaName)._index_column_info(N'{"name":"Price","sort":"desc"}');

    EXEC Assert.Equals @name, N'Price';
    EXEC Assert.Equals @sort, N'DESC';
    EXEC Assert.Equals @valid, 1;
END
GO

-- 4. Sort is case-insensitive.
CREATE OR ALTER PROCEDURE sstr._index_column_info_should_normalize_sort_case
AS
BEGIN
    DECLARE @sort nvarchar(20), @valid bit;
    SELECT @sort = sort_order, @valid = sort_order_valid
    FROM $(SchemaName)._index_column_info(N'{"name":"Price","sort":"ASC"}');

    EXEC Assert.Equals @sort, N'ASC';
    EXEC Assert.Equals @valid, 1;
END
GO

-- 5. Object without sort -> ascending.
CREATE OR ALTER PROCEDURE sstr._index_column_info_should_default_missing_sort
AS
BEGIN
    DECLARE @name sysname, @sort nvarchar(20), @valid bit;
    SELECT @name = [name], @sort = sort_order, @valid = sort_order_valid
    FROM $(SchemaName)._index_column_info(N'{"name":"Price"}');

    EXEC Assert.Equals @name, N'Price';
    EXEC Assert.Equals @sort, N'ASC';
    EXEC Assert.Equals @valid, 1;
END
GO

-- 6. Invalid sort -> valid = 0.
CREATE OR ALTER PROCEDURE sstr._index_column_info_should_flag_invalid_sort
AS
BEGIN
    DECLARE @sort nvarchar(20), @valid bit;
    SELECT @sort = sort_order, @valid = sort_order_valid
    FROM $(SchemaName)._index_column_info(N'{"name":"Price","sort":"bogus"}');

    EXEC Assert.Equals @sort, N'BOGUS';
    EXEC Assert.Equals @valid, 0;
END
GO

-- 7. Trims surrounding whitespace in names.
CREATE OR ALTER PROCEDURE sstr._index_column_info_should_trim_whitespace
AS
BEGIN
    DECLARE @name sysname;
    SELECT @name = [name]
    FROM $(SchemaName)._index_column_info(N'  Code  ');

    EXEC Assert.Equals @name, N'Code';
END
GO
