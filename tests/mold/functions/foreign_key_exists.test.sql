-- =============================================
-- Tests for $(SchemaName).foreign_key_exists
-- =============================================

create or alter procedure dbo.foreign_key_exists_setup
as
begin
    -- Drop in dependency order.
    if object_id('dbo.__sstr_fk_child', 'U') is not null drop table dbo.__sstr_fk_child;
    if object_id('dbo.__sstr_fk_parent', 'U') is not null drop table dbo.__sstr_fk_parent;
    if object_id('dbo.__sstr_fk_child2', 'U') is not null drop table dbo.__sstr_fk_child2;
    if object_id('dbo.__sstr_fk_parent2', 'U') is not null drop table dbo.__sstr_fk_parent2;

    create table dbo.__sstr_fk_parent
    (
        Id int not null PRIMARY KEY,
        Code nvarchar(50) not null
    );

    create table dbo.__sstr_fk_child
    (
        Id int not null PRIMARY KEY,
        ParentId int null,
        constraint FK___sstr_fk_child_parent
            FOREIGN KEY (ParentId) REFERENCES dbo.__sstr_fk_parent (Id)
    );

    -- Composite parent.
    create table dbo.__sstr_fk_parent2
    (
        Col1 int not null,
        Col2 int not null,
        constraint PK___sstr_fk_parent2 PRIMARY KEY (Col1, Col2)
    );

    create table dbo.__sstr_fk_child2
    (
        Id int not null PRIMARY KEY,
        Col1 int null,
        Col2 int null,
        constraint FK___sstr_fk_child2_parent2
            FOREIGN KEY (Col1, Col2) REFERENCES dbo.__sstr_fk_parent2 (Col1, Col2)
    );
end
go

create or alter procedure dbo.foreign_key_exists_teardown
as
begin
    if object_id('dbo.__sstr_fk_child', 'U') is not null drop table dbo.__sstr_fk_child;
    if object_id('dbo.__sstr_fk_parent', 'U') is not null drop table dbo.__sstr_fk_parent;
    if object_id('dbo.__sstr_fk_child2', 'U') is not null drop table dbo.__sstr_fk_child2;
    if object_id('dbo.__sstr_fk_parent2', 'U') is not null drop table dbo.__sstr_fk_parent2;
end
go

-- 1. Single-column FK exists.
create or alter procedure sstr.foreign_key_exists_should_return_1_for_single_column_fk
as
begin
    exec dbo.foreign_key_exists_setup;

    declare @result bit = $(SchemaName).foreign_key_exists(
        N'dbo.__sstr_fk_child.ParentId',
        N'dbo.__sstr_fk_parent.Id');
    exec Assert.Equals @result, 1;

    exec dbo.foreign_key_exists_teardown;
end
go

-- 2. Single-column FK does not exist (wrong child column).
create or alter procedure sstr.foreign_key_exists_should_return_0_for_wrong_child_column
as
begin
    exec dbo.foreign_key_exists_setup;

    declare @result bit = $(SchemaName).foreign_key_exists(
        N'dbo.__sstr_fk_child.Id',
        N'dbo.__sstr_fk_parent.Id');
    exec Assert.Equals @result, 0;

    exec dbo.foreign_key_exists_teardown;
end
go

-- 3. Single-column FK does not exist (wrong parent column).
create or alter procedure sstr.foreign_key_exists_should_return_0_for_wrong_parent_column
as
begin
    exec dbo.foreign_key_exists_setup;

    declare @result bit = $(SchemaName).foreign_key_exists(
        N'dbo.__sstr_fk_child.ParentId',
        N'dbo.__sstr_fk_parent.Code');
    exec Assert.Equals @result, 0;

    exec dbo.foreign_key_exists_teardown;
end
go

-- 4. Missing child table.
create or alter procedure sstr.foreign_key_exists_should_return_0_for_missing_child_table
as
begin
    exec dbo.foreign_key_exists_setup;

    declare @result bit = $(SchemaName).foreign_key_exists(
        N'dbo.__sstr_no_such_table.Col',
        N'dbo.__sstr_fk_parent.Id');
    exec Assert.Equals @result, 0;

    exec dbo.foreign_key_exists_teardown;
end
go

-- 5. Missing parent table.
create or alter procedure sstr.foreign_key_exists_should_return_0_for_missing_parent_table
as
begin
    exec dbo.foreign_key_exists_setup;

    declare @result bit = $(SchemaName).foreign_key_exists(
        N'dbo.__sstr_fk_child.ParentId',
        N'dbo.__sstr_no_such_table.Id');
    exec Assert.Equals @result, 0;

    exec dbo.foreign_key_exists_teardown;
end
go

-- 6. null input.
create or alter procedure sstr.foreign_key_exists_should_return_0_for_null_input
as
begin
    declare @result bit = $(SchemaName).foreign_key_exists(null, null);
    exec Assert.Equals @result, 0;
end
go

-- 7. Empty input.
create or alter procedure sstr.foreign_key_exists_should_return_0_for_empty_input
as
begin
    declare @result bit = $(SchemaName).foreign_key_exists(N'', N'');
    exec Assert.Equals @result, 0;
end
go

-- 8. Composite FK exists.
create or alter procedure sstr.foreign_key_exists_should_return_1_for_composite_fk
as
begin
    exec dbo.foreign_key_exists_setup;

    declare @result bit = $(SchemaName).foreign_key_exists(
        N'dbo.__sstr_fk_child2.(Col1,Col2)',
        N'dbo.__sstr_fk_parent2.(Col1,Col2)');
    exec Assert.Equals @result, 1;

    exec dbo.foreign_key_exists_teardown;
end
go

-- 9. Composite FK with reversed column order does not exist.
create or alter procedure sstr.foreign_key_exists_should_return_0_for_reversed_composite
as
begin
    exec dbo.foreign_key_exists_setup;

    declare @result bit = $(SchemaName).foreign_key_exists(
        N'dbo.__sstr_fk_child2.(Col2,Col1)',
        N'dbo.__sstr_fk_parent2.(Col2,Col1)');
    exec Assert.Equals @result, 0;

    exec dbo.foreign_key_exists_teardown;
end
go

-- 10. Column count mismatch.
create or alter procedure sstr.foreign_key_exists_should_return_0_for_count_mismatch
as
begin
    exec dbo.foreign_key_exists_setup;

    declare @result bit = $(SchemaName).foreign_key_exists(
        N'dbo.__sstr_fk_child2.(Col1)',
        N'dbo.__sstr_fk_parent2.(Col1,Col2)');
    exec Assert.Equals @result, 0;

    exec dbo.foreign_key_exists_teardown;
end
go

-- 11. Single-column form for composite parent (no parens).
create or alter procedure sstr.foreign_key_exists_should_handle_single_column_form
as
begin
    exec dbo.foreign_key_exists_setup;

    declare @result bit = $(SchemaName).foreign_key_exists(
        N'dbo.__sstr_fk_child.ParentId',
        N'dbo.__sstr_fk_parent.Id');
    exec Assert.Equals @result, 1;

    exec dbo.foreign_key_exists_teardown;
end
go