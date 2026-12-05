-- =============================================
-- Tests for $(SchemaName).index_info
-- =============================================

create or alter procedure dbo.index_info_setup
as
begin
    if object_id('dbo.__sstr_ixinfo_tbl', 'U') is not null
        drop table dbo.__sstr_ixinfo_tbl;

    create table dbo.__sstr_ixinfo_tbl
    (
        Id    int          not null constraint PK___sstr_ixinfo_tbl PRIMARY KEY,
        Code  nvarchar(50) null,
        Price int          null
    );

    create UNIQUE NONCLUSTERED index UX_ixinfo_code  on dbo.__sstr_ixinfo_tbl (Code);
    create NONCLUSTERED index IX_ixinfo_price on dbo.__sstr_ixinfo_tbl (Price DESC) INCLUDE (Code);
end
go

create or alter procedure dbo.index_info_teardown
as
begin
    if object_id('dbo.__sstr_ixinfo_tbl', 'U') is not null
        drop table dbo.__sstr_ixinfo_tbl;
end
go

-- 1. Reports the key columns, including the DESC marker.
create or alter procedure sstr.index_info_should_report_key_columns
as
begin
    exec dbo.index_info_setup;

    declare @keys nvarchar(max) =
        (select key_columns from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', null, N'IX_ixinfo_price'));
    exec Assert.MaxEquals @keys, N'[Price] DESC';

    exec dbo.index_info_teardown;
end
go

-- 2. Reports INCLUDE columns.
create or alter procedure sstr.index_info_should_report_include_columns
as
begin
    exec dbo.index_info_setup;

    declare @inc nvarchar(max) =
        (select include_columns from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', null, N'IX_ixinfo_price'));
    exec Assert.MaxEquals @inc, N'[Code]';

    exec dbo.index_info_teardown;
end
go

-- 3. Reports the unique flag.
create or alter procedure sstr.index_info_should_report_unique_flag
as
begin
    exec dbo.index_info_setup;

    declare @u bit = (select is_unique from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', null, N'UX_ixinfo_code'));
    exec Assert.Equals @u, 1;

    declare @nu bit = (select is_unique from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', null, N'IX_ixinfo_price'));
    exec Assert.Equals @nu, 0;

    exec dbo.index_info_teardown;
end
go

-- 4. Reports the primary-key backing index.
create or alter procedure sstr.index_info_should_report_primary_key
as
begin
    exec dbo.index_info_setup;

    declare @is_pk bit =
        (select is_primary_key from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', null, N'PK___sstr_ixinfo_tbl'));
    exec Assert.Equals @is_pk, 1;

    declare @type tinyint =
        (select [type] from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', null, N'PK___sstr_ixinfo_tbl'));
    exec Assert.Equals @type, 1;

    exec dbo.index_info_teardown;
end
go

-- 5. Returns no rows for a missing index.
create or alter procedure sstr.index_info_should_return_empty_for_missing_index
as
begin
    exec dbo.index_info_setup;

    declare @count int =
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', null, N'IX_no_such'));
    exec Assert.Equals @count, 0;

    exec dbo.index_info_teardown;
end
go

-- 6. Returns all indexes when no filter is given.
create or alter procedure sstr.index_info_should_return_all_indexes_when_no_filter
as
begin
    exec dbo.index_info_setup;

    declare @count int =
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', null, null));
    exec Assert.Equals @count, 3;   -- PK + UX + IX

    exec dbo.index_info_teardown;
end
go

-- 7. Matches an index by its key columns.
create or alter procedure sstr.index_info_should_match_by_columns
as
begin
    exec dbo.index_info_setup;

    declare @name sysname =
        (select index_name from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'["Code"]', null));
    exec Assert.Equals @name, N'UX_ixinfo_code';

    exec dbo.index_info_teardown;
end
go

-- 8. Columns matching respects the DESC direction.
create or alter procedure sstr.index_info_should_respect_desc_direction
as
begin
    exec dbo.index_info_setup;

    declare @name sysname =
        (select index_name from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'[{"name":"Price","sort":"desc"}]', null));
    exec Assert.Equals @name, N'IX_ixinfo_price';

    exec dbo.index_info_teardown;
end
go

-- 9. Columns matching includes constraint-backed indexes.
create or alter procedure sstr.index_info_should_include_constraint_backed_by_columns
as
begin
    exec dbo.index_info_setup;

    declare @is_pk bit =
        (select is_primary_key from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'["Id"]', null));
    exec Assert.Equals @is_pk, 1;

    exec dbo.index_info_teardown;
end
go

-- 10. Returns no rows when no index matches the columns.
create or alter procedure sstr.index_info_should_return_empty_for_nonmatching_columns
as
begin
    exec dbo.index_info_setup;

    declare @count int =
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'["NoSuchColumn"]', null));
    exec Assert.Equals @count, 0;

    exec dbo.index_info_teardown;
end
go

-- 11. Name + columns both apply.
create or alter procedure sstr.index_info_should_combine_name_and_columns
as
begin
    exec dbo.index_info_setup;

    declare @match int =
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'[{"name":"Price","sort":"desc"}]', N'IX_ixinfo_price'));
    exec Assert.Equals @match, 1;

    declare @mismatch int =
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'["Code"]', N'IX_ixinfo_price'));
    exec Assert.Equals @mismatch, 0;

    exec dbo.index_info_teardown;
end
go
