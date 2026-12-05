SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
-- =============================================
-- Tests for $(SchemaName).table_dependencies
-- =============================================

CREATE OR ALTER PROCEDURE dbo.table_dependencies_setup
AS
BEGIN
    exec dbo.table_dependencies_teardown;

    CREATE TABLE dbo.__sstr_tdep_tbl
    (
        Id      int           NOT NULL CONSTRAINT PK_tdep_tbl PRIMARY KEY,
        Name    nvarchar(50)  NOT NULL CONSTRAINT DF_tdep_tbl_name DEFAULT (N''),
        Code    int           NOT NULL,
        CONSTRAINT UQ_tdep_tbl_code UNIQUE (Code),
        CONSTRAINT CK_tdep_tbl_name CHECK (len(Name) >= 0)
    );

    CREATE INDEX IX_tdep_tbl_name
        ON dbo.__sstr_tdep_tbl (Name);

    CREATE TABLE dbo.__sstr_tdep_ref
    (
        Id       int NOT NULL CONSTRAINT PK_tdep_ref PRIMARY KEY,
        ParentId int NOT NULL,
        CONSTRAINT FK_tdep_ref_tbl FOREIGN KEY (ParentId)
            REFERENCES dbo.__sstr_tdep_tbl(Id)
    );

    EXEC(N'CREATE VIEW dbo.__sstr_tdep_vw WITH SCHEMABINDING
           AS SELECT Id, Name FROM dbo.__sstr_tdep_tbl;');

    EXEC(N'CREATE PROCEDURE dbo.__sstr_tdep_proc
           AS SELECT Id, Name FROM dbo.__sstr_tdep_tbl;');

    EXEC(N'CREATE TRIGGER dbo.__sstr_tdep_tr
           ON dbo.__sstr_tdep_tbl
           AFTER INSERT
           AS
           BEGIN
               SET NOCOUNT ON;
           END;');
END
GO

CREATE OR ALTER PROCEDURE dbo.table_dependencies_teardown
AS
BEGIN
    IF EXISTS
    (
        SELECT 1
        FROM sys.security_policies
        WHERE name = N'__sstr_tdep_policy'
          AND schema_id = SCHEMA_ID(N'dbo')
    )
        DROP SECURITY POLICY dbo.__sstr_tdep_policy;

    IF OBJECT_ID(N'dbo.__sstr_tdep_predicate', N'IF') IS NOT NULL
        DROP FUNCTION dbo.__sstr_tdep_predicate;

    IF OBJECT_ID(N'dbo.__sstr_tdep_tr', N'TR') IS NOT NULL
        DROP TRIGGER dbo.__sstr_tdep_tr;

    IF OBJECT_ID(N'dbo.__sstr_tdep_proc', N'P') IS NOT NULL
        DROP PROCEDURE dbo.__sstr_tdep_proc;

    IF OBJECT_ID(N'dbo.__sstr_tdep_vw', N'V') IS NOT NULL
        DROP VIEW dbo.__sstr_tdep_vw;

    IF OBJECT_ID(N'dbo.__sstr_tdep_ref', N'U') IS NOT NULL
        DROP TABLE dbo.__sstr_tdep_ref;

    IF OBJECT_ID(N'dbo.__sstr_tdep_tbl', N'U') IS NOT NULL
        DROP TABLE dbo.__sstr_tdep_tbl;
END
GO

-- =============================================
-- All dependency kinds
-- =============================================

CREATE OR ALTER PROCEDURE sstr.table_dependencies_finds_all_kinds
AS
BEGIN
    EXEC dbo.table_dependencies_setup;

    DECLARE @deps TABLE
    (
        dependency      nvarchar(1000),
        type            nvarchar(64),
        dependency_type nvarchar(10),
        direction       nvarchar(16),
        is_schema_bound bit
    );

    INSERT @deps
    SELECT
        dependency,
        type,
        dependency_type,
        direction,
        is_schema_bound
    FROM $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', NULL);

    DECLARE @has_fk       bit = CASE WHEN EXISTS (SELECT 1 FROM @deps WHERE type = N'foreign key') THEN 1 ELSE 0 END;
    DECLARE @has_default  bit = CASE WHEN EXISTS (SELECT 1 FROM @deps WHERE type = N'default') THEN 1 ELSE 0 END;
    DECLARE @has_check    bit = CASE WHEN EXISTS (SELECT 1 FROM @deps WHERE type = N'check') THEN 1 ELSE 0 END;
    DECLARE @has_pk       bit = CASE WHEN EXISTS (SELECT 1 FROM @deps WHERE type = N'primary key') THEN 1 ELSE 0 END;
    DECLARE @has_unique   bit = CASE WHEN EXISTS (SELECT 1 FROM @deps WHERE type = N'unique') THEN 1 ELSE 0 END;
    DECLARE @has_index    bit = CASE WHEN EXISTS (SELECT 1 FROM @deps WHERE type = N'index') THEN 1 ELSE 0 END;
    DECLARE @has_trigger  bit = CASE WHEN EXISTS (SELECT 1 FROM @deps WHERE type = N'trigger') THEN 1 ELSE 0 END;
    DECLARE @has_view     bit = CASE WHEN EXISTS (SELECT 1 FROM @deps WHERE type = N'view') THEN 1 ELSE 0 END;
    DECLARE @has_module   bit = CASE WHEN EXISTS (SELECT 1 FROM @deps WHERE type = N'module') THEN 1 ELSE 0 END;

    EXEC Assert.Equals @has_fk, 1;
    EXEC Assert.Equals @has_default, 1;
    EXEC Assert.Equals @has_check, 1;
    EXEC Assert.Equals @has_pk, 1;
    EXEC Assert.Equals @has_unique, 1;
    EXEC Assert.Equals @has_index, 1;
    EXEC Assert.Equals @has_trigger, 1;
    EXEC Assert.Equals @has_view, 1;
    EXEC Assert.Equals @has_module, 1;
END
GO

-- =============================================
-- Dependency classification and filtering
-- =============================================

CREATE OR ALTER PROCEDURE sstr.table_dependencies_filters_structural
AS
BEGIN
    EXEC dbo.table_dependencies_setup;

    DECLARE @deps TABLE
    (
        type            nvarchar(64),
        dependency_type nvarchar(10)
    );

    INSERT @deps
    SELECT type, dependency_type
    FROM $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', 'structural');

    DECLARE @wrong_type_count int;
    DECLARE @view_count int;
    DECLARE @module_count int;

    SELECT @wrong_type_count = COUNT(*)
    FROM @deps
    WHERE dependency_type <> N'structural';

    SELECT @view_count = COUNT(*)
    FROM @deps
    WHERE type = N'view';

    SELECT @module_count = COUNT(*)
    FROM @deps
    WHERE type = N'module';

    EXEC Assert.Equals @wrong_type_count, 0;
    EXEC Assert.Equals @view_count, 1;
    EXEC Assert.Equals @module_count, 0;
END
GO

CREATE OR ALTER PROCEDURE sstr.table_dependencies_filters_logical
AS
BEGIN
    EXEC dbo.table_dependencies_setup;

    DECLARE @deps TABLE
    (
        type            nvarchar(64),
        dependency_type nvarchar(10)
    );

    INSERT @deps
    SELECT type, dependency_type
    FROM $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', 'logical');

    DECLARE @wrong_type_count int;
    DECLARE @module_count int;
    DECLARE @view_count int;

    SELECT @wrong_type_count = COUNT(*)
    FROM @deps
    WHERE dependency_type <> N'logical';

    SELECT @module_count = COUNT(*)
    FROM @deps
    WHERE type = N'module';

    SELECT @view_count = COUNT(*)
    FROM @deps
    WHERE type = N'view';

    EXEC Assert.Equals @wrong_type_count, 0;
    EXEC Assert.Equals @module_count, 1;
    EXEC Assert.Equals @view_count, 0;
END
GO

CREATE OR ALTER PROCEDURE sstr.table_dependencies_invalid_filter_empty
AS
BEGIN
    EXEC dbo.table_dependencies_setup;

    DECLARE @cnt int;

    SELECT @cnt = COUNT(*)
    FROM $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', 'invalid');

    EXEC Assert.Equals @cnt, 0;
END
GO

-- =============================================
-- Foreign-key directions
-- =============================================

CREATE OR ALTER PROCEDURE sstr.table_dependencies_finds_incoming_fk
AS
BEGIN
    EXEC dbo.table_dependencies_setup;

    DECLARE @direction nvarchar(16);

    SELECT @direction = direction
    FROM $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', NULL)
    WHERE type = N'foreign key';

    EXEC Assert.Equals @direction, N'incoming';
END
GO

CREATE OR ALTER PROCEDURE sstr.table_dependencies_finds_outgoing_fk
AS
BEGIN
    EXEC dbo.table_dependencies_setup;

    DECLARE @direction nvarchar(16);
    DECLARE @dependency nvarchar(1000);

    SELECT
        @direction = direction,
        @dependency = dependency
    FROM $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_ref', NULL)
    WHERE type = N'foreign key';

    EXEC Assert.Equals @direction, N'outgoing';
    EXEC Assert.Equals @dependency, N'[dbo].[__sstr_tdep_ref].[FK_tdep_ref_tbl]';
END
GO

CREATE OR ALTER PROCEDURE sstr.table_dependencies_finds_self_referencing_fk
AS
BEGIN
    EXEC dbo.table_dependencies_setup;

    CREATE TABLE dbo.__sstr_tdep_self
    (
        Id       int NOT NULL CONSTRAINT PK_tdep_self PRIMARY KEY,
        ParentId int NULL,
        CONSTRAINT FK_tdep_self FOREIGN KEY (ParentId)
            REFERENCES dbo.__sstr_tdep_self(Id)
    );

    DECLARE @direction nvarchar(16);

    SELECT @direction = direction
    FROM $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_self', NULL)
    WHERE type = N'foreign key';

    EXEC Assert.Equals @direction, N'both';

    DROP TABLE dbo.__sstr_tdep_self;
END
GO

-- =============================================
-- Schema binding
-- =============================================

CREATE OR ALTER PROCEDURE sstr.table_dependencies_schema_bound_view
AS
BEGIN
    EXEC dbo.table_dependencies_setup;

    DECLARE @is_schema_bound bit;
    DECLARE @dependency_type nvarchar(10);

    SELECT
        @is_schema_bound = is_schema_bound,
        @dependency_type = dependency_type
    FROM $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', NULL)
    WHERE dependency = N'[dbo].[__sstr_tdep_vw]';

    EXEC Assert.Equals @is_schema_bound, 1;
    EXEC Assert.Equals @dependency_type, N'structural';
END
GO

CREATE OR ALTER PROCEDURE sstr.table_dependencies_non_schema_bound_module
AS
BEGIN
    EXEC dbo.table_dependencies_setup;

    DECLARE @is_schema_bound bit;
    DECLARE @dependency_type nvarchar(10);

    SELECT
        @is_schema_bound = is_schema_bound,
        @dependency_type = dependency_type
    FROM $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', NULL)
    WHERE dependency = N'[dbo].[__sstr_tdep_proc]';

    EXEC Assert.Equals @is_schema_bound, 0;
    EXEC Assert.Equals @dependency_type, N'logical';
END
GO

-- =============================================
-- Exact names and result metadata
-- =============================================

CREATE OR ALTER PROCEDURE sstr.table_dependencies_reports_attached_object_names
AS
BEGIN
    EXEC dbo.table_dependencies_setup;

    DECLARE @has_default bit = 0;
    DECLARE @has_check bit = 0;
    DECLARE @has_pk bit = 0;
    DECLARE @has_unique bit = 0;
    DECLARE @has_index bit = 0;
    DECLARE @has_trigger bit = 0;

    IF EXISTS
    (
        SELECT 1
        FROM $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', NULL)
        WHERE dependency = N'[dbo].[__sstr_tdep_tbl].[DF_tdep_tbl_name]'
          AND type = N'default'
    )
        SET @has_default = 1;

    IF EXISTS
    (
        SELECT 1
        FROM $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', NULL)
        WHERE dependency = N'[dbo].[__sstr_tdep_tbl].[CK_tdep_tbl_name]'
          AND type = N'check'
    )
        SET @has_check = 1;

    IF EXISTS
    (
        SELECT 1
        FROM $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', NULL)
        WHERE dependency = N'[dbo].[__sstr_tdep_tbl].[PK_tdep_tbl]'
          AND type = N'primary key'
    )
        SET @has_pk = 1;

    IF EXISTS
    (
        SELECT 1
        FROM $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', NULL)
        WHERE dependency = N'[dbo].[__sstr_tdep_tbl].[UQ_tdep_tbl_code]'
          AND type = N'unique'
    )
        SET @has_unique = 1;

    IF EXISTS
    (
        SELECT 1
        FROM $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', NULL)
        WHERE dependency = N'[dbo].[__sstr_tdep_tbl].[IX_tdep_tbl_name]'
          AND type = N'index'
    )
        SET @has_index = 1;

    IF EXISTS
    (
        SELECT 1
        FROM $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', NULL)
        WHERE dependency = N'[dbo].[__sstr_tdep_tbl].[__sstr_tdep_tr]'
          AND type = N'trigger'
    )
        SET @has_trigger = 1;

    EXEC Assert.Equals @has_default, 1;
    EXEC Assert.Equals @has_check, 1;
    EXEC Assert.Equals @has_pk, 1;
    EXEC Assert.Equals @has_unique, 1;
    EXEC Assert.Equals @has_index, 1;
    EXEC Assert.Equals @has_trigger, 1;
END
GO

-- =============================================
-- Empty and invalid targets
-- =============================================

CREATE OR ALTER PROCEDURE sstr.table_dependencies_missing_table_empty
AS
BEGIN
    DECLARE @cnt int;

    SELECT @cnt = COUNT(*)
    FROM $(SchemaName).table_dependencies(N'dbo.__sstr_no_such_tdep', NULL);

    EXEC Assert.Equals @cnt, 0;
END
GO

CREATE OR ALTER PROCEDURE sstr.table_dependencies_table_without_dependencies_empty
AS
BEGIN
    EXEC dbo.table_dependencies_teardown;

    CREATE TABLE dbo.__sstr_tdep_empty
    (
        Id int NOT NULL
    );

    DECLARE @cnt int;

    SELECT @cnt = COUNT(*)
    FROM $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_empty', NULL);

    EXEC Assert.Equals @cnt, 0;

    DROP TABLE dbo.__sstr_tdep_empty;
END
GO


-- =============================================
-- Security-policy dependencies
-- =============================================

CREATE OR ALTER PROCEDURE sstr.table_dependencies_finds_security_policy
AS
BEGIN
    EXEC dbo.table_dependencies_setup;

    EXEC(N'CREATE FUNCTION dbo.__sstr_tdep_predicate(@Id int)
           RETURNS TABLE
           WITH SCHEMABINDING
           AS
           RETURN SELECT 1 AS result WHERE @Id = 1;');

    EXEC(N'CREATE SECURITY POLICY dbo.__sstr_tdep_policy
           ADD FILTER PREDICATE dbo.__sstr_tdep_predicate(Id)
               ON dbo.__sstr_tdep_tbl
           WITH (STATE = OFF);');

    DECLARE @has_policy bit = 0;

    IF EXISTS
    (
        SELECT 1
        FROM $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', NULL)
        WHERE type = N'security policy'
          AND dependency = N'[dbo].[__sstr_tdep_policy]'
    )
        SET @has_policy = 1;

    EXEC Assert.Equals @has_policy, 1;
END
GO

-- =============================================
-- Cross-database input
-- =============================================

CREATE OR ALTER PROCEDURE sstr.table_dependencies_cross_database_table_empty
AS
BEGIN
    DECLARE @cnt int;

    SELECT @cnt = COUNT(*)
    FROM $(SchemaName).table_dependencies(N'OtherDb.dbo.__sstr_tdep_tbl', NULL);

    EXEC Assert.Equals @cnt, 0;
END
GO
