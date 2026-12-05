set ansi_nulls on
go

set quoted_identifier on
go
-- =============================================
-- Tests for column property functions
-- =============================================

create or alter procedure dbo.column_api_setup
as
begin
    if object_id('dbo.__sstr_cp_tbl', 'U') is not null
        drop table dbo.__sstr_cp_tbl;
    
    create table dbo.__sstr_cp_tbl
    (
        Id int not null IDENTITY(1,1),
        Name nvarchar(100) not null,
        Code varchar(50) null,
        Price decimal(18,2) null,
        Description nvarchar(max) null,
        SparseCol int SPARSE null,
        XmlCol xml null,
        ComputedCol as (Price * 2),
        GuidCol uniqueidentifier ROWGUIDCOL not null UNIQUE,
        Blob varbinary(max) FILESTREAM null
    );

    exec sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Identifier',
        @level0type = N'schema', @level0name = N'dbo',
        @level1type = N'table',  @level1name = N'__sstr_cp_tbl',
        @level2type = N'COLUMN', @level2name = N'Id';

    -- single fk constraint scneario
    if object_id('dbo.__sstr_cp_detail', 'U') is not null
        drop table dbo.__sstr_cp_detail;
    if object_id('dbo.__sstr_cp_master', 'U') is not null
        drop table dbo.__sstr_cp_master;

    create table dbo.__sstr_cp_master
    (
        Id int not null IDENTITY(1,1) PRIMARY KEY,
        Name nvarchar(100) not null DEFAULT (N'unknown')
    );

    create table dbo.__sstr_cp_detail
    (
        ChildId  int not null constraint PK_gci_detail PRIMARY KEY,
        ParentId int null constraint FK_gci_detail_ChildId
                        FOREIGN KEY REFERENCES dbo.__sstr_cp_master(Id)
    );

    -- multi fk scenario
    if object_id('dbo.__sstr_cp_parent_a', 'U') is not null
        drop table dbo.__sstr_cp_parent_a;
    if object_id('dbo.__sstr_cp_parent_b', 'U') is not null
        drop table dbo.__sstr_cp_parent_b;

    create table dbo.__sstr_cp_parent_a
    (
        Id int not null constraint PK_gci_parent_a PRIMARY KEY
    );

    create table dbo.__sstr_cp_parent_b
    (
        Id int not null constraint PK_gci_parent_b PRIMARY KEY
    );

    if object_id('dbo.__sstr_cp_multi_fk', 'U') is not null
        drop table dbo.__sstr_cp_multi_fk;

    create table dbo.__sstr_cp_multi_fk
    (
        RefId int null
            constraint FK_gci_multi_fk_a FOREIGN KEY REFERENCES dbo.__sstr_cp_parent_a(Id),
            constraint FK_gci_multi_fk_b FOREIGN KEY (RefId) REFERENCES dbo.__sstr_cp_parent_b(Id)
    );
end
go

create or alter procedure dbo.column_api_teardown
as
begin
    if object_id('dbo.__sstr_cp_tbl', 'U') is not null
        drop table dbo.__sstr_cp_tbl;
    
    if object_id('dbo.__sstr_cp_detail', 'U') is not null
        drop table dbo.__sstr_cp_detail;
    if object_id('dbo.__sstr_cp_master', 'U') is not null
        drop table dbo.__sstr_cp_master;

    if object_id('dbo.__sstr_cp_multi_fk', 'U') is not null
        drop table dbo.__sstr_cp_multi_fk;
    if object_id('dbo.__sstr_cp_parent_a', 'U') is not null
        drop table dbo.__sstr_cp_parent_a;
    if object_id('dbo.__sstr_cp_parent_b', 'U') is not null
        drop table dbo.__sstr_cp_parent_b;
end
go

-- =============================================
-- is_nullable
-- =============================================

create or alter procedure sstr.column_api_is_nullable_should_return_0_for_not_null
as
begin
    exec dbo.column_api_setup;
    declare @r bit = $(SchemaName).is_nullable(N'dbo.__sstr_cp_tbl.Id');
    exec Assert.Equals @r, 0;
    exec dbo.column_api_teardown;
end
go

create or alter procedure sstr.column_api_is_nullable_should_return_1_for_nullable
as
begin
    exec dbo.column_api_setup;
    declare @r bit = $(SchemaName).is_nullable(N'dbo.__sstr_cp_tbl.Price');
    exec Assert.Equals @r, 1;
    exec dbo.column_api_teardown;
end
go

-- =============================================
-- is_identity
-- =============================================

create or alter procedure sstr.column_api_is_identity_should_return_1_for_identity
as
begin
    exec dbo.column_api_setup;
    declare @r bit = $(SchemaName).is_identity(N'dbo.__sstr_cp_tbl.Id');
    exec Assert.Equals @r, 1;
    exec dbo.column_api_teardown;
