-- =============================================
-- Tests for $(SchemaName).create_index
-- =============================================

CREATE OR ALTER PROCEDURE dbo.create_index_setup
AS
BEGIN
    IF OBJECT_ID('dbo.__sstr_ci_tbl', 'U') IS NOT NULL
        DROP TABLE dbo.__sstr_ci_tbl;

    CREATE TABLE dbo.__sstr_ci_tbl
    (
        Id        int           NOT NULL,
        Code      nvarchar(50)  NULL,
        Price     int           NULL,
        CreatedAt datetime2(0)  NOT NULL
    );
END
GO

CREATE OR ALTER PROCEDURE dbo.create_index_teardown
AS
BEGIN
    IF OBJECT_ID('dbo.__sstr_ci_tbl', 'U') IS NOT NULL
        DROP TABLE dbo.__sstr_ci_tbl;
END
GO

-- 1. Creates a nonclustered index.
CREATE OR ALTER PROCEDURE sstr.create_index_should_create_nonclustered_index
AS
BEGIN
    EXEC dbo.create_index_setup;

    EXEC $(SchemaName).create_index @spec = N'{
        "name": "IX_ci_code",
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ "Code" ]
    }';

    DECLARE @exists bit = $(SchemaName).index_exists(N'dbo.__sstr_ci_tbl', NULL, N'IX_ci_code');
    EXEC Assert.Equals @exists, 1;

    DECLARE @is_unique bit =
        (SELECT is_unique FROM sys.indexes
         WHERE object_id = OBJECT_ID('dbo.__sstr_ci_tbl') AND name = N'IX_ci_code');
    EXEC Assert.Equals @is_unique, 0;

    EXEC dbo.create_index_teardown;
END
GO

-- 2. Creates a unique index.
CREATE OR ALTER PROCEDURE sstr.create_index_should_create_unique_index
AS
BEGIN
    EXEC dbo.create_index_setup;

    EXEC $(SchemaName).create_index @spec = N'{
        "name": "UX_ci_id",
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ "Id" ],
        "unique": true
    }';

    DECLARE @is_unique bit =
        (SELECT is_unique FROM sys.indexes
         WHERE object_id = OBJECT_ID('dbo.__sstr_ci_tbl') AND name = N'UX_ci_id');
    EXEC Assert.Equals @is_unique, 1;

    EXEC dbo.create_index_teardown;
END
GO

-- 3. Creates a clustered index.
CREATE OR ALTER PROCEDURE sstr.create_index_should_create_clustered_index
AS
BEGIN
    EXEC dbo.create_index_setup;

    EXEC $(SchemaName).create_index @spec = N'{
        "name": "CIX_ci_id",
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ "Id" ],
        "clustered": true
    }';

    DECLARE @type tinyint =
        (SELECT [type] FROM sys.indexes
         WHERE object_id = OBJECT_ID('dbo.__sstr_ci_tbl') AND name = N'CIX_ci_id');
    EXEC Assert.Equals @type, 1;

    EXEC dbo.create_index_teardown;
END
GO

-- 4. Derives the default name when omitted.
CREATE OR ALTER PROCEDURE sstr.create_index_should_use_default_name
AS
BEGIN
    EXEC dbo.create_index_setup;

    EXEC $(SchemaName).create_index @spec = N'{
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ "Code" ]
    }';

    DECLARE @exists bit = $(SchemaName).index_exists(N'dbo.__sstr_ci_tbl', NULL, N'IX___sstr_ci_tbl_Code');
    EXEC Assert.Equals @exists, 1;

    EXEC dbo.create_index_teardown;
END
GO

-- 5. Adds INCLUDE columns.
CREATE OR ALTER PROCEDURE sstr.create_index_should_add_include_columns
AS
BEGIN
    EXEC dbo.create_index_setup;

    EXEC $(SchemaName).create_index @spec = N'{
        "name": "IX_ci_code",
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ "Code" ],
        "include": [ "Price" ]
    }';

    DECLARE @included int =
    (
        SELECT COUNT(*)
        FROM sys.indexes i
        JOIN sys.index_columns ic
          ON ic.object_id = i.object_id AND ic.index_id = i.index_id
        JOIN sys.columns c
          ON c.object_id = ic.object_id AND c.column_id = ic.column_id
        WHERE i.object_id = OBJECT_ID('dbo.__sstr_ci_tbl')
          AND i.name = N'IX_ci_code'
          AND ic.is_included_column = 1
          AND c.name = N'Price'
    );
    EXEC Assert.Equals @included, 1;

    EXEC dbo.create_index_teardown;
