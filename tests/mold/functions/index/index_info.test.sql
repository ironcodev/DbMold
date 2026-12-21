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
        Id    int          not null constraint PK___sstr_ixinfo_tbl primary key,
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
        (select key_columns from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'IX_ixinfo_price'));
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
        (select include_columns from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'IX_ixinfo_price'));
    exec Assert.MaxEquals @inc, N'[Code]';

    exec dbo.index_info_teardown;
end
go

-- 3. Reports the unique flag.
create or alter procedure sstr.index_info_should_report_unique_flag
as
begin
    exec dbo.index_info_setup;

    declare @u bit = (select is_unique from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'UX_ixinfo_code'));
    exec Assert.Equals @u, 1;

    declare @nu bit = (select is_unique from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'IX_ixinfo_price'));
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
        (select is_primary_key from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'PK___sstr_ixinfo_tbl'));
    exec Assert.Equals @is_pk, 1;

    declare @type tinyint =
        (select [type] from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'PK___sstr_ixinfo_tbl'));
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
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'IX_no_such'));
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
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', null));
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
        (select index_name from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl(Code)', null));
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
        (select index_name from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl(Price DESC)', null));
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
        (select is_primary_key from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl(Id)', null));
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
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl(NoSuchColumn)', null));
    exec Assert.Equals @count, 0;

    exec dbo.index_info_teardown;
end
go

-- 11. Column-list matching returns the matching index and nothing for a nonmatching list.
create or alter procedure sstr.index_info_should_combine_name_and_columns
as
begin
    exec dbo.index_info_setup;

    declare @match int =
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'IX_ixinfo_price'));
    exec Assert.Equals @match, 1;

    declare @mismatch int =
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl(Price, Code)', null));
    exec Assert.Equals @mismatch, 0;

    exec dbo.index_info_teardown;
end
go

-- =============================================
-- Additional tests for $(SchemaName).index_info
-- =============================================

-- 12. Returns all indexes when only the table is given (no name, no columns).
create or alter procedure sstr.index_info_should_return_all_indexes_by_table_only
as
begin
    exec dbo.index_info_setup;

    declare @count int =
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', null));
    exec Assert.Equals @count, 3;

    exec dbo.index_info_teardown;
end
go

-- 13. Returns all indexes matching the name across the table when columns are not given.
create or alter procedure sstr.index_info_should_return_by_name_only
as
begin
    exec dbo.index_info_setup;

    declare @count int =
        (select count(*) from $(SchemaName).index_info(null, N'IX_ixinfo_price'));
    exec Assert.Equals @count, 1;

    exec dbo.index_info_teardown;
end
go

-- 14. Returns an index by name only across all tables.
create or alter procedure sstr.index_info_should_return_by_name_only_multiple_tables
as
begin
    exec dbo.index_info_setup;

    if object_id('dbo.__sstr_ixinfo_tbl2', 'U') is not null
        drop table dbo.__sstr_ixinfo_tbl2;

    create table dbo.__sstr_ixinfo_tbl2 (Id int not null, Price int null);
    create index IX_ixinfo_price on dbo.__sstr_ixinfo_tbl2 (Price);

    declare @count int =
        (select count(*) from $(SchemaName).index_info(null, N'IX_ixinfo_price'));
    exec Assert.Equals @count, 2;

    drop table dbo.__sstr_ixinfo_tbl2;
    exec dbo.index_info_teardown;
end
go

-- 15. Both table and name given: returns the single matching index.
create or alter procedure sstr.index_info_should_return_index_by_table_and_name
as
begin
    exec dbo.index_info_setup;

    declare @count int =
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'UX_ixinfo_code'));
    exec Assert.Equals @count, 1;

    exec dbo.index_info_teardown;
end
go