end
go

create or alter procedure sstr.column_api_is_identity_should_return_0_for_non_identity
as
begin
    exec dbo.column_api_setup;
    declare @r bit = $(SchemaName).is_identity(N'dbo.__sstr_cp_tbl.Name');
    exec Assert.Equals @r, 0;
    exec dbo.column_api_teardown;
end
go

-- =============================================
-- is_sparse
-- =============================================

create or alter procedure sstr.column_api_is_sparse_should_return_1_for_sparse
as
begin
    exec dbo.column_api_setup;
    declare @r bit = $(SchemaName).is_sparse(N'dbo.__sstr_cp_tbl.SparseCol');
    exec Assert.Equals @r, 1;
    exec dbo.column_api_teardown;
end
go

create or alter procedure sstr.column_api_is_sparse_should_return_0_for_non_sparse
as
begin
    exec dbo.column_api_setup;
    declare @r bit = $(SchemaName).is_sparse(N'dbo.__sstr_cp_tbl.Name');
    exec Assert.Equals @r, 0;
    exec dbo.column_api_teardown;
end
go

-- =============================================
-- is_computed
-- =============================================

create or alter procedure sstr.column_api_is_computed_should_return_1_for_computed
as
begin
    exec dbo.column_api_setup;
    declare @r bit = $(SchemaName).is_computed(N'dbo.__sstr_cp_tbl.ComputedCol');
    exec Assert.Equals @r, 1;
    exec dbo.column_api_teardown;
end
go

create or alter procedure sstr.column_api_is_computed_should_return_0_for_non_computed
as
begin
    exec dbo.column_api_setup;
    declare @r bit = $(SchemaName).is_computed(N'dbo.__sstr_cp_tbl.Name');
    exec Assert.Equals @r, 0;
    exec dbo.column_api_teardown;
end
go

-- =============================================
-- is_filestream
-- =============================================

create or alter procedure sstr.column_api_is_filestream_should_return_1_for_filestream
as
begin
    exec dbo.column_api_setup;
    declare @r bit = $(SchemaName).is_filestream(N'dbo.__sstr_cp_tbl.Blob');
    exec Assert.Equals @r, 1;
    exec dbo.column_api_teardown;
end
go

create or alter procedure sstr.column_api_is_filestream_should_return_0_for_non_filestream
as
begin
    exec dbo.column_api_setup;
    declare @r bit = $(SchemaName).is_filestream(N'dbo.__sstr_cp_tbl.Name');
    exec Assert.Equals @r, 0;
    exec dbo.column_api_teardown;
end
go

-- =============================================
-- is_xml
-- =============================================

create or alter procedure sstr.column_api_is_xml_should_return_1_for_xml
as
begin
    exec dbo.column_api_setup;
    declare @r bit = $(SchemaName).is_xml(N'dbo.__sstr_cp_tbl.XmlCol');
    exec Assert.Equals @r, 1;
    exec dbo.column_api_teardown;
end
go

create or alter procedure sstr.column_api_is_xml_should_return_0_for_non_xml
as
begin
    exec dbo.column_api_setup;
    declare @r bit = $(SchemaName).is_xml(N'dbo.__sstr_cp_tbl.Name');
    exec Assert.Equals @r, 0;
    exec dbo.column_api_teardown;
end
go

-- =============================================
-- is_rowguidcol
-- =============================================

create or alter procedure sstr.column_api_is_rowguidcol_should_return_1_for_rowguidcol
as
begin
    exec dbo.column_api_setup;
    declare @r bit = $(SchemaName).is_rowguidcol(N'dbo.__sstr_cp_tbl.GuidCol');
    exec Assert.Equals @r, 1;
    exec dbo.column_api_teardown;
end
go

create or alter procedure sstr.column_api_is_rowguidcol_should_return_0_for_non_rowguidcol
as
begin
    exec dbo.column_api_setup;
    declare @r bit = $(SchemaName).is_rowguidcol(N'dbo.__sstr_cp_tbl.Name');
    exec Assert.Equals @r, 0;
    exec dbo.column_api_teardown;
end
go

-- =============================================
-- column_typename
-- =============================================

create or alter procedure sstr.column_api_column_typename_should_return_int
as
begin
    exec dbo.column_api_setup;
    declare @r sysname = $(SchemaName).column_typename(N'dbo.__sstr_cp_tbl.Id');
    exec Assert.Equals @r, 'int';
    exec dbo.column_api_teardown;
end
go

create or alter procedure sstr.column_api_column_typename_should_return_nvarchar
as
begin
    exec dbo.column_api_setup;
    declare @r sysname = $(SchemaName).column_typename(N'dbo.__sstr_cp_tbl.Name');
    exec Assert.Equals @r, 'nvarchar';
    exec dbo.column_api_teardown;
