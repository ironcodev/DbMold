-- =============================================
-- Tests for $(SchemaName).table_exists
-- =============================================

-- 1. Table with full name (dbo.)
create or alter procedure sstr.table_exists_should_return_1_for_dbo_table
as
begin
    if object_id('dbo.__sstr_test_tbl', 'U') is not null drop table dbo.__sstr_test_tbl;
    create table dbo.__sstr_test_tbl (Id int);

    declare @result bit = $(SchemaName).table_exists('dbo.__sstr_test_tbl');
    exec Assert.Equals @result, 1;

    drop table dbo.__sstr_test_tbl;
end
go

-- 2. Table with unqualified name (defaults to dbo)
create or alter procedure sstr.table_exists_should_resolve_unqualified_name_to_dbo
as
begin
    if object_id('dbo.__sstr_test_tbl', 'U') is not null drop table dbo.__sstr_test_tbl;
    create table dbo.__sstr_test_tbl (Id int);

    declare @result bit = $(SchemaName).table_exists('__sstr_test_tbl');
    exec Assert.Equals @result, 1;

    drop table dbo.__sstr_test_tbl;
end
go

-- 3. Missing table
create or alter procedure sstr.table_exists_should_return_0_for_missing_table
as
begin
    declare @result bit = $(SchemaName).table_exists('dbo.__sstr_no_such_table_xyz');
    exec Assert.Equals @result, 0;
end
go

-- 4. Table in a custom schema
create or alter procedure sstr.table_exists_should_return_1_for_custom_schema_table
as
begin
    if SCHEMA_ID('__sstr_schema') is null exec('create schema __sstr_schema');
    if object_id('__sstr_schema.__sstr_test_tbl', 'U') is not null drop table __sstr_schema.__sstr_test_tbl;
    exec('create table __sstr_schema.__sstr_test_tbl (Id int)');

    declare @result bit = $(SchemaName).table_exists('__sstr_schema.__sstr_test_tbl');
    exec Assert.Equals @result, 1;

    drop table __sstr_schema.__sstr_test_tbl;
end
go

-- 5. Local temp table
create or alter procedure sstr.table_exists_should_return_1_for_local_temp_table
as
begin
    if object_id('tempdb..#__sstr_tmp', 'U') is not null drop table #__sstr_tmp;
    create table #__sstr_tmp (Id int);

    declare @result bit = $(SchemaName).table_exists('#__sstr_tmp');
    exec Assert.Equals @result, 1;

    drop table #__sstr_tmp;
end
go

-- 6. Global temp table
create or alter procedure sstr.table_exists_should_return_1_for_global_temp_table
as
begin
    if object_id('tempdb..##__sstr_gtmp', 'U') is not null drop table ##__sstr_gtmp;
    create table ##__sstr_gtmp (Id int);

    declare @result bit = $(SchemaName).table_exists('##__sstr_gtmp');
    exec Assert.Equals @result, 1;

    drop table ##__sstr_gtmp;
end
go

-- 7. Quoted name with dot inside
create or alter procedure sstr.table_exists_should_handle_quote_name_with_dot
as
begin
    if SCHEMA_ID('__sstr_schema') is null exec('create schema __sstr_schema');
    if object_id('__sstr_schema.[__sstr.dotted.tbl]', 'U') is not null
        drop table __sstr_schema.[__sstr.dotted.tbl];
    exec('create table __sstr_schema.[__sstr.dotted.tbl] (Id int)');

    declare @result bit = $(SchemaName).table_exists('[__sstr_schema].[__sstr.dotted.tbl]');
    exec Assert.Equals @result, 1;

    drop table __sstr_schema.[__sstr.dotted.tbl];
end
go

-- 8. null input
create or alter procedure sstr.table_exists_should_return_0_for_null_input
as
begin
    declare @result bit = $(SchemaName).table_exists(null);
    exec Assert.Equals @result, 0;
end
go

-- 9. Empty input
create or alter procedure sstr.table_exists_should_return_0_for_empty_input
as
begin
    declare @result bit = $(SchemaName).table_exists('');
    exec Assert.Equals @result, 0;
end
go

-- 10. Whitespace-only input
create or alter procedure sstr.table_exists_should_return_0_for_whitespace_input
as
begin
    declare @result bit = $(SchemaName).table_exists('   ');
    exec Assert.Equals @result, 0;
end
go

-- 11. Leading/trailing whitespace is trimmed
create or alter procedure sstr.table_exists_should_trim_whitespace
as
begin
    if object_id('dbo.__sstr_test_tbl', 'U') is not null drop table dbo.__sstr_test_tbl;
    create table dbo.__sstr_test_tbl (Id int);

    declare @result bit = $(SchemaName).table_exists('  dbo.__sstr_test_tbl  ');
    exec Assert.Equals @result, 1;

    drop table dbo.__sstr_test_tbl;
end
go

-- 12. A view is not a table
create or alter procedure sstr.table_exists_should_return_0_for_view
as
begin
    if object_id('dbo.__sstr_test_view', 'V') is not null drop view dbo.__sstr_test_view;
    exec('create view dbo.__sstr_test_view as select 1 as Id');

    declare @result bit = $(SchemaName).table_exists('dbo.__sstr_test_view');
    exec Assert.Equals @result, 0;

    drop view dbo.__sstr_test_view;
end
go