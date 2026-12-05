-- =============================================
-- Tests for $(SchemaName).parse_column_list
-- =============================================

create or alter procedure dbo.parse_column_list_setup
as
begin
    -- Drop tables from previous runs.
    if object_id('dbo.__sstr_pcl_tbl1', 'U') is not null
        drop table dbo.__sstr_pcl_tbl1;

    create table dbo.__sstr_pcl_tbl1
    (
        Id int not null primary key,
        Name nvarchar(50) null
    );
end
go

create or alter procedure dbo.parse_column_list_teardown
as
begin
    if object_id('dbo.__sstr_pcl_tbl1', 'U') is not null
        drop table dbo.__sstr_pcl_tbl1;
end
go

create or alter procedure sstr.parse_column_list_should_parse_single_column
as
begin
    declare @schema sysname, @table sysname, @column sysname, @ord int;

    select @schema = [schema], @table = [table],
           @column = [column], @ord = ord
    from $(SchemaName).parse_column_list(N'dbo.Child.Col1');

    exec Assert.Equals @schema, 'dbo';
    exec Assert.Equals @table,  'Child';
    exec Assert.Equals @column, 'Col1';
    exec Assert.Equals @ord,    1;
end
go

create or alter procedure sstr.parse_column_list_should_parse_composite_key
as
begin
    declare @count int = (select count(*) from $(SchemaName).parse_column_list(N'dbo.Child.(Col1,Col2,Col3)'));
    exec Assert.Equals @count, 3;

    declare @col1 sysname = (select [column] from $(SchemaName).parse_column_list(N'dbo.Child.(Col1,Col2,Col3)') where ord = 1);
    declare @col2 sysname = (select [column] from $(SchemaName).parse_column_list(N'dbo.Child.(Col1,Col2,Col3)') where ord = 2);
    declare @col3 sysname = (select [column] from $(SchemaName).parse_column_list(N'dbo.Child.(Col1,Col2,Col3)') where ord = 3);

    exec Assert.Equals @col1, 'Col1';
    exec Assert.Equals @col2, 'Col2';
    exec Assert.Equals @col3, 'Col3';
end
go

create or alter procedure sstr.parse_column_list_should_default_schema_to_dbo
as
begin
    declare @schema sysname = (select [schema] from $(SchemaName).parse_column_list(N'Child.Col1'));
    exec Assert.Equals @schema, 'dbo';
end
go

create or alter procedure sstr.parse_column_list_should_handle_quoted_table
as
begin
    declare @schema sysname, @table sysname, @column sysname;

    select @schema = [schema], @table = [table], @column = [column]
    from $(SchemaName).parse_column_list(N'[sales].[My.Table].(Col1,Col2)')
    where ord = 1;

    exec Assert.Equals @schema, 'sales';
    exec Assert.Equals @table,  'My.Table';
    exec Assert.Equals @column, 'Col1';
end
go

create or alter procedure sstr.parse_column_list_should_return_correct_object_id
as
begin
    declare @object_id int, @real_object_id int, @column sysname;

    select @object_id = [object_id], @column = [column]
    from $(SchemaName).parse_column_list(N'[sales].[My.Table].Col1')

    exec Assert.Equals @column, 'Col1', 'dummy table column';
    exec Assert.IsNull @object_id, 'dummy table object_idcol';

    exec dbo.parse_column_list_setup

    set @real_object_id = object_id('dbo.__sstr_pcl_tbl1')

    select @object_id = [object_id], @column = [column]
    from $(SchemaName).parse_column_list(N'__sstr_pcl_tbl1.Col1')

    exec Assert.Equals @column, 'Col1', 'real table column';
    exec Assert.IsNotNull @object_id, 'real table object_id not null';
    exec Assert.Equals @object_id, @real_object_id, 'real table object_id';

    exec dbo.parse_column_list_teardown
end
go