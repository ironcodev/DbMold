-- =============================================
-- Tests for $(SchemaName).primary_key_exists
-- =============================================

create or alter procedure dbo.primary_key_exists_setup
as
begin
    -- Drop tables from previous runs.
    if object_id('dbo.__sstr_pk_single', 'U') is not null drop table dbo.__sstr_pk_single;
    if object_id('dbo.__sstr_pk_composite', 'U') is not null drop table dbo.__sstr_pk_composite;
    if object_id('dbo.__sstr_pk_no_pk', 'U') is not null drop table dbo.__sstr_pk_no_pk;

    create table dbo.__sstr_pk_single
    (
        Id int not null primary key,
        Name nvarchar(50) null
    );

    create table dbo.__sstr_pk_composite
    (
        UserId int not null,
        RoleId int not null,
        TenantId int not null,
        constraint PK___sstr_pk_composite
            primary key (UserId, RoleId)
    );

    create table dbo.__sstr_pk_no_pk
    (
        Id int not null,
        Name nvarchar(50) null
    );
end
go

create or alter procedure dbo.primary_key_exists_teardown
as
begin
    if object_id('dbo.__sstr_pk_single', 'U') is not null drop table dbo.__sstr_pk_single;
    if object_id('dbo.__sstr_pk_composite', 'U') is not null drop table dbo.__sstr_pk_composite;
    if object_id('dbo.__sstr_pk_no_pk', 'U') is not null drop table dbo.__sstr_pk_no_pk;
end
go

-- 1. Single-column primary key exists.
create or alter procedure sstr.primary_key_exists_should_return_1_for_single_column_pk
as
begin
    exec dbo.primary_key_exists_setup;

    declare @result bit = $(SchemaName).primary_key_exists(
        N'dbo.__sstr_pk_single.Id');
    exec Assert.Equals @result, 1;

    exec dbo.primary_key_exists_teardown;
end
go

-- 2. Primary key does not exist for a non-key column.
create or alter procedure sstr.primary_key_exists_should_return_0_for_wrong_column
as
begin
    exec dbo.primary_key_exists_setup;

    declare @result bit = $(SchemaName).primary_key_exists(
        N'dbo.__sstr_pk_single.Name');
    exec Assert.Equals @result, 0;

    exec dbo.primary_key_exists_teardown;
end
go

-- 3. Missing table.
create or alter procedure sstr.primary_key_exists_should_return_0_for_missing_table
as
begin
    exec dbo.primary_key_exists_setup;

    declare @result bit = $(SchemaName).primary_key_exists(
        N'dbo.__sstr_no_such_table.Id');
    exec Assert.Equals @result, 0;

    exec dbo.primary_key_exists_teardown;
end
go

-- 4. Table exists but has no primary key.
create or alter procedure sstr.primary_key_exists_should_return_0_for_table_without_pk
as
begin
    exec dbo.primary_key_exists_setup;

    declare @result bit = $(SchemaName).primary_key_exists(
        N'dbo.__sstr_pk_no_pk.Id');
    exec Assert.Equals @result, 0;

    exec dbo.primary_key_exists_teardown;
end
go

-- 5. null input.
create or alter procedure sstr.primary_key_exists_should_return_0_for_null_input
as
begin
    declare @result bit = $(SchemaName).primary_key_exists(null);
    exec Assert.Equals @result, 0;
end
go

-- 6. Empty input.
create or alter procedure sstr.primary_key_exists_should_return_0_for_empty_input
as
begin
    declare @result bit = $(SchemaName).primary_key_exists(N'');
    exec Assert.Equals @result, 0;
end
go

-- 7. Composite primary key exists.
create or alter procedure sstr.primary_key_exists_should_return_1_for_composite_pk
as
begin
    exec dbo.primary_key_exists_setup;

    declare @result bit = $(SchemaName).primary_key_exists(
        N'dbo.__sstr_pk_composite(UserId,RoleId)');
    exec Assert.Equals @result, 1;

    exec dbo.primary_key_exists_teardown;
end
go

-- 8. Composite primary key with reversed column order does not match.
create or alter procedure sstr.primary_key_exists_should_return_0_for_reversed_composite
as
begin
    exec dbo.primary_key_exists_setup;

    declare @result bit = $(SchemaName).primary_key_exists(
        N'dbo.__sstr_pk_composite(RoleId,UserId)');
    exec Assert.Equals @result, 0;

    exec dbo.primary_key_exists_teardown;
end
go

-- 9. A subset of a composite primary key does not match.
create or alter procedure sstr.primary_key_exists_should_return_0_for_partial_composite_pk
as
begin
    exec dbo.primary_key_exists_setup;

    declare @result bit = $(SchemaName).primary_key_exists(
        N'dbo.__sstr_pk_composite(UserId)');
    exec Assert.Equals @result, 0;

    exec dbo.primary_key_exists_teardown;
end
go

-- 10. A superset of a composite primary key does not match.
create or alter procedure sstr.primary_key_exists_should_return_0_for_extra_column
as
begin
    exec dbo.primary_key_exists_setup;

    declare @result bit = $(SchemaName).primary_key_exists(
        N'dbo.__sstr_pk_composite(UserId,RoleId,TenantId)');
    exec Assert.Equals @result, 0;

    exec dbo.primary_key_exists_teardown;
end
go
