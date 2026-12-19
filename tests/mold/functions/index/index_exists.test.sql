-- =============================================
-- Tests for $(SchemaName).index_exists
-- =============================================

create or alter procedure dbo.index_exists_setup
as
begin
    if object_id('dbo.__sstr_ixex_tbl', 'U') is not null
        drop table dbo.__sstr_ixex_tbl;

    create table dbo.__sstr_ixex_tbl
    (
        Id    int          not null,
        Code  nvarchar(50) null,
        Price int          null
    );

    create UNIQUE NONCLUSTERED index UX_ixex_code  on dbo.__sstr_ixex_tbl (Code);
    create NONCLUSTERED index IX_ixex_price on dbo.__sstr_ixex_tbl (Price DESC);
end
go

create or alter procedure dbo.index_exists_teardown
as
begin
    if object_id('dbo.__sstr_ixex_tbl', 'U') is not null
        drop table dbo.__sstr_ixex_tbl;
end
go

-- 1. Returns 1 for an existing index (by name).
create or alter procedure sstr.index_exists_should_return_1_for_existing_index
as
begin
    exec dbo.index_exists_setup;

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', null, N'UX_ixex_code');
    exec Assert.Equals @result, 1;

    exec dbo.index_exists_teardown;
end
go

-- 2. Returns 0 for a missing index (by name).
create or alter procedure sstr.index_exists_should_return_0_for_missing_index
as
begin
    exec dbo.index_exists_setup;

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', null, N'IX_no_such');
    exec Assert.Equals @result, 0;

    exec dbo.index_exists_teardown;
end
go

-- 3. Returns 0 for a missing table.
create or alter procedure sstr.index_exists_should_return_0_for_missing_table
as
begin
    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_no_table', null, N'UX_ixex_code');
    exec Assert.Equals @result, 0;
end
go

-- 4. Returns 0 for a null table.
create or alter procedure sstr.index_exists_should_return_0_for_null_table
as
begin
    declare @result bit = $(SchemaName).index_exists(null, null, N'UX_ixex_code');
    exec Assert.Equals @result, 0;
end
go

-- 5. Returns 0 for an empty table.
create or alter procedure sstr.index_exists_should_return_0_for_empty_table
as
begin
    declare @result bit = $(SchemaName).index_exists(N'', null, N'UX_ixex_code');
    exec Assert.Equals @result, 0;
end
go

-- 6. Returns 1 for an index matching the given columns.
create or alter procedure sstr.index_exists_should_match_by_columns
as
begin
    exec dbo.index_exists_setup;

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'["Code"]', null);
    exec Assert.Equals @result, 1;

    exec dbo.index_exists_teardown;
end
go

-- 7. Returns 0 when no index matches the given columns.
create or alter procedure sstr.index_exists_should_return_0_for_nonmatching_columns
as
begin
    exec dbo.index_exists_setup;

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'["Id"]', null);
    exec Assert.Equals @result, 0;

    exec dbo.index_exists_teardown;
end
go

-- 8. Columns matching respects the DESC direction.
create or alter procedure sstr.index_exists_should_respect_desc_direction
as
begin
    exec dbo.index_exists_setup;

    declare @desc bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'[{"name":"Price","sort":"desc"}]', null);
    exec Assert.Equals @desc, 1;

    declare @asc bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'["Price"]', null);
    exec Assert.Equals @asc, 0;

    exec dbo.index_exists_teardown;
end
go

-- 9. No filters -> 1 when the table has at least one index.
create or alter procedure sstr.index_exists_should_return_1_when_table_has_any_index
as
begin
    exec dbo.index_exists_setup;

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', null, null);
    exec Assert.Equals @result, 1;

    exec dbo.index_exists_teardown;
end
go

-- 10. Name + columns both match the same index -> 1.
create or alter procedure sstr.index_exists_should_combine_name_and_columns
as
begin
    exec dbo.index_exists_setup;

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'["Code"]', N'UX_ixex_code');
    exec Assert.Equals @result, 1;

    exec dbo.index_exists_teardown;
end
go

-- 11. Name + columns disagree -> 0.
create or alter procedure sstr.index_exists_should_return_0_when_filters_disagree
as
begin
    exec dbo.index_exists_setup;

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'[{"name":"Price","sort":"desc"}]', N'UX_ixex_code');
    exec Assert.Equals @result, 0;

    exec dbo.index_exists_teardown;
end
go

-- 12. Recognizes an object-form column with an explicit ascending sort.
create or alter procedure sstr.index_exists_should_recognize_explicit_asc
as
begin
    exec dbo.index_exists_setup;

    -- UX_ixex_code is ascending on Code.
    declare @code bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'[{"name":"Code","sort":"asc"}]', null);
    exec Assert.Equals @code, 1;

    -- IX_ixex_price is descending on Price, so ascending Price must not match it.
    declare @price bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'[{"name":"Price","sort":"asc"}]', null);
    exec Assert.Equals @price, 0;

    exec dbo.index_exists_teardown;
end
go
