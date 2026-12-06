-- =============================================
-- Tests for $(SchemaName).unique_constraint_exists
-- =============================================

create or alter procedure dbo.unique_constraint_exists_setup
as
begin
    if object_id('dbo.__sstr_uqex_tbl', 'U') is not null
        drop table dbo.__sstr_uqex_tbl;

    if object_id('dbo.__sstr_uqex_plain_tbl', 'U') is not null
        drop table dbo.__sstr_uqex_plain_tbl;

    if object_id('dbo.__sstr_uqex_desc_tbl', 'U') is not null
        drop table dbo.__sstr_uqex_desc_tbl;

    -- Has one unique constraint (UQ_uqex_code on Code asc) and one plain
    -- unique index (UX_uqex_price on Price desc).
    create table dbo.__sstr_uqex_tbl
    (
        Id    int           not null,
        Code  nvarchar(50)  null,
        Price int           null,
        constraint UQ_uqex_code unique (Code)
    );

    create unique nonclustered index UX_uqex_price on dbo.__sstr_uqex_tbl (Price desc);

    -- Has a descending unique constraint, for the direction check.
    create table dbo.__sstr_uqex_desc_tbl
    (
        Id    int           not null,
        Price int           null,
        constraint UQ_uqex_price_desc unique (Price desc)
    );

    -- Has no unique constraint at all, only a plain unique index.
    create table dbo.__sstr_uqex_plain_tbl
    (
        Id   int           not null,
        Code nvarchar(50)  null
    );

    create unique nonclustered index UX_uqex_plain_code on dbo.__sstr_uqex_plain_tbl (Code);
end
go

create or alter procedure dbo.unique_constraint_exists_teardown
as
begin
    if object_id('dbo.__sstr_uqex_tbl', 'U') is not null
        drop table dbo.__sstr_uqex_tbl;

    if object_id('dbo.__sstr_uqex_plain_tbl', 'U') is not null
        drop table dbo.__sstr_uqex_plain_tbl;

    if object_id('dbo.__sstr_uqex_desc_tbl', 'U') is not null
        drop table dbo.__sstr_uqex_desc_tbl;
end
go

-- 1. Returns 1 for an existing unique constraint (by name).
create or alter procedure sstr.unique_constraint_exists_should_return_1_for_existing_constraint
as
begin
    exec dbo.unique_constraint_exists_setup;

    declare @result bit = $(SchemaName).unique_constraint_exists(N'dbo.__sstr_uqex_tbl', null, N'UQ_uqex_code');
    exec Assert.Equals @result, 1;

    exec dbo.unique_constraint_exists_teardown;
end
go

-- 2. Returns 0 for a missing unique constraint name.
create or alter procedure sstr.unique_constraint_exists_should_return_0_for_missing_name
as
begin
    exec dbo.unique_constraint_exists_setup;

    declare @result bit = $(SchemaName).unique_constraint_exists(N'dbo.__sstr_uqex_tbl', null, N'UQ_no_such');
    exec Assert.Equals @result, 0;

    exec dbo.unique_constraint_exists_teardown;
end
go

-- 3. Returns 1 for a unique constraint matching the given definition.
create or alter procedure sstr.unique_constraint_exists_should_match_by_definition
as
begin
    exec dbo.unique_constraint_exists_setup;

    declare @result bit = $(SchemaName).unique_constraint_exists(N'dbo.__sstr_uqex_tbl', N'["Code"]', null);
    exec Assert.Equals @result, 1;

    exec dbo.unique_constraint_exists_teardown;
end
go

-- 4. Definition matching respects the DESC direction.
create or alter procedure sstr.unique_constraint_exists_should_respect_desc_direction
as
begin
    exec dbo.unique_constraint_exists_setup;

    declare @desc bit = $(SchemaName).unique_constraint_exists(N'dbo.__sstr_uqex_desc_tbl', N'[{"name":"Price","sort":"desc"}]', null);
    exec Assert.Equals @desc, 1;

    declare @asc bit = $(SchemaName).unique_constraint_exists(N'dbo.__sstr_uqex_desc_tbl', N'["Price"]', null);
    exec Assert.Equals @asc, 0;

    exec dbo.unique_constraint_exists_teardown;
end
go

