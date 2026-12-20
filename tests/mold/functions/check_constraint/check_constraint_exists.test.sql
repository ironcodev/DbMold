-- =============================================
-- Tests for $(SchemaName).check_constraint_exists
-- =============================================

create or alter procedure dbo.check_constraint_exists_setup
as
begin
    if object_id('dbo.__sstr_ckex_plain_tbl', 'U') is not null
        drop table dbo.__sstr_ckex_plain_tbl;

    if object_id('dbo.__sstr_ckex_fmt_tbl', 'U') is not null
        drop table dbo.__sstr_ckex_fmt_tbl;

    if object_id('dbo.__sstr_ckex_tbl', 'U') is not null
        drop table dbo.__sstr_ckex_tbl;

    -- Has two check constraints: CK_ckex_age (plain) and CK_ckex_price
    -- (not for replication).
    create table dbo.__sstr_ckex_tbl
    (
        Id    int           not null,
        Age   int           null,
        Price int           null,
        constraint CK_ckex_age   check (Age >= 0),
        constraint CK_ckex_price check not for replication (Price > 0)
    );

    -- Has no check constraint, only a default and a foreign key.
    create table dbo.__sstr_ckex_plain_tbl
    (
        Id       int not null primary key,
        ParentId int null
            constraint DF_ckex_parent default (0)
            constraint FK_ckex_parent foreign key references dbo.__sstr_ckex_plain_tbl (Id)
    );

    -- SQL Server stores this definition bracketed and parenthesized
    -- ("([Value]%(2)=(0))") while the test passes the raw "Value % 2 = 0"
    -- form, so matching proves structural normalization.
    create table dbo.__sstr_ckex_fmt_tbl
    (
        Id    int not null,
        Value int null,
        constraint CK_ckex_fmt check ((Value % 2) = 0)
    );
end
go

create or alter procedure dbo.check_constraint_exists_teardown
as
begin
    if object_id('dbo.__sstr_ckex_plain_tbl', 'U') is not null
        drop table dbo.__sstr_ckex_plain_tbl;

    if object_id('dbo.__sstr_ckex_fmt_tbl', 'U') is not null
        drop table dbo.__sstr_ckex_fmt_tbl;

    if object_id('dbo.__sstr_ckex_tbl', 'U') is not null
        drop table dbo.__sstr_ckex_tbl;
end
go

-- 1. Returns 1 for an existing check constraint (by name).
create or alter procedure sstr.check_constraint_exists_should_return_1_for_existing_constraint
as
begin
    exec dbo.check_constraint_exists_setup;

    declare @result bit = $(SchemaName).check_constraint_exists(N'dbo.__sstr_ckex_tbl', null);
    exec Assert.Equals @result, 1;

    set @result = $(SchemaName).check_constraint_exists(N'CK_ckex_age', null);
    exec Assert.Equals @result, 1;

    exec dbo.check_constraint_exists_teardown;
end
go

-- 2. Returns 0 for a missing check-constraint name.
create or alter procedure sstr.check_constraint_exists_should_return_0_for_missing_name
as
begin
    exec dbo.check_constraint_exists_setup;

    declare @result bit = $(SchemaName).check_constraint_exists(N'dbo.__sstr_ckex_tbl1', null);
    exec Assert.Equals @result, 0;

    set @result = $(SchemaName).check_constraint_exists(N'CK_no_such', null);
    exec Assert.Equals @result, 0;

    exec dbo.check_constraint_exists_teardown;
end
go

-- 3. Returns 1 for a check constraint matching the raw definition.
create or alter procedure sstr.check_constraint_exists_should_match_by_definition
as
begin
    exec dbo.check_constraint_exists_setup;

    declare @plain bit = $(SchemaName).check_constraint_exists(N'dbo.__sstr_ckex_tbl', N'Age >= 0');
    exec Assert.Equals @plain, 1;

    -- Stored form is "([Value]%(2)=(0))"; the raw form omits brackets,
    -- parentheses and spaces.
    declare @fmt bit = $(SchemaName).check_constraint_exists(N'dbo.__sstr_ckex_fmt_tbl', N'Value % 2 = 0');
    exec Assert.Equals @fmt, 1;

    exec dbo.check_constraint_exists_teardown;
end
go

-- 3.1. Returns 1 for a check constraint matching the raw definition.
create or alter procedure sstr.check_constraint_exists_should_match_by_column_and_definition
as
begin
    exec dbo.check_constraint_exists_setup;

    declare @plain bit = $(SchemaName).check_constraint_exists(N'dbo.__sstr_ckex_tbl.Age', N'Age >= 0');
    exec Assert.Equals @plain, 1;

    -- Stored form is "([Value]%(2)=(0))"; the raw form omits brackets,
    -- parentheses and spaces.
    declare @fmt bit = $(SchemaName).check_constraint_exists(N'dbo.__sstr_ckex_fmt_tbl.Value', N'Value % 2 = 0');
    exec Assert.Equals @fmt, 1;

    exec dbo.check_constraint_exists_teardown;
end
go

-- 4. Returns 0 for a definition that matches no check constraint.
create or alter procedure sstr.check_constraint_exists_should_return_0_for_wrong_definition
as
begin
    exec dbo.check_constraint_exists_setup;

    declare @result bit = $(SchemaName).check_constraint_exists(N'dbo.__sstr_ckex_tbl', N'Age > 0');
    exec Assert.Equals @result, 0;

    exec dbo.check_constraint_exists_teardown;
end
go

-- 4.1. Returns 0 for a definition that matches no check constraint.
create or alter procedure sstr.check_constraint_exists_should_return_0_for_column_and_wrong_definition
as
begin
    exec dbo.check_constraint_exists_setup;

    declare @result bit = $(SchemaName).check_constraint_exists(N'dbo.__sstr_ckex_tbl.Age', N'Age > 0');
    exec Assert.Equals @result, 0;

    exec dbo.check_constraint_exists_teardown;
