-- =============================================
-- Tests for $(SchemaName).column_exists
-- =============================================

-- 1. Existing column, fully qualified
create or alter procedure sstr.column_exists_should_return_1_for_existing_column
as
begin
    if object_id('dbo.__sstr_test_tbl', 'U') is not null drop table dbo.__sstr_test_tbl;
    create table dbo.__sstr_test_tbl (Id int, Name nvarchar(100));

    declare @result bit = $(SchemaName).column_exists('dbo.__sstr_test_tbl.Id');
    exec Assert.Equals @result, 1;

    drop table dbo.__sstr_test_tbl;
end
go

-- 2. Unqualified table name resolves to dbo
create or alter procedure sstr.column_exists_should_resolve_unqualified_table_to_dbo
as
begin
    if object_id('dbo.__sstr_test_tbl', 'U') is not null drop table dbo.__sstr_test_tbl;
    create table dbo.__sstr_test_tbl (Id int);

    declare @result bit = $(SchemaName).column_exists('__sstr_test_tbl.Id');
    exec Assert.Equals @result, 1;

    drop table dbo.__sstr_test_tbl;
end
go

-- 3. Second column of the same table
create or alter procedure sstr.column_exists_should_find_second_column
as
begin
    if object_id('dbo.__sstr_test_tbl', 'U') is not null drop table dbo.__sstr_test_tbl;
    create table dbo.__sstr_test_tbl (Id int, Name nvarchar(100));

    declare @result bit = $(SchemaName).column_exists('dbo.__sstr_test_tbl.Name');
    exec Assert.Equals @result, 1;

    drop table dbo.__sstr_test_tbl;
end
go

-- 4. Missing column
create or alter procedure sstr.column_exists_should_return_0_for_missing_column
as
begin
    if object_id('dbo.__sstr_test_tbl', 'U') is not null drop table dbo.__sstr_test_tbl;
    create table dbo.__sstr_test_tbl (Id int);

    declare @result bit = $(SchemaName).column_exists('dbo.__sstr_test_tbl.Missing');
    exec Assert.Equals @result, 0;

    drop table dbo.__sstr_test_tbl;
end
go

-- 5. Custom schema
create or alter procedure sstr.column_exists_should_find_column_in_custom_schema
as
begin
    if SCHEMA_ID('__sstr_schema') is null exec('create schema __sstr_schema');
    if object_id('__sstr_schema.__sstr_test_tbl', 'U') is not null drop table __sstr_schema.__sstr_test_tbl;
    exec('create table __sstr_schema.__sstr_test_tbl (Id int, Code nvarchar(50))');

    declare @result bit = $(SchemaName).column_exists('__sstr_schema.__sstr_test_tbl.Code');
    exec Assert.Equals @result, 1;

    drop table __sstr_schema.__sstr_test_tbl;
end
go

-- 6. Custom schema, missing column
create or alter procedure sstr.column_exists_should_return_0_for_missing_column_in_custom_schema
as
begin
    if SCHEMA_ID('__sstr_schema') is null exec('create schema __sstr_schema');
    if object_id('__sstr_schema.__sstr_test_tbl', 'U') is not null drop table __sstr_schema.__sstr_test_tbl;
    exec('create table __sstr_schema.__sstr_test_tbl (Id int)');

    declare @result bit = $(SchemaName).column_exists('__sstr_schema.__sstr_test_tbl.Missing');
    exec Assert.Equals @result, 0;

    drop table __sstr_schema.__sstr_test_tbl;
end
go

-- 7. Local temp table is not supported by the UDF
create or alter procedure sstr.column_exists_should_return_0_for_local_temp_table
as
begin
    if object_id('tempdb..#__sstr_tmp', 'U') is not null drop table #__sstr_tmp;
    create table #__sstr_tmp (Id int);

    declare @result bit = $(SchemaName).column_exists('#__sstr_tmp.Id');
    exec Assert.Equals @result, 0;

    drop table #__sstr_tmp;
end
go

-- 8. Global temp table is not supported by the UDF
create or alter procedure sstr.column_exists_should_return_0_for_global_temp_table
as
begin
    if object_id('tempdb..##__sstr_gtmp', 'U') is not null drop table ##__sstr_gtmp;
    create table ##__sstr_gtmp (Id int);

    declare @result bit = $(SchemaName).column_exists('##__sstr_gtmp.Id');
    exec Assert.Equals @result, 0;

    drop table ##__sstr_gtmp;
