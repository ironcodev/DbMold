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
        Name    nvarchar(50)  NOT NULL CONSTRAINT DF_tdep_tbl_name DEFAULT (N'')
    );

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
END
GO

CREATE OR ALTER PROCEDURE dbo.table_dependencies_teardown
AS
BEGIN
    IF OBJECT_ID(N'dbo.__sstr_tdep_proc', N'P') IS NOT NULL DROP PROCEDURE dbo.__sstr_tdep_proc;
    IF OBJECT_ID(N'dbo.__sstr_tdep_vw',   N'V') IS NOT NULL DROP VIEW      dbo.__sstr_tdep_vw;
    IF OBJECT_ID(N'dbo.__sstr_tdep_ref',  N'U') IS NOT NULL DROP TABLE     dbo.__sstr_tdep_ref;
    IF OBJECT_ID(N'dbo.__sstr_tdep_tbl',  N'U') IS NOT NULL DROP TABLE     dbo.__sstr_tdep_tbl;
END
GO

CREATE OR ALTER PROCEDURE sstr.table_dependencies_finds_all_kinds
AS
BEGIN
    EXEC dbo.table_dependencies_setup;

    DECLARE @deps TABLE (dependency nvarchar(1000), type nvarchar(64));
    INSERT @deps
    SELECT dependency, type
    FROM $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl');

    DECLARE @has_fk      bit = CASE WHEN EXISTS (SELECT 1 FROM @deps WHERE type = N'foreign key') THEN 1 ELSE 0 END;
    DECLARE @has_default bit = CASE WHEN EXISTS (SELECT 1 FROM @deps WHERE type = N'default')     THEN 1 ELSE 0 END;
    DECLARE @has_view    bit = CASE WHEN EXISTS (SELECT 1 FROM @deps WHERE type = N'view')        THEN 1 ELSE 0 END;
    DECLARE @has_module  bit = CASE WHEN EXISTS (SELECT 1 FROM @deps WHERE type = N'module')      THEN 1 ELSE 0 END;

    EXEC Assert.Equals @has_fk,      1;
    EXEC Assert.Equals @has_default, 1;
    EXEC Assert.Equals @has_view,    1;
    EXEC Assert.Equals @has_module,  1;
END
GO

CREATE OR ALTER PROCEDURE sstr.table_dependencies_excludes_outgoing_fk
AS
BEGIN
    EXEC dbo.table_dependencies_setup;

    DECLARE @cnt int;
    SELECT @cnt = COUNT(*)
    FROM $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_ref');

    EXEC Assert.Equals @cnt, 0;
END
GO

CREATE OR ALTER PROCEDURE sstr.table_dependencies_missing_table_empty
AS
BEGIN
    DECLARE @cnt int;
    SELECT @cnt = COUNT(*)
    FROM $(SchemaName).table_dependencies(N'dbo.__sstr_no_such_tdep');

    EXEC Assert.Equals @cnt, 0;
END
GO
