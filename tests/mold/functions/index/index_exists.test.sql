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

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'UX_ixex_code');
    exec Assert.Equals @result, 1;

    exec dbo.index_exists_teardown;
end
go

-- 2. Returns 0 for a missing index (by name).
create or alter procedure sstr.index_exists_should_return_0_for_missing_index
as
begin
    exec dbo.index_exists_setup;

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'IX_no_such');
    exec Assert.Equals @result, 0;

    exec dbo.index_exists_teardown;
end
go

-- 3. Returns 0 for a missing table.
create or alter procedure sstr.index_exists_should_return_0_for_missing_table
as
begin
    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_no_table', N'UX_ixex_code');
    exec Assert.Equals @result, 0;
end
go

-- 4. Returns 0 for a null table.
create or alter procedure sstr.index_exists_should_return_0_for_null_table
as
begin
    declare @result bit = $(SchemaName).index_exists(null, N'UX_ixex_code');
    exec Assert.Equals @result, 0;
end
go

-- 5. Returns 0 for an empty table.
create or alter procedure sstr.index_exists_should_return_0_for_empty_table
as
begin
    declare @result bit = $(SchemaName).index_exists(N'', N'UX_ixex_code');
    exec Assert.Equals @result, 0;
end
go

-- 6. Returns 1 for an index matching the given columns.
create or alter procedure sstr.index_exists_should_match_by_columns
as
begin
    exec dbo.index_exists_setup;

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl(Code)', null);
    exec Assert.Equals @result, 1;

    exec dbo.index_exists_teardown;
end
go

-- 7. Returns 0 when no index matches the given columns.
create or alter procedure sstr.index_exists_should_return_0_for_nonmatching_columns
as
begin
    exec dbo.index_exists_setup;

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl.Id', null);
    exec Assert.Equals @result, 0;

    exec dbo.index_exists_teardown;
end
go

-- 8. Columns matching respects the DESC direction.
create or alter procedure sstr.index_exists_should_respect_desc_direction
as
begin
    exec dbo.index_exists_setup;

    declare @desc bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl(Price desc)', null);
    exec Assert.Equals @desc, 1;

    declare @asc bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl.Price', null);
    exec Assert.Equals @asc, 0;

    exec dbo.index_exists_teardown;
end
go

-- 9. No filters -> 1 when the table has at least one index.
create or alter procedure sstr.index_exists_should_return_1_when_table_has_any_index
as
begin
    exec dbo.index_exists_setup;

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', null);
    exec Assert.Equals @result, 1;

    exec dbo.index_exists_teardown;
end
go

-- 10. Name + columns both match the same index -> 1.
create or alter procedure sstr.index_exists_should_combine_name_and_columns
as
begin
    exec dbo.index_exists_setup;

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl.Code', null);
    exec Assert.Equals @result, 1;

    exec dbo.index_exists_teardown;
end
go

-- 11. Name + columns disagree -> 0.
create or alter procedure sstr.index_exists_should_return_0_when_filters_disagree
as
begin
    exec dbo.index_exists_setup;

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl(Price asc)', N'UX_ixex_code');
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
    declare @code bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl(Code asc)', null);
    exec Assert.Equals @code, 1;

    -- IX_ixex_price is descending on Price, so ascending Price must not match it.
    declare @price bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl(Price asc)', null);
    exec Assert.Equals @price, 0;

    exec dbo.index_exists_teardown;
end
go

-- =============================================
-- Additional tests for $(SchemaName).index_exists
-- =============================================

-- 13. Multi-column match in order (exact order required).
create or alter procedure sstr.index_exists_should_match_multi_column_in_order
as
begin
    exec dbo.index_exists_setup;

    if object_id('dbo.__sstr_ixex_multi', 'U') is null
        create table dbo.__sstr_ixex_multi (A int not null, B int not null, C int null);

    if not exists (select 1 from sys.indexes where name = N'IX_ixex_multi_ab'
                   and object_id = object_id('dbo.__sstr_ixex_multi'))
        create index IX_ixex_multi_ab on dbo.__sstr_ixex_multi (A asc, B desc);

    declare @ordered bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_multi(A asc, B desc)', null);
    exec Assert.Equals @ordered, 1;

    -- Reversed order must not match.
    declare @reversed bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_multi(B desc, A asc)', null);
    exec Assert.Equals @reversed, 0;

    -- Wrong direction on one column must not match.
    declare @wrongdir bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_multi(A asc, B asc)', null);
    exec Assert.Equals @wrongdir, 0;

    if object_id('dbo.__sstr_ixex_multi', 'U') is not null
        drop table dbo.__sstr_ixex_multi;

    exec dbo.index_exists_teardown;
end
go

-- 14. Index name may be schema-qualified.
create or alter procedure sstr.index_exists_should_accept_schema_qualified_name
as
begin
    exec dbo.index_exists_setup;

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'dbo.UX_ixex_code');
    exec Assert.Equals @result, 1;

    exec dbo.index_exists_teardown;
end
go

