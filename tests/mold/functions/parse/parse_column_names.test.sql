-- =============================================
-- Tests for $(SchemaName).parse_column_names
-- =============================================

create or alter procedure dbo.parse_column_names_setup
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

create or alter procedure dbo.parse_column_names_teardown
as
begin
    if object_id('dbo.__sstr_pcl_tbl1', 'U') is not null
        drop table dbo.__sstr_pcl_tbl1;
end
go

create or alter procedure sstr.parse_column_names_should_parse_single_column
as
begin
    declare @schema sysname, @table sysname, @column sysname, @ord int;

    select @schema = [schema], @table = [table],
           @column = [column], @ord = ord
    from $(SchemaName).parse_column_names(N'dbo.Child.Col1');

    exec Assert.Equals @schema, 'dbo';
    exec Assert.Equals @table,  'Child';
    exec Assert.Equals @column, 'Col1';
    exec Assert.Equals @ord,    1;
end
go

create or alter procedure sstr.parse_column_names_should_parse_composite_key
as
begin
    declare @count int = (select count(*) from $(SchemaName).parse_column_names(N'dbo.Child.(Col1,Col2,Col3)'));
    exec Assert.Equals @count, 3;

    declare @col1 sysname = (select [column] from $(SchemaName).parse_column_names(N'dbo.Child.(Col1,Col2,Col3)') where ord = 1);
    declare @col2 sysname = (select [column] from $(SchemaName).parse_column_names(N'dbo.Child.(Col1,Col2,Col3)') where ord = 2);
    declare @col3 sysname = (select [column] from $(SchemaName).parse_column_names(N'dbo.Child.(Col1,Col2,Col3)') where ord = 3);

    exec Assert.Equals @col1, 'Col1';
    exec Assert.Equals @col2, 'Col2';
    exec Assert.Equals @col3, 'Col3';
end
go

create or alter procedure sstr.parse_column_names_should_default_schema_to_dbo
as
begin
    declare @schema sysname = (select [schema] from $(SchemaName).parse_column_names(N'Child.Col1'));
    exec Assert.Equals @schema, 'dbo';
end
go

create or alter procedure sstr.parse_column_names_should_handle_quoted_table
as
begin
    declare @schema sysname, @table sysname, @column sysname;

    select @schema = [schema], @table = [table], @column = [column]
    from $(SchemaName).parse_column_names(N'[sales].[My.Table].(Col1,Col2)')
    where ord = 1;

    exec Assert.Equals @schema, 'sales';
    exec Assert.Equals @table,  'My.Table';
    exec Assert.Equals @column, 'Col1';
end
go

create or alter procedure sstr.parse_column_names_should_return_correct_object_id
as
begin
    declare @object_id int, @real_object_id int, @column sysname;

    select @object_id = [object_id], @column = [column]
    from $(SchemaName).parse_column_names(N'[sales].[My.Table].Col1')

    exec Assert.Equals @column, 'Col1', 'dummy table column';
    exec Assert.IsNull @object_id, 'dummy table object_idcol';

    exec dbo.parse_column_names_setup

    set @real_object_id = object_id('dbo.__sstr_pcl_tbl1')

    select @object_id = [object_id], @column = [column]
    from $(SchemaName).parse_column_names(N'__sstr_pcl_tbl1.Col1')

    exec Assert.Equals @column, 'Col1', 'real table column';
    exec Assert.IsNotNull @object_id, 'real table object_id not null';
    exec Assert.Equals @object_id, @real_object_id, 'real table object_id';

    exec dbo.parse_column_names_teardown
end
go

create or alter procedure sstr.parse_column_names_test_1
as
begin
    declare @info table
    (
        [object_id]		int null,
        [db] 			sysname null,
        [schema] 		sysname null,
        [table] 		sysname null,
        [column] 		sysname null,
        [real_table]	sysname null,
        [quoted_table]	$(SchemaName).object_name null,
        [quoted_column]	$(SchemaName).object_name null,
        [ord]           int null,
        [sort]          varchar(4) null,
        [sort_valid]    bit null
    )

    insert into @info
    select
        [object_id]     ,
        [db] 			,
        [schema] 		,
        [table] 		,
        [column] 		,
        [real_table]	,
        [quoted_table]	,
        [quoted_column]	,
        [ord]           ,
        [sort]          ,
        [sort_valid]
    from $(SchemaName).parse_column_names('MyTable.MyColumn')

    declare
        @object_id		int,
        @db 			sysname,
        @schema 		sysname,
        @table 		    sysname,
        @column 		sysname,
        @real_table	    sysname,
        @quoted_table	$(SchemaName).object_name,
        @quoted_column	$(SchemaName).object_name,
        @ord            int,
        @sort           varchar(4),
        @sort_valid     bit;

    select
        @object_id		= [object_id],
        @db 			= [db],
        @schema 		= [schema],
        @table 		    = [table],
        @column 		= [column],
        @real_table	    = [real_table],
        @quoted_table	= [quoted_table],
        @quoted_column	= [quoted_column],
        @ord            = [ord],
        @sort           = [sort],
        @sort_valid     = [sort_valid]
    from @info

    declare @current_db sysname = db_name()

    exec Assert.IsNull @object_id, 'object_id'
    exec Assert.Equals @db, @current_db, 'db'
    exec Assert.Equals @schema, 'dbo', 'schema'
    exec Assert.Equals @table, 'MyTable', 'table'
    exec Assert.Equals @column, 'MyColumn', 'column'
    exec Assert.Equals @ord, 1, 'ord'
    exec Assert.IsNull @sort, 'sort'
    exec Assert.IsNull @sort_valid, 'sort-valid'