end
go

-- 9. Quoted names
create or alter procedure sstr.column_exists_should_handle_quote_names
as
begin
    if SCHEMA_ID('__sstr_schema') is null exec('create schema __sstr_schema');
    if object_id('__sstr_schema.__sstr_test_tbl', 'U') is not null drop table __sstr_schema.__sstr_test_tbl;
    exec('create table __sstr_schema.__sstr_test_tbl (Id int, Code nvarchar(50))');

    declare @result bit = $(SchemaName).column_exists('[__sstr_schema].[__sstr_test_tbl].[Code]');
    exec Assert.Equals @result, 1;

    drop table __sstr_schema.__sstr_test_tbl;
end
go

-- 10. null input
create or alter procedure sstr.column_exists_should_return_0_for_null_input
as
begin
    declare @result bit = $(SchemaName).column_exists(null);
    exec Assert.Equals @result, 0;
end
go

-- 11. Empty input
create or alter procedure sstr.column_exists_should_return_0_for_empty_input
as
begin
    declare @result bit = $(SchemaName).column_exists('');
    exec Assert.Equals @result, 0;
end
go

-- 12. Whitespace-only input
create or alter procedure sstr.column_exists_should_return_0_for_whitespace_input
as
begin
    declare @result bit = $(SchemaName).column_exists('   ');
    exec Assert.Equals @result, 0;
end
go

-- 13. No dot (cannot identify column)
create or alter procedure sstr.column_exists_should_return_0_for_name_without_dot
as
begin
    declare @result bit = $(SchemaName).column_exists('__sstr_test_tbl');
    exec Assert.Equals @result, 0;
end
go

-- 14. Object does not exist
create or alter procedure sstr.column_exists_should_return_0_for_missing_table
as
begin
    declare @result bit = $(SchemaName).column_exists('dbo.__sstr_no_such_table_xyz.Id');
    exec Assert.Equals @result, 0;
end
go

-- 15. A view is not a table
create or alter procedure sstr.column_exists_should_return_0_for_view
as
begin
    if object_id('dbo.__sstr_test_view', 'V') is not null drop view dbo.__sstr_test_view;
    exec('create view dbo.__sstr_test_view as select 1 as Id');

    declare @result bit = $(SchemaName).column_exists('dbo.__sstr_test_view.Id');
    exec Assert.Equals @result, 0;

    drop view dbo.__sstr_test_view;
end
go

-- 16. Leading/trailing whitespace should not be trimmed
create or alter procedure sstr.column_exists_should_not_trim_whitespace
as
begin
    if not exists (select 1 from sys.schemas where name = N' mo')
        exec(N'create schema [ mo]');

    if object_id(' mo.__sstr_test_tbl', 'U') is not null
        drop table [ mo].__sstr_test_tbl;
    
    create table [ mo].__sstr_test_tbl ([Id ] int);

    declare @result bit
    
    set @result = $(SchemaName).column_exists('mo.__sstr_test_tbl.Id ');
    exec Assert.Equals @result, 0, 'trimmed schema';

    set @result = $(SchemaName).column_exists(' mo.__sstr_test_tbl.Id');
    exec Assert.Equals @result, 0, 'trimmed column';

    set @result = $(SchemaName).column_exists('mo.__sstr_test_tbl.Id');
    exec Assert.Equals @result, 0, 'trimmed schema and column';

    set @result = $(SchemaName).column_exists(' mo.__sstr_test_tbl.Id ');
    exec Assert.Equals @result, 1, ' not trimmed schema or column';

    drop table [ mo].__sstr_test_tbl;
    drop schema [ mo]
end
go

-- 17. Table name contains a quoted dot (split by LAST dot)
create or alter procedure sstr.column_exists_should_split_by_last_dot
as
begin
    if SCHEMA_ID('__sstr_schema') is null exec('create schema __sstr_schema');
    if object_id('__sstr_schema.[__sstr.dotted.tbl]', 'U') is not null
        drop table __sstr_schema.[__sstr.dotted.tbl];
    exec('create table __sstr_schema.[__sstr.dotted.tbl] (Id int)');

    declare @result bit = $(SchemaName).column_exists('[__sstr_schema].[__sstr.dotted.tbl].[Id]');
    exec Assert.Equals @result, 1;

    drop table __sstr_schema.[__sstr.dotted.tbl];
end
go