-- 5. A plain unique index never satisfies the predicate.
create or alter procedure sstr.unique_constraint_exists_should_ignore_plain_unique_index
as
begin
    exec dbo.unique_constraint_exists_setup;

    -- __sstr_uqex_plain_tbl has a unique index on Code but no unique constraint.
    declare @plain bit = $(SchemaName).unique_constraint_exists(N'dbo.__sstr_uqex_plain_tbl', N'["Code"]', null);
    exec Assert.Equals @plain, 0;

    declare @plain_name bit = $(SchemaName).unique_constraint_exists(N'dbo.__sstr_uqex_plain_tbl', null, N'UX_uqex_plain_code');
    exec Assert.Equals @plain_name, 0;

    exec dbo.unique_constraint_exists_teardown;
end
go

-- 6. Returns 0 when no unique constraint matches the definition.
create or alter procedure sstr.unique_constraint_exists_should_return_0_for_wrong_definition
as
begin
    exec dbo.unique_constraint_exists_setup;

    declare @result bit = $(SchemaName).unique_constraint_exists(N'dbo.__sstr_uqex_tbl', N'["Id"]', null);
    exec Assert.Equals @result, 0;

    exec dbo.unique_constraint_exists_teardown;
end
go

-- 7. Name + definition both match the same constraint -> 1.
create or alter procedure sstr.unique_constraint_exists_should_combine_name_and_definition
as
begin
    exec dbo.unique_constraint_exists_setup;

    declare @result bit = $(SchemaName).unique_constraint_exists(N'dbo.__sstr_uqex_tbl', N'["Code"]', N'UQ_uqex_code');
    exec Assert.Equals @result, 1;

    exec dbo.unique_constraint_exists_teardown;
end
go

-- 8. Name + definition disagree -> 0.
create or alter procedure sstr.unique_constraint_exists_should_return_0_when_filters_disagree
as
begin
    exec dbo.unique_constraint_exists_setup;

    declare @result bit = $(SchemaName).unique_constraint_exists(N'dbo.__sstr_uqex_tbl', N'["Price"]', N'UQ_uqex_code');
    exec Assert.Equals @result, 0;

    exec dbo.unique_constraint_exists_teardown;
end
go

-- 9. No filters -> 1 when the table has a unique constraint.
create or alter procedure sstr.unique_constraint_exists_should_return_1_when_table_has_any_constraint
as
begin
    exec dbo.unique_constraint_exists_setup;

    declare @result bit = $(SchemaName).unique_constraint_exists(N'dbo.__sstr_uqex_tbl', null, null);
    exec Assert.Equals @result, 1;

    exec dbo.unique_constraint_exists_teardown;
end
go

-- 10. No filters -> 0 when the table has no unique constraint.
create or alter procedure sstr.unique_constraint_exists_should_return_0_when_table_has_none
as
begin
    exec dbo.unique_constraint_exists_setup;

    declare @result bit = $(SchemaName).unique_constraint_exists(N'dbo.__sstr_uqex_plain_tbl', null, null);
    exec Assert.Equals @result, 0;

    exec dbo.unique_constraint_exists_teardown;
end
go

-- 11. Returns 0 for a null or empty table.
create or alter procedure sstr.unique_constraint_exists_should_return_0_for_null_or_empty_table
as
begin
    declare @null_table bit = $(SchemaName).unique_constraint_exists(null, null, N'UQ_uqex_code');
    exec Assert.Equals @null_table, 0;

    declare @empty_table bit = $(SchemaName).unique_constraint_exists(N'', null, N'UQ_uqex_code');
    exec Assert.Equals @empty_table, 0;
end
go

-- 12. Returns 0 for a missing table.
create or alter procedure sstr.unique_constraint_exists_should_return_0_for_missing_table
as
begin
    declare @result bit = $(SchemaName).unique_constraint_exists(N'dbo.__sstr_no_table', null, N'UQ_uqex_code');
    exec Assert.Equals @result, 0;
end
go

-- 13. Invalid JSON in @definition yields 0, never an error.
create or alter procedure sstr.unique_constraint_exists_should_return_0_for_invalid_json
as
begin
    exec dbo.unique_constraint_exists_setup;

    declare @result bit = $(SchemaName).unique_constraint_exists(N'dbo.__sstr_uqex_tbl', N'["Code"', null);
    exec Assert.Equals @result, 0;

    exec dbo.unique_constraint_exists_teardown;
end
go