end
go

create or alter procedure sstr.column_api_column_typename_should_return_null_for_missing
as
begin
    declare @r sysname = $(SchemaName).column_typename(N'dbo.__sstr_no_such_table.Col');
    exec Assert.IsNull @r;
end
go

-- =============================================
-- column_collation
-- =============================================

create or alter procedure sstr.column_api_column_collation_should_return_collation_for_string
as
begin
    exec dbo.column_api_setup;
    declare @r sysname = $(SchemaName).column_collation(N'dbo.__sstr_cp_tbl.Name');
    exec Assert.IsNotNull @r;
    exec dbo.column_api_teardown;
end
go

create or alter procedure sstr.column_api_column_collation_should_return_null_for_int
as
begin
    exec dbo.column_api_setup;
    declare @r sysname = $(SchemaName).column_collation(N'dbo.__sstr_cp_tbl.Id');
    exec Assert.IsNull @r;
    exec dbo.column_api_teardown;
end
go

-- =============================================
-- column_desc
-- =============================================

create or alter procedure sstr.column_api_column_desc_should_return_description
as
begin
    exec dbo.column_api_setup;
    declare @r nvarchar(4000) = cast($(SchemaName).column_desc(N'dbo.__sstr_cp_tbl.Id') as nvarchar(4000));
    exec Assert.Equals @r, 'Identifier';
    exec dbo.column_api_teardown;
end
go

create or alter procedure sstr.column_api_column_desc_should_return_null_for_no_description
as
begin
    exec dbo.column_api_setup;
    declare @r nvarchar(4000) = cast($(SchemaName).column_desc(N'dbo.__sstr_cp_tbl.Name') as nvarchar(4000));
    exec Assert.IsNull @r;
    exec dbo.column_api_teardown;
end
go

-- =============================================
-- column_scale / column_precision
-- =============================================

create or alter procedure sstr.column_api_column_scale_should_return_scale_for_decimal
as
begin
    exec dbo.column_api_setup;
    declare @r tinyint = $(SchemaName).column_scale(N'dbo.__sstr_cp_tbl.Price');
    exec Assert.Equals @r, 2;
    exec dbo.column_api_teardown;
end
go

create or alter procedure sstr.column_api_column_precision_should_return_precision_for_decimal
as
begin
    exec dbo.column_api_setup;
    declare @r tinyint = $(SchemaName).column_precision(N'dbo.__sstr_cp_tbl.Price');
    exec Assert.Equals @r, 18;
    exec dbo.column_api_teardown;
end
go

-- =============================================
-- column_formula
-- =============================================

create or alter procedure sstr.column_api_column_formula_should_return_computed_definition
as
begin
    exec dbo.column_api_setup;
    declare @r nvarchar(4000) = cast($(SchemaName).column_formula(N'dbo.__sstr_cp_tbl.ComputedCol') as nvarchar(4000));
    exec Assert.IsNotNull @r;
    exec dbo.column_api_teardown;
end
go

create or alter procedure sstr.column_api_column_formula_should_return_null_for_non_computed
as
begin
    exec dbo.column_api_setup;
    declare @r nvarchar(4000) = cast($(SchemaName).column_formula(N'dbo.__sstr_cp_tbl.Name') as nvarchar(4000));
    exec Assert.IsNull @r;
    exec dbo.column_api_teardown;
end
go

-- =============================================
-- column_max_length
-- =============================================

create or alter procedure sstr.column_api_column_length_should_return_200_for_nvarchar_100
as
begin
    exec dbo.column_api_setup;
    declare @r int = $(SchemaName).column_max_length(N'dbo.__sstr_cp_tbl.Name');
    exec Assert.Equals @r, 200;
    exec dbo.column_api_teardown;
end
go

create or alter procedure sstr.column_api_column_length_should_return_50_for_varchar_50
as
begin
    exec dbo.column_api_setup;
    declare @r int = $(SchemaName).column_max_length(N'dbo.__sstr_cp_tbl.Code');
    exec Assert.Equals @r, 50;
    exec dbo.column_api_teardown;
end
go

-- =============================================
-- column_length
-- =============================================

create or alter procedure sstr.column_api_column_size_should_return_100_for_nvarchar_100
as
begin
    exec dbo.column_api_setup;
    declare @r int = $(SchemaName).column_length(N'dbo.__sstr_cp_tbl.Name');
    exec Assert.Equals @r, 100;
    exec dbo.column_api_teardown;
end
go

create or alter procedure sstr.column_api_column_size_should_return_50_for_varchar_50
as
begin
    exec dbo.column_api_setup;
    declare @r int = $(SchemaName).column_length(N'dbo.__sstr_cp_tbl.Code');
    exec Assert.Equals @r, 50;
    exec dbo.column_api_teardown;