END
GO

-- 6. Supports a descending key column.
CREATE OR ALTER PROCEDURE sstr.create_index_should_support_descending_key
AS
BEGIN
    EXEC dbo.create_index_setup;

    EXEC $(SchemaName).create_index @spec = N'{
        "name": "IX_ci_created",
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ { "name": "CreatedAt", "sort": "desc" } ]
    }';

    DECLARE @is_desc bit =
    (
        SELECT ic.is_descending_key
        FROM sys.indexes i
        JOIN sys.index_columns ic
          ON ic.object_id = i.object_id AND ic.index_id = i.index_id
        JOIN sys.columns c
          ON c.object_id = ic.object_id AND c.column_id = ic.column_id
        WHERE i.object_id = OBJECT_ID('dbo.__sstr_ci_tbl')
          AND i.name = N'IX_ci_created'
          AND c.name = N'CreatedAt'
    );
    EXEC Assert.Equals @is_desc, 1;

    EXEC dbo.create_index_teardown;
END
GO

-- 7. Idempotent: re-running the same spec is a NO CHANGE.
CREATE OR ALTER PROCEDURE sstr.create_index_should_be_idempotent
AS
BEGIN
    EXEC dbo.create_index_setup;

    DECLARE @idx_spec nvarchar(max) = N'{
        "name": "IX_ci_code",
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ "Code" ]
    }';

    EXEC $(SchemaName).create_index @spec = @idx_spec;

    CREATE TABLE #r (status nvarchar(20), detail nvarchar(max));
    INSERT #r EXEC $(SchemaName).create_index @spec = @idx_spec;

    DECLARE @status nvarchar(20) = (SELECT status FROM #r);
    EXEC Assert.Equals @status, N'NO CHANGE';
    DROP TABLE #r;

    DECLARE @count int =
        (SELECT COUNT(*) FROM sys.indexes
         WHERE object_id = OBJECT_ID('dbo.__sstr_ci_tbl') AND name = N'IX_ci_code');
    EXEC Assert.Equals @count, 1;

    EXEC dbo.create_index_teardown;
END
GO

-- 8. Converges an existing index when the definition changes.
CREATE OR ALTER PROCEDURE sstr.create_index_should_converge_definition
AS
BEGIN
    EXEC dbo.create_index_setup;

    EXEC $(SchemaName).create_index @spec = N'{
        "name": "IX_ci_code",
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ "Code" ]
    }';

    EXEC $(SchemaName).create_index @spec = N'{
        "name": "IX_ci_code",
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ "Code" ],
        "unique": true
    }';

    DECLARE @is_unique bit =
        (SELECT is_unique FROM sys.indexes
         WHERE object_id = OBJECT_ID('dbo.__sstr_ci_tbl') AND name = N'IX_ci_code');
    EXEC Assert.Equals @is_unique, 1;

    DECLARE @count int =
        (SELECT COUNT(*) FROM sys.indexes
         WHERE object_id = OBJECT_ID('dbo.__sstr_ci_tbl') AND name = N'IX_ci_code');
    EXEC Assert.Equals @count, 1;

    EXEC dbo.create_index_teardown;
END
GO

-- 9. "rebuild": true forces a rebuild even when nothing changed.
CREATE OR ALTER PROCEDURE sstr.create_index_should_force_rebuild
AS
BEGIN
    EXEC dbo.create_index_setup;

    DECLARE @idx_spec nvarchar(max) = N'{
        "name": "IX_ci_code",
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ "Code" ]
    }';

    EXEC $(SchemaName).create_index @spec = @idx_spec;

    DECLARE @rebuild_spec nvarchar(max) = N'{
        "name": "IX_ci_code",
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ "Code" ],
        "rebuild": true
    }';

    CREATE TABLE #r (status nvarchar(20), detail nvarchar(max));
    INSERT #r EXEC $(SchemaName).create_index @spec = @rebuild_spec;

    DECLARE @status nvarchar(20) = (SELECT status FROM #r);
    EXEC Assert.Equals @status, N'ALTERED';
    DROP TABLE #r;

    EXEC dbo.create_index_teardown;
END
GO

-- 10. Missing table -> error.
CREATE OR ALTER PROCEDURE sstr.create_index_should_error_for_missing_table
AS
BEGIN
    DECLARE @caught bit = 0;
    BEGIN TRY
        EXEC $(SchemaName).create_index @spec = N'{
            "name": "IX_ci_code",
            "table": "dbo.__sstr_no_such_table",
            "columns": [ "Code" ]
        }';
    END TRY
    BEGIN CATCH
        SET @caught = 1;
    END CATCH
    EXEC Assert.Equals @caught, 1;