-- 16. Both table and name given but name belongs to another table: returns zero rows.
create or alter procedure sstr.index_info_should_return_zero_when_name_not_on_table
as
begin
    exec dbo.index_info_setup;

    if object_id('dbo.__sstr_ixinfo_tbl2', 'U') is not null
        drop table dbo.__sstr_ixinfo_tbl2;

    create table dbo.__sstr_ixinfo_tbl2 (Id int not null, Price int null);
    create index IX_ixinfo_price on dbo.__sstr_ixinfo_tbl2 (Price);

    declare @count int =
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'IX_ixinfo_price'));
    exec Assert.Equals @count, 1, N'name exists on first table';

    declare @count2 int =
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl2', N'UX_ixinfo_code'));
    exec Assert.Equals @count2, 0, N'name does not exist on second table';

    drop table dbo.__sstr_ixinfo_tbl2;
    exec dbo.index_info_teardown;
end
go

-- 17. Table + columns + name all agree: returns one row.
create or alter procedure sstr.index_info_should_combine_table_columns_name
as
begin
    exec dbo.index_info_setup;

    declare @count int =
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl(Price DESC)', N'IX_ixinfo_price'));
    exec Assert.Equals @count, 1;

    exec dbo.index_info_teardown;
end
go

-- 18. Table + columns + name where columns disagree with the name: zero rows.
create or alter procedure sstr.index_info_should_return_zero_when_name_and_columns_disagree
as
begin
    exec dbo.index_info_setup;

    declare @count int =
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl(Code)', N'IX_ixinfo_price'));
    exec Assert.Equals @count, 0;

    exec dbo.index_info_teardown;
end
go

-- 19. Schema-qualified index name is accepted.
create or alter procedure sstr.index_info_should_accept_schema_qualified_name
as
begin
    exec dbo.index_info_setup;

    declare @count int =
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'dbo.IX_ixinfo_price'));
    exec Assert.Equals @count, 1;

    exec dbo.index_info_teardown;
end
go

-- 20. Wrong schema in index name returns zero rows.
create or alter procedure sstr.index_info_should_reject_wrong_schema_in_name
as
begin
    exec dbo.index_info_setup;

    declare @count int =
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'sales.IX_ixinfo_price'));
    exec Assert.Equals @count, 0;

    exec dbo.index_info_teardown;
end
go

-- 21. Multi-column index: exact order + direction match, prefix/reorder does not match.
create or alter procedure sstr.index_info_should_match_multi_column_order_and_direction
as
begin
    exec dbo.index_info_setup;

    if object_id('dbo.__sstr_ixinfo_multi', 'U') is not null
        drop table dbo.__sstr_ixinfo_multi;

    create table dbo.__sstr_ixinfo_multi (A int not null, B int not null, C int null);
    create index IX_ixinfo_multi on dbo.__sstr_ixinfo_multi (A ASC, B DESC);

    declare @ok int =
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_multi(A asc, B desc)', null));
    exec Assert.Equals @ok, 1;

    declare @reordered int =
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_multi(B desc, A asc)', null));
    exec Assert.Equals @reordered, 0;

    declare @wrongdir int =
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_multi(A asc, B asc)', null));
    exec Assert.Equals @wrongdir, 0;

    declare @prefix int =
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_multi(A)', null));
    exec Assert.Equals @prefix, 0;

    drop table dbo.__sstr_ixinfo_multi;
    exec dbo.index_info_teardown;
end
go

-- 22. Bracketed column names in the spec are normalized.
create or alter procedure sstr.index_info_should_handle_bracketed_columns
as
begin
    exec dbo.index_info_setup;

    declare @count int =
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl([Price] DESC)', null));
    exec Assert.Equals @count, 1;

    exec dbo.index_info_teardown;
end
go

-- 23. Explicit ASC matches ascending indexes and does not match descending ones.
create or alter procedure sstr.index_info_should_respect_explicit_asc
as
begin
    exec dbo.index_info_setup;

    declare @code int =
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl(Code asc)', null));
    exec Assert.Equals @code, 1;

    declare @price int =
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl(Price asc)', null));
    exec Assert.Equals @price, 0;

    exec dbo.index_info_teardown;
end
go

-- 24. Data compression is reported when uniform across partitions.
create or alter procedure sstr.index_info_should_report_data_compression
as
begin
    exec dbo.index_info_setup;

    declare @cmp tinyint =
        (select data_compression from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'IX_ixinfo_price'));
    declare @cmp_i int = @cmp;
    exec Assert.Equals @cmp_i, 0;  -- default compression is NONE

    exec dbo.index_info_teardown;