end
go

-- 5. Name + definition both match the same constraint -> 1.
create or alter procedure sstr.check_constraint_exists_should_combine_table_name_and_definition
as
begin
    exec dbo.check_constraint_exists_setup;

    declare @result bit = $(SchemaName).check_constraint_exists(N'dbo.__sstr_ckex_tbl', N'Age >= 0');
    exec Assert.Equals @result, 1;

    exec dbo.check_constraint_exists_teardown;
end
go

-- 5.1. Name + definition both match the same constraint -> 1.
create or alter procedure sstr.check_constraint_exists_should_combine_column_name_and_definition
as
begin
    exec dbo.check_constraint_exists_setup;

    declare @result bit = $(SchemaName).check_constraint_exists(N'dbo.__sstr_ckex_tbl.Age', N'Age >= 0');
    exec Assert.Equals @result, 1;

    exec dbo.check_constraint_exists_teardown;
end
go

-- 5.1. Name + definition both match the same constraint -> 1.
create or alter procedure sstr.check_constraint_exists_should_combine_constraint_name_and_definition
as
begin
    exec dbo.check_constraint_exists_setup;

    declare @result bit = $(SchemaName).check_constraint_exists(N'CK_ckex_Age', N'Age >= 0');
    exec Assert.Equals @result, 1;

    exec dbo.check_constraint_exists_teardown;
end
go

-- 6. Name + definition disagree -> 0.
create or alter procedure sstr.check_constraint_exists_should_return_0_when_filters_disagree1
as
begin
    exec dbo.check_constraint_exists_setup;

    declare @result bit = $(SchemaName).check_constraint_exists(N'dbo.__sstr_ckex_fmt_tbl', N'Price > 0');
    exec Assert.Equals @result, 0;

    exec dbo.check_constraint_exists_teardown;
end
go

-- 6.1. Name + definition disagree -> 0.
create or alter procedure sstr.check_constraint_exists_should_return_0_when_filters_disagree2
as
begin
    exec dbo.check_constraint_exists_setup;

    declare @result bit = $(SchemaName).check_constraint_exists(N'dbo.CK_ckex_age', N'Price > 0');
    exec Assert.Equals @result, 0;

    exec dbo.check_constraint_exists_teardown;
end
go

-- 7. No filters -> 1 when the table has a check constraint.
create or alter procedure sstr.check_constraint_exists_should_return_1_when_table_has_any_constraint
as
begin
    exec dbo.check_constraint_exists_setup;

    declare @result bit = $(SchemaName).check_constraint_exists(N'dbo.__sstr_ckex_tbl', null);
    exec Assert.Equals @result, 1;

    exec dbo.check_constraint_exists_teardown;
end
go

-- 8. No filters -> 0 when the table has no check constraint.
create or alter procedure sstr.check_constraint_exists_should_return_0_when_table_has_none
as
begin
    exec dbo.check_constraint_exists_setup;

    declare @result bit = $(SchemaName).check_constraint_exists(N'dbo.__sstr_ckex_plain_tbl', null);
    exec Assert.Equals @result, 0;

    exec dbo.check_constraint_exists_teardown;
end
go

-- 9. Returns 0 for a null, empty or whitespace-only table name.
create or alter procedure sstr.check_constraint_exists_should_return_0_for_null_or_empty_table
as
begin
    declare @null_table bit = $(SchemaName).check_constraint_exists(null, null);
    exec Assert.Equals @null_table, 0;

    declare @empty_table bit = $(SchemaName).check_constraint_exists(N'', null);
    exec Assert.Equals @empty_table, 0;

    declare @blank_table bit = $(SchemaName).check_constraint_exists(N'   ', null);
    exec Assert.Equals @blank_table, 0;
end
go

-- 10. Returns 0 for a missing table.
create or alter procedure sstr.check_constraint_exists_should_return_0_for_missing_table1
as
begin
    declare @result bit = $(SchemaName).check_constraint_exists(N'dbo.__sstr_no_table', null);
    exec Assert.Equals @result, 0;
end
go

-- 10.1. Returns 0 for a missing table.
create or alter procedure sstr.check_constraint_exists_should_return_0_for_missing_table2
as
begin
    declare @result bit = $(SchemaName).check_constraint_exists(N'CK_ckex_age', null);
    exec Assert.Equals @result, 0;
end
go

-- 11. Empty or whitespace-only definition is treated as "no definition filter".
create or alter procedure sstr.check_constraint_exists_should_ignore_blank_definition
as
begin
    exec dbo.check_constraint_exists_setup;

    declare @empty bit = $(SchemaName).check_constraint_exists(N'dbo.__sstr_ckex_tbl', N'');
    exec Assert.Equals @empty, 1;

    declare @blank bit = $(SchemaName).check_constraint_exists(N'dbo.__sstr_ckex_tbl', N'   ');
    exec Assert.Equals @blank, 1;

    exec dbo.check_constraint_exists_teardown;
end
go

-- 12. A DEFAULT or FOREIGN KEY constraint never satisfies the predicate.
create or alter procedure sstr.check_constraint_exists_should_ignore_default_and_foreign_key
as
begin
    exec dbo.check_constraint_exists_setup;

    declare @default bit = $(SchemaName).check_constraint_exists(N'DF_ckex_parent', null);
    exec Assert.Equals @default, 0;

    declare @fk bit = $(SchemaName).check_constraint_exists(N'FK_ckex_parent', null);
    exec Assert.Equals @fk, 0;

    exec dbo.check_constraint_exists_teardown;
end
go