END
GO

-- 11. "include" with a clustered index -> error.
CREATE OR ALTER PROCEDURE sstr.create_index_should_error_include_with_clustered
AS
BEGIN
    EXEC dbo.create_index_setup;

    DECLARE @caught bit = 0;
    BEGIN TRY
        EXEC $(SchemaName).create_index @spec = N'{
            "name": "CIX_ci_id",
            "table": "dbo.__sstr_ci_tbl",
            "columns": [ "Id" ],
            "clustered": true,
            "include": [ "Price" ]
        }';
    END TRY
    BEGIN CATCH
        SET @caught = 1;
    END CATCH
    EXEC Assert.Equals @caught, 1;

    EXEC dbo.create_index_teardown;
END
GO

-- 12. "ignore_dup_key" without "unique" -> error.
CREATE OR ALTER PROCEDURE sstr.create_index_should_error_ignore_dup_key_without_unique
AS
BEGIN
    EXEC dbo.create_index_setup;

    DECLARE @caught bit = 0;
    BEGIN TRY
        EXEC $(SchemaName).create_index @spec = N'{
            "name": "IX_ci_code",
            "table": "dbo.__sstr_ci_tbl",
            "columns": [ "Code" ],
            "options": { "ignore_dup_key": true }
        }';
    END TRY
    BEGIN CATCH
        SET @caught = 1;
    END CATCH
    EXEC Assert.Equals @caught, 1;

    EXEC dbo.create_index_teardown;
END
GO

-- 13. Invalid data_compression -> error.
CREATE OR ALTER PROCEDURE sstr.create_index_should_error_invalid_compression
AS
BEGIN
    EXEC dbo.create_index_setup;

    DECLARE @caught bit = 0;
    BEGIN TRY
        EXEC $(SchemaName).create_index @spec = N'{
            "name": "IX_ci_code",
            "table": "dbo.__sstr_ci_tbl",
            "columns": [ "Code" ],
            "options": { "data_compression": "BOGUS" }
        }';
    END TRY
    BEGIN CATCH
        SET @caught = 1;
    END CATCH
    EXEC Assert.Equals @caught, 1;

    EXEC dbo.create_index_teardown;
END
GO

-- 14. Accepts an object-form column with an explicit ascending sort.
CREATE OR ALTER PROCEDURE sstr.create_index_should_accept_object_form_column
AS
BEGIN
    EXEC dbo.create_index_setup;

    EXEC $(SchemaName).create_index @spec = N'{
        "name": "IX_ci_price",
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ { "name": "Price", "sort": "asc" } ]
    }';

    DECLARE @exists bit = $(SchemaName).index_exists(N'dbo.__sstr_ci_tbl', NULL, N'IX_ci_price');
    EXEC Assert.Equals @exists, 1;

    EXEC dbo.create_index_teardown;
END
GO

-- 15. Invalid sort order -> error.
CREATE OR ALTER PROCEDURE sstr.create_index_should_error_for_invalid_sort
AS
BEGIN
    EXEC dbo.create_index_setup;

    DECLARE @caught bit = 0;
    BEGIN TRY
        EXEC $(SchemaName).create_index @spec = N'{
            "name": "IX_ci_price",
            "table": "dbo.__sstr_ci_tbl",
            "columns": [ { "name": "Price", "sort": "bogus" } ]
        }';
    END TRY
    BEGIN CATCH
        SET @caught = 1;
    END CATCH
    EXEC Assert.Equals @caught, 1;

    EXEC dbo.create_index_teardown;
END
GO