end
go

-- 25. Disabled index is still reported.
create or alter procedure sstr.index_info_should_report_disabled_index
as
begin
    exec dbo.index_info_setup;

    alter index IX_ixinfo_price on dbo.__sstr_ixinfo_tbl disable;

    declare @disabled bit =
        (select is_disabled from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'IX_ixinfo_price'));
    exec Assert.Equals @disabled, 1;

    exec dbo.index_info_teardown;
end
go

set quoted_identifier on;
go

-- 26. Filtered index reports has_filter and filter_definition.
create or alter procedure sstr.index_info_should_report_filtered_index
as
begin
    exec dbo.index_info_setup;

    if not exists (select 1 from sys.indexes where name = N'IX_ixinfo_filtered'
                   and object_id = object_id('dbo.__sstr_ixinfo_tbl'))
        create index IX_ixinfo_filtered on dbo.__sstr_ixinfo_tbl (Code) where Code is not null;

    declare @has_filter bit =
        (select has_filter from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'IX_ixinfo_filtered'));
    declare @has_filter_i int = @has_filter;
    exec Assert.Equals @has_filter_i, 1, N'has_filter';

    declare @filter nvarchar(4000) =
        (select cast(filter_definition as nvarchar(4000))
         from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'IX_ixinfo_filtered'));

    declare @filter_eq bit = $(SchemaName).index_filter_equals(@filter, N'[Code] IS NOT NULL');
    declare @filter_eq_i int = @filter_eq;
    
    exec Assert.Equals @filter_eq_i, 1, N'filter_definition';

    exec dbo.index_info_teardown;
end
go

-- 27. Returns zero rows for a missing table when a name is also given.
create or alter procedure sstr.index_info_should_return_empty_for_missing_table
as
begin
    declare @count int =
        (select count(*) from $(SchemaName).index_info(N'dbo.__sstr_no_such_table', N'IX_ixinfo_price'));
    exec Assert.Equals @count, 0;
end
go

-- 28. Null or empty table returns all indexes with the given name in the current database.
create or alter procedure sstr.index_info_should_treat_null_table_as_wildcard
as
begin
    exec dbo.index_info_setup;

    declare @count int =
        (select count(*) from $(SchemaName).index_info(null, N'UX_ixinfo_code'));
    exec Assert.Equals @count, 1;

    exec dbo.index_info_teardown;
end
go

-- 29. Unique-constraint backed index is flagged correctly.
create or alter procedure sstr.index_info_should_report_unique_constraint
as
begin
    exec dbo.index_info_setup;

    if not exists (select 1 from sys.key_constraints where name = N'UQ___sstr_ixinfo_tbl_code')
        alter table dbo.__sstr_ixinfo_tbl add constraint UQ___sstr_ixinfo_tbl_code unique (Code);

    declare @is_uq bit =
        (select is_unique_constraint from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_tbl', N'UQ___sstr_ixinfo_tbl_code'));
    exec Assert.Equals @is_uq, 1;

    exec dbo.index_info_teardown;
end
go

-- 30. Key columns are reported in ordinal order for a multi-column index.
create or alter procedure sstr.index_info_should_order_key_columns_by_ordinal
as
begin
    exec dbo.index_info_setup;

    if object_id('dbo.__sstr_ixinfo_multi', 'U') is not null
        drop table dbo.__sstr_ixinfo_multi;

    create table dbo.__sstr_ixinfo_multi (A int not null, B int not null);
    create index IX_ixinfo_multi on dbo.__sstr_ixinfo_multi (B, A);

    declare @keys nvarchar(4000) =
        (select cast(key_columns as nvarchar(4000))
         from $(SchemaName).index_info(N'dbo.__sstr_ixinfo_multi', N'IX_ixinfo_multi'));
    exec Assert.Equals @keys, N'[B], [A]';

    drop table dbo.__sstr_ixinfo_multi;
    exec dbo.index_info_teardown;
end
go