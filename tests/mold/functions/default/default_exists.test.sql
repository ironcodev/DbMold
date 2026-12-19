-- =============================================
-- Tests for $(SchemaName).default_exists
-- =============================================

create or alter procedure dbo.default_exists_setup
as
begin
    if object_id('dbo.__sstr_def_tbl', 'U') is not null
        drop table dbo.__sstr_def_tbl;
    create table dbo.__sstr_def_tbl
    (
        Id int not null,
        WithDefault int not null DEFAULT (0),
        WithStringDefault nvarchar(50) not null DEFAULT (N'hello'),
        NoDefault int null
    );
end
go

create or alter procedure dbo.default_exists_teardown
as
begin
    if object_id('dbo.__sstr_def_tbl', 'U') is not null
        drop table dbo.__sstr_def_tbl;
end
go

-- 1. Column with default exists (presence only).
create or alter procedure sstr.default_exists_should_return_1_for_column_with_default
as
begin
    exec dbo.default_exists_setup;

    declare @result bit = $(SchemaName).default_exists(N'dbo.__sstr_def_tbl.WithDefault', null);
    exec Assert.Equals @result, 1;

    exec dbo.default_exists_teardown;
end
go

-- 2. Column without default.
create or alter procedure sstr.default_exists_should_return_0_for_column_without_default
as
begin
    exec dbo.default_exists_setup;

    declare @result bit = $(SchemaName).default_exists(N'dbo.__sstr_def_tbl.NoDefault', null);
    exec Assert.Equals @result, 0;

    exec dbo.default_exists_teardown;
end
go

-- 3. Missing table.
create or alter procedure sstr.default_exists_should_return_0_for_missing_table
as
begin
    declare @result bit = $(SchemaName).default_exists(N'dbo.__sstr_no_such_table.Col', null);
    exec Assert.Equals @result, 0;
end
go

-- 4. null input.
create or alter procedure sstr.default_exists_should_return_0_for_null_input
as
begin
    declare @result bit = $(SchemaName).default_exists(null, null);
    exec Assert.Equals @result, 0;
end
go

-- 5. Empty input.
create or alter procedure sstr.default_exists_should_return_0_for_empty_input
as
begin
    declare @result bit = $(SchemaName).default_exists(N'', null);
    exec Assert.Equals @result, 0;
end
go

-- 6. Value matches (normalized).
create or alter procedure sstr.default_exists_should_return_1_for_matching_value
as
begin
    exec dbo.default_exists_setup;

    declare @result bit = $(SchemaName).default_exists(N'dbo.__sstr_def_tbl.WithDefault', N'0');
    exec Assert.Equals @result, 1;

    exec dbo.default_exists_teardown;
end
go

-- 7. Value matches with extra parens in expected.
create or alter procedure sstr.default_exists_should_normalize_expected_value
as
begin
    exec dbo.default_exists_setup;

    declare @result bit = $(SchemaName).default_exists(N'dbo.__sstr_def_tbl.WithDefault', N'((0))');
    exec Assert.Equals @result, 1;

    exec dbo.default_exists_teardown;
end
go

-- 8. Value does not match.
create or alter procedure sstr.default_exists_should_return_0_for_non_matching_value
as
begin
    exec dbo.default_exists_setup;

    declare @result bit = $(SchemaName).default_exists(N'dbo.__sstr_def_tbl.WithDefault', N'1');
    exec Assert.Equals @result, 0;

    exec dbo.default_exists_teardown;
end
go

-- 9. String default matches.
create or alter procedure sstr.default_exists_should_handle_string_default
as
begin
    exec dbo.default_exists_setup;

    declare @result bit = $(SchemaName).default_exists(
        N'dbo.__sstr_def_tbl.WithStringDefault', N'N''hello''');
    exec Assert.Equals @result, 1;

    exec dbo.default_exists_teardown;
end
go

-- 10. Unqualified table name.
create or alter procedure sstr.default_exists_should_resolve_unqualified_table
as
begin
    exec dbo.default_exists_setup;

    declare @result bit = $(SchemaName).default_exists(N'__sstr_def_tbl.WithDefault', null);
    exec Assert.Equals @result, 1;

    exec dbo.default_exists_teardown;
end
go

-- 11. No dot in name.
create or alter procedure sstr.default_exists_should_return_0_for_name_without_dot
as
begin
    declare @result bit = $(SchemaName).default_exists(N'__sstr_def_tbl', null);
    exec Assert.Equals @result, 0;
end
go