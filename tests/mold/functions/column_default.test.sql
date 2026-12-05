-- =============================================
-- Tests for $(SchemaName).column_default
-- =============================================

create or alter procedure dbo.column_default_setup
as
begin
    if object_id('dbo.__sstr_gd_tbl', 'U') is not null
        drop table dbo.__sstr_gd_tbl;
    create table dbo.__sstr_gd_tbl
    (
        Id int not null,
        WithDefault int not null DEFAULT (0),
        WithStringDefault nvarchar(50) not null DEFAULT (N'hello'),
        NoDefault int null
    );
end
go

create or alter procedure dbo.column_default_teardown
as
begin
    if object_id('dbo.__sstr_gd_tbl', 'U') is not null
        drop table dbo.__sstr_gd_tbl;
end
go

-- 1. Numeric default.
create or alter procedure sstr.column_default_should_return_numeric_default
as
begin
    exec dbo.column_default_setup;

    declare @result nvarchar(4000) =
        cast($(SchemaName).column_default(N'dbo.__sstr_gd_tbl.WithDefault') as nvarchar(4000));
    exec Assert.IsNotNull @result;

    declare @normalized nvarchar(4000) =
        $(SchemaName)._normalize_default(@result);
    exec Assert.Equals @normalized, '0';

    exec dbo.column_default_teardown;
end
go

-- 2. String default.
create or alter procedure sstr.column_default_should_return_string_default
as
begin
    exec dbo.column_default_setup;

    declare @result nvarchar(4000) =
        cast($(SchemaName).column_default(N'dbo.__sstr_gd_tbl.WithStringDefault') as nvarchar(4000));
    exec Assert.IsNotNull @result;

    declare @normalized nvarchar(4000) =
        $(SchemaName)._normalize_default(@result);
    exec Assert.Equals @normalized, 'N''hello''';

    exec dbo.column_default_teardown;
end
go

-- 3. No default.
create or alter procedure sstr.column_default_should_return_null_for_no_default
as
begin
    exec dbo.column_default_setup;

    declare @result nvarchar(4000) =
        cast($(SchemaName).column_default(N'dbo.__sstr_gd_tbl.NoDefault') as nvarchar(4000));
    exec Assert.IsNull @result;

    exec dbo.column_default_teardown;
end
go

-- 4. Missing table.
create or alter procedure sstr.column_default_should_return_null_for_missing_table
as
begin
    declare @result nvarchar(4000) =
        cast($(SchemaName).column_default(N'dbo.__sstr_no_such_table.Col') as nvarchar(4000));
    exec Assert.IsNull @result;
end
go

-- 5. Missing column.
create or alter procedure sstr.column_default_should_return_null_for_missing_column
as
begin
    exec dbo.column_default_setup;

    declare @result nvarchar(4000) =
        cast($(SchemaName).column_default(N'dbo.__sstr_gd_tbl.NoSuchColumn') as nvarchar(4000));
    exec Assert.IsNull @result;

    exec dbo.column_default_teardown;
end
go

-- 6. null input.
create or alter procedure sstr.column_default_should_return_null_for_null_input
as
begin
    declare @result nvarchar(4000) =
        cast($(SchemaName).column_default(null) as nvarchar(4000));
    exec Assert.IsNull @result;
end
go

-- 7. Empty input.
create or alter procedure sstr.column_default_should_return_null_for_empty_input
as
begin
    declare @result nvarchar(4000) =
        cast($(SchemaName).column_default(N'') as nvarchar(4000));
    exec Assert.IsNull @result;
end
go

-- 8. Unqualified table name.
create or alter procedure sstr.column_default_should_resolve_unqualified_table
as
begin
    exec dbo.column_default_setup;

    declare @result nvarchar(4000) =
        cast($(SchemaName).column_default(N'__sstr_gd_tbl.WithDefault') as nvarchar(4000));
    exec Assert.IsNotNull @result;

    exec dbo.column_default_teardown;
end
go

-- 9. Name without dot.
create or alter procedure sstr.column_default_should_return_null_for_name_without_dot
as
begin
    declare @result nvarchar(4000) =
        cast($(SchemaName).column_default(N'__sstr_gd_tbl') as nvarchar(4000));
    exec Assert.IsNull @result;
end
go