end
go

create or alter procedure sstr.column_api_column_size_should_return_0_for_int
as
begin
    exec dbo.column_api_setup;
    declare @r int = $(SchemaName).column_length(N'dbo.__sstr_cp_tbl.Id');
    exec Assert.Equals @r, 0;
    exec dbo.column_api_teardown;
end
go

-- =============================================
-- column_type_info (TVF)
-- =============================================

create or alter procedure sstr.column_api_column_type_should_return_int_info
as
begin
    exec dbo.column_api_setup;

    declare @type sysname, @user_type_id int, @system_type_id int;
    select
        @type = type_name,
        @user_type_id = user_type_id,
        @system_type_id = system_type_id
    from $(SchemaName).column_type_info(N'dbo.__sstr_cp_tbl.Id');

    exec Assert.Equals @type, 'int';
    exec Assert.Equals @system_type_id, 56;          -- int = 56
    exec Assert.Equals @user_type_id, 56;
    exec Assert.Equals @system_type_id, 56;

    exec dbo.column_api_teardown;
end
go

create or alter procedure sstr.column_api_column_type_should_return_empty_for_missing
as
begin
    declare @count int =
        (select count(*) from $(SchemaName).column_type_info(N'dbo.__sstr_no_such_table.Col'));
    exec Assert.Equals @count, 0;
end
go

create or alter procedure sstr.column_api_multi_fk_column_returns_one_row_in_non_column_fk_name_apis
as
begin
    exec dbo.column_api_setup;

    declare @raised_error bit = 1
    declare @bool_value bit
    declare @int_value int
    declare @str_value nvarchar(4000)
    declare @has_comma bit
    declare @label varchar(100)

    begin try
        set @bool_value = $(SchemaName).is_nullable(N'dbo.__sstr_cp_multi_fk.RefId');
        set @bool_value = $(SchemaName).is_identity(N'dbo.__sstr_cp_multi_fk.RefId');
        set @bool_value = $(SchemaName).is_sparse(N'dbo.__sstr_cp_multi_fk.RefId');
        set @bool_value = $(SchemaName).is_computed(N'dbo.__sstr_cp_multi_fk.RefId');
        set @bool_value = $(SchemaName).is_filestream(N'dbo.__sstr_cp_multi_fk.RefId');
        set @bool_value = $(SchemaName).is_xml(N'dbo.__sstr_cp_multi_fk.RefId');
        set @bool_value = $(SchemaName).is_rowguidcol(N'dbo.__sstr_cp_multi_fk.RefId');
        set @str_value = $(SchemaName).column_typename(N'dbo.__sstr_cp_multi_fk.RefId');
        set @str_value = $(SchemaName).column_collation(N'dbo.__sstr_cp_multi_fk.RefId');
        set @str_value = $(SchemaName).column_desc(N'dbo.__sstr_cp_multi_fk.RefId');
        set @int_value = $(SchemaName).column_scale(N'dbo.__sstr_cp_multi_fk.RefId');
        set @int_value = $(SchemaName).column_precision(N'dbo.__sstr_cp_multi_fk.RefId');
        set @str_value = $(SchemaName).column_formula(N'dbo.__sstr_cp_multi_fk.RefId');
        set @bool_value = $(SchemaName).is_primary_key(N'dbo.__sstr_cp_multi_fk.RefId');
        set @bool_value = $(SchemaName).is_foreign_key(N'dbo.__sstr_cp_multi_fk.RefId');

        set @str_value = $(SchemaName).column_parent(N'dbo.__sstr_cp_multi_fk.RefId');
        set @has_comma = case when charindex(',', @str_value) = 0 then 0 else 1 end
        set @label = 'column_parent: ' + @str_value

        exec Assert.IsTrue @has_comma

        set @str_value = $(SchemaName).column_fk_name(N'dbo.__sstr_cp_multi_fk.RefId');
        set @has_comma = case when charindex(',', @str_value) = 0 then 0 else 1 end
        set @label = 'column_fk_name: ' + @str_value

        exec Assert.IsTrue @has_comma
        
        set @str_value = $(SchemaName).column_pk_name(N'dbo.__sstr_cp_multi_fk.RefId');
        set @int_value = $(SchemaName).column_max_length(N'dbo.__sstr_cp_multi_fk.RefId');
        set @int_value = $(SchemaName).column_length(N'dbo.__sstr_cp_multi_fk.RefId');

        set @raised_error = 0
    end try
    begin catch
        set @label = @label + ' ' + error_message()
        set @raised_error = 1
    end catch

    exec Assert.IsFalse @raised_error, @label;

    exec dbo.column_api_teardown;
end
go