end
go

create or alter procedure sstr.parse_column_names_test_2
as
begin
    declare @info table
    (
        [object_id]		int null,
        [db] 			sysname null,
        [schema] 		sysname null,
        [table] 		sysname null,
        [column] 		sysname null,
        [real_table]	sysname null,
        [quoted_table]	$(SchemaName).object_name null,
        [quoted_column]	$(SchemaName).object_name null,
        [ord]           int null,
        [sort]          varchar(4) null,
        [sort_valid]    bit null
    )

    insert into @info
    select
        [object_id]     ,
        [db] 			,
        [schema] 		,
        [table] 		,
        [column] 		,
        [real_table]	,
        [quoted_table]	,
        [quoted_column]	,
        [ord]           ,
        [sort]          ,
        [sort_valid]
    from $(SchemaName).parse_column_names('MyTable.MyColumn asc')

    declare
        @object_id		int,
        @db 			sysname,
        @schema 		sysname,
        @table 		    sysname,
        @column 		sysname,
        @real_table	    sysname,
        @quoted_table	$(SchemaName).object_name,
        @quoted_column	$(SchemaName).object_name,
        @ord           int,
        @sort           varchar(4),
        @sort_valid     bit;

    select
        @object_id		= [object_id],
        @db 			= [db],
        @schema 		= [schema],
        @table 		    = [table],
        @column 		= [column],
        @real_table	    = [real_table],
        @quoted_table	= [quoted_table],
        @quoted_column	= [quoted_column],
        @ord            = [ord],
        @sort           = [sort],
        @sort_valid     = [sort_valid]
    from @info

    declare @current_db sysname = db_name()
    
    exec Assert.IsNull @object_id, 'object_id'
    exec Assert.Equals @db, @current_db, 'db'
    exec Assert.Equals @schema, 'dbo', 'schema'
    exec Assert.Equals @table, 'MyTable', 'table'
    exec Assert.Equals @column, 'MyColumn', 'column'
    exec Assert.Equals @ord, 1, 'ord'
    exec Assert.Equals @sort, 'asc', 'sort'
    exec Assert.Equals @sort_valid, 1, 'sort-valid'
end
go

create or alter procedure sstr.parse_column_names_test_3
as
begin
    declare @info table
    (
        [object_id]		int null,
        [db] 			sysname null,
        [schema] 		sysname null,
        [table] 		sysname null,
        [column] 		sysname null,
        [real_table]	sysname null,
        [quoted_table]	$(SchemaName).object_name null,
        [quoted_column]	$(SchemaName).object_name null,
        [ord]           int null,
        [sort]          varchar(4) null,
        [sort_valid]    bit null
    )

    insert into @info
    select
        [object_id]     ,
        [db] 			,
        [schema] 		,
        [table] 		,
        [column] 		,
        [real_table]	,
        [quoted_table]	,
        [quoted_column]	,
        [ord]           ,
        [sort]          ,
        [sort_valid]
    from $(SchemaName).parse_column_names('MyTable.[MyColumn] desc')

    declare
        @object_id		int,
        @db 			sysname,
        @schema 		sysname,
        @table 		    sysname,
        @column 		sysname,
        @real_table	    sysname,
        @quoted_table	$(SchemaName).object_name,
        @quoted_column	$(SchemaName).object_name,
        @ord            int,
        @sort           varchar(4),
        @sort_valid     bit;

    select
        @object_id		= [object_id],
        @db 			= [db],
        @schema 		= [schema],
        @table 		    = [table],
        @column 		= [column],
        @real_table	    = [real_table],
        @quoted_table	= [quoted_table],
        @quoted_column	= [quoted_column],
        @ord            = [ord],
        @sort           = [sort],
        @sort_valid     = [sort_valid]
    from @info

    declare @current_db sysname = db_name()
    
    exec Assert.IsNull @object_id, 'object_id'
    exec Assert.Equals @db, @current_db, 'db'
    exec Assert.Equals @schema, 'dbo', 'schema'
    exec Assert.Equals @table, 'MyTable', 'table'
    exec Assert.Equals @column, 'MyColumn', 'column'
    exec Assert.Equals @ord, 1, 'ord'
    exec Assert.Equals @sort, 'desc', 'sort'
    exec Assert.Equals @sort_valid, 1, 'sort-valid'
end
go