-- 15. Index name with wrong schema must not match.
create or alter procedure sstr.index_exists_should_reject_wrong_schema_in_name
as
begin
    exec dbo.index_exists_setup;

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'sales.UX_ixex_code');
    exec Assert.Equals @result, 0;

    exec dbo.index_exists_teardown;
end
go

-- 16. Null index name means "no name filter".
create or alter procedure sstr.index_exists_should_treat_null_name_as_no_filter
as
begin
    exec dbo.index_exists_setup;

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', null);
    exec Assert.Equals @result, 1;

    exec dbo.index_exists_teardown;
end
go

-- 17. Empty index name means "no name filter".
create or alter procedure sstr.index_exists_should_treat_empty_name_as_no_filter
as
begin
    exec dbo.index_exists_setup;

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'');
    exec Assert.Equals @result, 1;

    exec dbo.index_exists_teardown;
end
go

-- 18. Null column spec (single-column via parse_table_name fallback) with a name.
create or alter procedure sstr.index_exists_should_use_parse_table_name_when_no_columns
as
begin
    exec dbo.index_exists_setup;

    -- No parentheses -> parse_table_name path; name filter alone selects the index.
    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'IX_ixex_price');
    exec Assert.Equals @result, 1;

    exec dbo.index_exists_teardown;
end
go

-- 19. Multi-column spec with no name.
create or alter procedure sstr.index_exists_should_match_multi_column_without_name
as
begin
    exec dbo.index_exists_setup;

    if object_id('dbo.__sstr_ixex_multi', 'U') is null
        create table dbo.__sstr_ixex_multi (A int not null, B int not null);

    if not exists (select 1 from sys.indexes where name = N'IX_ixex_multi_ab'
                   and object_id = object_id('dbo.__sstr_ixex_multi'))
        create index IX_ixex_multi_ab on dbo.__sstr_ixex_multi (A asc, B desc);

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_multi(A, B desc)', null);
    exec Assert.Equals @result, 1;

    if object_id('dbo.__sstr_ixex_multi', 'U') is not null
        drop table dbo.__sstr_ixex_multi;

    exec dbo.index_exists_teardown;
end
go

-- 20. Name + matching columns both supplied -> 1.
create or alter procedure sstr.index_exists_should_match_name_and_columns_together
as
begin
    exec dbo.index_exists_setup;

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl(Price desc)', N'IX_ixex_price');
    exec Assert.Equals @result, 1;

    exec dbo.index_exists_teardown;
end
go

-- 21. Bracketed identifiers in column spec.
create or alter procedure sstr.index_exists_should_handle_bracketed_columns
as
begin
    exec dbo.index_exists_setup;

    -- parse_column_names yields column = '[Price]'; the index_exists
    -- implementation must normalize it before comparing to sys.columns.name.
    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl([Price] desc)', null);
    exec Assert.Equals @result, 1;
    
    exec dbo.index_exists_teardown;
end
go

-- 22. Index is disabled -> still exists (metadata-level check).
create or alter procedure sstr.index_exists_should_return_1_for_disabled_index
as
begin
    exec dbo.index_exists_setup;

    alter index IX_ixex_price on dbo.__sstr_ixex_tbl disable;

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl', N'IX_ixex_price');
    exec Assert.Equals @result, 1;

    exec dbo.index_exists_teardown;
end
go

-- 23. Table with only a heap (no nonclustered indexes) -> 0.
create or alter procedure sstr.index_exists_should_return_0_for_heap_only_table
as
begin
    if object_id('dbo.__sstr_ixex_heap', 'U') is not null
        drop table dbo.__sstr_ixex_heap;

    create table dbo.__sstr_ixex_heap (Id int not null);

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_heap', null);
    exec Assert.Equals @result, 0;

    drop table dbo.__sstr_ixex_heap;
end
go

-- 24. Column spec that is a strict prefix must not match a longer index.
create or alter procedure sstr.index_exists_should_not_match_prefix_of_index
as
begin
    exec dbo.index_exists_setup;

    if object_id('dbo.__sstr_ixex_multi', 'U') is null
        create table dbo.__sstr_ixex_multi (A int not null, B int not null);

    if not exists (select 1 from sys.indexes where name = N'IX_ixex_multi_ab'
                   and object_id = object_id('dbo.__sstr_ixex_multi'))
        create index IX_ixex_multi_ab on dbo.__sstr_ixex_multi (A asc, B asc);

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_multi(A)', null);
    exec Assert.Equals @result, 0;

    if object_id('dbo.__sstr_ixex_multi', 'U') is not null
        drop table dbo.__sstr_ixex_multi;

    exec dbo.index_exists_teardown;
end
go

-- 25. Multi-column index matched case-insensitively in column name and sort token.
create or alter procedure sstr.index_exists_should_be_case_insensitive
as
begin
    exec dbo.index_exists_setup;

    declare @result bit = $(SchemaName).index_exists(N'dbo.__sstr_ixex_tbl(price DESC)', N'ix_ixex_price');
    exec Assert.Equals @result, 1;

    exec dbo.index_exists_teardown;
end
go