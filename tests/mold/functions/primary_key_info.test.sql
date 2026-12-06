-- =============================================
-- Tests for $(SchemaName).primary_key_info
-- =============================================

create or alter procedure dbo.primary_key_info_setup
as
begin
    if object_id('dbo.__sstr_pkinfo_nopk', 'U') is not null
        drop table dbo.__sstr_pkinfo_nopk;
    if object_id('dbo.__sstr_pkinfo_single', 'U') is not null
        drop table dbo.__sstr_pkinfo_single;
    if object_id('dbo.__sstr_pkinfo_composite', 'U') is not null
        drop table dbo.__sstr_pkinfo_composite;
    if object_id('dbo.__sstr_pkinfo_nonclustered', 'U') is not null
        drop table dbo.__sstr_pkinfo_nonclustered;

    create table dbo.__sstr_pkinfo_nopk
    (
        Id   int          not null,
        Code nvarchar(50) null
    );

    create table dbo.__sstr_pkinfo_single
    (
        Id int not null constraint PK___sstr_pkinfo_single primary key clustered
    );

    create table dbo.__sstr_pkinfo_composite
    (
        A int not null,
        B int not null,
        constraint PK___sstr_pkinfo_composite primary key clustered (A, B desc)
    );

    create table dbo.__sstr_pkinfo_nonclustered
    (
        Id int not null constraint PK___sstr_pkinfo_nonclustered primary key nonclustered
    );
end
go

create or alter procedure dbo.primary_key_info_teardown
as
begin
    if object_id('dbo.__sstr_pkinfo_nopk', 'U') is not null
        drop table dbo.__sstr_pkinfo_nopk;
    if object_id('dbo.__sstr_pkinfo_single', 'U') is not null
        drop table dbo.__sstr_pkinfo_single;
    if object_id('dbo.__sstr_pkinfo_composite', 'U') is not null
        drop table dbo.__sstr_pkinfo_composite;
    if object_id('dbo.__sstr_pkinfo_nonclustered', 'U') is not null
        drop table dbo.__sstr_pkinfo_nonclustered;
end
go

-- 1. A table without a primary key returns no rows.
create or alter procedure sstr.primary_key_info_should_return_empty_for_table_without_pk
as
begin
    exec dbo.primary_key_info_setup;

    declare @count int =
        (select count(*) from $(SchemaName).primary_key_info(N'dbo.__sstr_pkinfo_nopk'));
    exec Assert.Equals @count, 0;

    exec dbo.primary_key_info_teardown;
end
go

-- 2. A single-column clustered primary key is reported correctly.
create or alter procedure sstr.primary_key_info_should_report_clustered_single_column_pk
as
begin
    exec dbo.primary_key_info_setup;

    declare @name sysname =
        (select constraint_name from $(SchemaName).primary_key_info(N'dbo.__sstr_pkinfo_single'));
    exec Assert.Equals @name, N'PK___sstr_pkinfo_single';

    declare @is_clustered bit =
        (select is_clustered from $(SchemaName).primary_key_info(N'dbo.__sstr_pkinfo_single'));
    exec Assert.Equals @is_clustered, 1;

    declare @type tinyint =
        (select [type] from $(SchemaName).primary_key_info(N'dbo.__sstr_pkinfo_single'));
    exec Assert.Equals @type, 1;

    declare @keys nvarchar(max) =
        (select key_columns from $(SchemaName).primary_key_info(N'dbo.__sstr_pkinfo_single'));
    exec Assert.MaxEquals @keys, N'[Id]';

    exec dbo.primary_key_info_teardown;
end
go

-- 3. A composite primary key keeps key order and marks descending columns.
create or alter procedure sstr.primary_key_info_should_report_composite_desc_key_columns
as
begin
    exec dbo.primary_key_info_setup;

    declare @keys nvarchar(max) =
        (select key_columns from $(SchemaName).primary_key_info(N'dbo.__sstr_pkinfo_composite'));
    exec Assert.MaxEquals @keys, N'[A], [B] DESC';

    exec dbo.primary_key_info_teardown;
end
go

-- 4. A nonclustered primary key reports is_clustered = 0 and type = 2.
create or alter procedure sstr.primary_key_info_should_report_nonclustered_pk
as
begin
    exec dbo.primary_key_info_setup;

    declare @is_clustered bit =
        (select is_clustered from $(SchemaName).primary_key_info(N'dbo.__sstr_pkinfo_nonclustered'));
    exec Assert.Equals @is_clustered, 0;

    declare @type tinyint =
        (select [type] from $(SchemaName).primary_key_info(N'dbo.__sstr_pkinfo_nonclustered'));
    exec Assert.Equals @type, 2;

    exec dbo.primary_key_info_teardown;
end
go

-- 5. A missing table returns no rows.
create or alter procedure sstr.primary_key_info_should_return_empty_for_missing_table
as
begin
    exec dbo.primary_key_info_setup;

    declare @count int =
        (select count(*) from $(SchemaName).primary_key_info(N'dbo.__sstr_pkinfo_missing'));
    exec Assert.Equals @count, 0;

    exec dbo.primary_key_info_teardown;
end
go

-- 6. The result carries the resolved db, schema, and table names.
create or alter procedure sstr.primary_key_info_should_report_db_schema_and_table_names
as
begin
    exec dbo.primary_key_info_setup;

    declare @expected_db sysname = db_name();
    declare @db sysname =
        (select [db] from $(SchemaName).primary_key_info(N'dbo.__sstr_pkinfo_single'));
    exec Assert.Equals @db, @expected_db;

    declare @schema_name sysname =
        (select schema_name from $(SchemaName).primary_key_info(N'dbo.__sstr_pkinfo_single'));
    exec Assert.Equals @schema_name, N'dbo';

    declare @table_name sysname =
        (select table_name from $(SchemaName).primary_key_info(N'dbo.__sstr_pkinfo_single'));
    exec Assert.Equals @table_name, N'__sstr_pkinfo_single';

    exec dbo.primary_key_info_teardown;
end
go

-- 7. A primary key created without options reports the catalog defaults.
create or alter procedure sstr.primary_key_info_should_report_default_fill_factor
as
begin
    exec dbo.primary_key_info_setup;

    declare @fill_factor tinyint =
        (select fill_factor from $(SchemaName).primary_key_info(N'dbo.__sstr_pkinfo_single'));
    exec Assert.Equals @fill_factor, 0;

    declare @is_padded bit =
        (select is_padded from $(SchemaName).primary_key_info(N'dbo.__sstr_pkinfo_single'));
    exec Assert.Equals @is_padded, 0;

    exec dbo.primary_key_info_teardown;
end
go