create or alter procedure sstr.parse_column_names_test_4
as
begin
    declare @info table
    (
        [object_id]		int null,
        [db] 			sysname null,
        [schema] 		sysname null,
        [table] 		sysname null,
        [column] 		sysname null,
        [real_table]	sysname null,
        [quoted_table]	$(SchemaName).object_name null,
        [quoted_column]	$(SchemaName).object_name null,
        [ord]           int null,
        [sort]          varchar(4) null,
        [sort_valid]    bit null
    )

    insert into @info
    select
        [object_id]     ,
        [db] 			,
        [schema] 		,
        [table] 		,
        [column] 		,
        [real_table]	,
        [quoted_table]	,
        [quoted_column]	,
        [ord]           ,
        [sort]          ,
        [sort_valid]
    from $(SchemaName).parse_column_names('MyTable.MyColumn asc1')

    declare
        @object_id		int,
        @db 			sysname,
        @schema 		sysname,
        @table 		    sysname,
        @column 		sysname,
        @real_table	    sysname,
        @quoted_table	$(SchemaName).object_name,
        @quoted_column	$(SchemaName).object_name,
        @ord            int,
        @sort           varchar(4),
        @sort_valid     bit;

    select
        @object_id		= [object_id],
        @db 			= [db],
        @schema 		= [schema],
        @table 		    = [table],
        @column 		= [column],
        @real_table	    = [real_table],
        @quoted_table	= [quoted_table],
        @quoted_column	= [quoted_column],
        @ord            = [ord],
        @sort           = [sort],
        @sort_valid     = [sort_valid]
    from @info

    declare @current_db sysname = db_name()
    
    exec Assert.IsNull @object_id, 'object_id'
    exec Assert.Equals @db, @current_db, 'db'
    exec Assert.Equals @schema, 'dbo', 'schema'
    exec Assert.Equals @table, 'MyTable', 'table'
    exec Assert.Equals @column, 'MyColumn', 'column'
    exec Assert.Equals @ord, 1, 'ord'
    exec Assert.Equals @sort, 'asc1', 'sort'
    exec Assert.Equals @sort_valid, 0, 'sort-valid'
end
go

create or alter procedure sstr.parse_column_names_test_5
as
begin
    declare @info table
    (
        [object_id]		int null,
        [db] 			sysname null,
        [schema] 		sysname null,
        [table] 		sysname null,
        [column] 		sysname null,
        [real_table]	sysname null,
        [quoted_table]	$(SchemaName).object_name null,
        [quoted_column]	$(SchemaName).object_name null,
        [ord]           int null,
        [sort]          varchar(4) null,
        [sort_valid]    bit null
    )

    insert into @info
    select
        [object_id]     ,
        [db] 			,
        [schema] 		,
        [table] 		,
        [column] 		,
        [real_table]	,
        [quoted_table]	,
        [quoted_column]	,
        [ord]           ,
        [sort]          ,
        [sort_valid]
    from $(SchemaName).parse_column_names('MyTable(Col1,Col2 desc)')

    declare
        @object_id		int,
        @db 			sysname,
        @schema 		sysname,
        @table 		    sysname,
        @column 		sysname,
        @real_table	    sysname,
        @quoted_table	$(SchemaName).object_name,
        @quoted_column	$(SchemaName).object_name,
        @ord            int,
        @sort           varchar(4),
        @sort_valid     bit;
    declare @current_db sysname = db_name()

    select
        @object_id		= [object_id],
        @db 			= [db],
        @schema 		= [schema],
        @table 		    = [table],
        @column 		= [column],
        @real_table	    = [real_table],
        @quoted_table	= [quoted_table],
        @quoted_column	= [quoted_column],
        @ord            = [ord],
        @sort           = [sort],
        @sort_valid     = [sort_valid]
    from @info where [ord] = 1

    exec Assert.IsNull @object_id, 'object_id'
    exec Assert.Equals @db, @current_db, 'db'
    exec Assert.Equals @schema, 'dbo', 'schema'
    exec Assert.Equals @table, 'MyTable', 'table'
    exec Assert.Equals @column, 'Col1', 'column'
    exec Assert.Equals @ord, 1, 'ord'
    exec Assert.Equals @sort, 'asc', 'sort'
    exec Assert.Equals @sort_valid, 1, 'sort-valid'

    -- ==============================
    select
        @object_id		= [object_id],
        @db 			= [db],
        @schema 		= [schema],
        @table 		    = [table],
        @column 		= [column],
        @real_table	    = [real_table],
        @quoted_table	= [quoted_table],
        @quoted_column	= [quoted_column],
        @ord            = [ord],
        @sort           = [sort],
        @sort_valid     = [sort_valid]
    from @info where [ord] = 2

    exec Assert.IsNull @object_id, 'object_id'
    exec Assert.Equals @db, @current_db, 'db'
    exec Assert.Equals @schema, 'dbo', 'schema'
    exec Assert.Equals @table, 'MyTable', 'table'
    exec Assert.Equals @column, 'Col2', 'column'
    exec Assert.Equals @ord, 2, 'ord'
    exec Assert.Equals @sort, 'desc', 'sort'
    exec Assert.Equals @sort_valid, 1, 'sort-valid'
end
go

