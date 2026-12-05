set ansi_nulls on;
set quoted_identifier on;
go
-- =============================================
-- Tests for $(SchemaName).column_dependencies
-- =============================================

create or alter procedure dbo.column_dependencies_setup
as
begin
    -- Clean first, in dependency order (view -> FK child -> base table).
    exec dbo.column_dependencies_teardown

    create table dbo.__sstr_dep_tbl
    (
        Id      int           not null constraint PK_dep_tbl PRIMARY KEY,
        Price   decimal(18,2) not null constraint UQ_dep_tbl_price UNIQUE,
        Qty     int           not null,
        Total   as (Price * Qty) PERSISTED
    );

    create table dbo.__sstr_dep_ref
    (
        Id      int           not null constraint PK_dep_ref PRIMARY KEY,
        Price   decimal(18,2) not null,
        constraint FK_dep_ref_tbl FOREIGN KEY (Price)
            REFERENCES dbo.__sstr_dep_tbl(Price)
    );

    exec(N'create view dbo.__sstr_dep_vw with SCHEMABINDING
           as select Id, Price from dbo.__sstr_dep_tbl;');

    create index IX_dep_tbl_price on dbo.__sstr_dep_tbl(Price);
    create STATISTICS ST_dep_tbl_qty on dbo.__sstr_dep_tbl(Qty);
end
go

create or alter procedure dbo.column_dependencies_teardown
as
begin
    if object_id(N'dbo.__sstr_dep_vw',       N'V') is not null drop view  dbo.__sstr_dep_vw;
    if object_id(N'dbo.__sstr_dep_plain_vw', N'V') is not null drop view  dbo.__sstr_dep_plain_vw;
    if object_id(N'dbo.__sstr_dep_ref',      N'U') is not null drop table dbo.__sstr_dep_ref;
    if object_id(N'dbo.__sstr_dep_tbl',      N'U') is not null drop table dbo.__sstr_dep_tbl;
end
go

create or alter procedure sstr.column_dependencies_finds_all_kinds_for_price
as
begin
    exec dbo.column_dependencies_setup;

    declare @deps table (dependency nvarchar(1000), type nvarchar(64));
    insert @deps
    select dependency, type
    from $(SchemaName).column_dependencies(N'dbo.__sstr_dep_tbl.Price');

    declare @has_index bit = case when exists (select 1 from @deps where type = N'index')           then 1 else 0 end;
    declare @has_fk    bit = case when exists (select 1 from @deps where type = N'foreign key')     then 1 else 0 end;
    declare @has_comp  bit = case when exists (select 1 from @deps where type = N'computed column') then 1 else 0 end;
    declare @has_view  bit = case when exists (select 1 from @deps where type = N'view')            then 1 else 0 end;

    exec Assert.Equals @has_index, 1;
    exec Assert.Equals @has_fk,    1;
    exec Assert.Equals @has_comp,  1;
    exec Assert.Equals @has_view,  1;
end
go

create or alter procedure sstr.column_dependencies_finds_user_stats_and_computed
as
begin
    exec dbo.column_dependencies_setup;

    declare @deps table (dependency nvarchar(1000), type nvarchar(64));
    insert @deps
    select dependency, type
    from $(SchemaName).column_dependencies(N'dbo.__sstr_dep_tbl.Qty');

    declare @has_stats bit = case when exists (select 1 from @deps where type = N'statistics')      then 1 else 0 end;
    declare @has_comp  bit = case when exists (select 1 from @deps where type = N'computed column') then 1 else 0 end;
    declare @has_idx   bit = case when exists (select 1 from @deps where type = N'index')           then 1 else 0 end;

    exec Assert.Equals @has_stats, 1;
    exec Assert.Equals @has_comp,  1;
    exec Assert.Equals @has_idx,   0;
end
go

create or alter procedure sstr.column_dependencies_pk_reported_as_index
as
begin
    exec dbo.column_dependencies_setup;
    
    if object_id(N'dbo.__sstr_dep_vw',       N'V') is not null drop view  dbo.__sstr_dep_vw;
    if object_id(N'dbo.__sstr_dep_plain_vw', N'V') is not null drop view  dbo.__sstr_dep_plain_vw;
    
    declare @deps table (dependency nvarchar(1000), type nvarchar(64));
    insert @deps
    select dependency, type
    from $(SchemaName).column_dependencies(N'dbo.__sstr_dep_tbl.Id');

    declare @cnt int, @idx_cnt int, @other_cnt int;
    select @cnt       = count(*) from @deps;
    select @idx_cnt   = count(*) from @deps where type = N'index';
    select @other_cnt = count(*) from @deps where type <> N'index';

    exec Assert.Equals @cnt,       1;
    exec Assert.Equals @idx_cnt,   1;
    exec Assert.Equals @other_cnt, 0;
end
go

create or alter procedure sstr.column_dependencies_missing_column_returns_empty
as
begin
    exec dbo.column_dependencies_setup;

    declare @cnt int;
    select @cnt = count(*)
    from $(SchemaName).column_dependencies(N'dbo.__sstr_dep_tbl.NoSuchColumn');

    exec Assert.Equals @cnt, 0;
end
go

create or alter procedure sstr.column_dependencies_missing_table_returns_empty
as
begin
    exec dbo.column_dependencies_setup;

    declare @cnt int;
    select @cnt = count(*)
    from $(SchemaName).column_dependencies(N'dbo.__sstr_no_such_table.x');

    exec Assert.Equals @cnt, 0;
end
go

create or alter procedure sstr.column_dependencies_plain_view_not_reported
as
begin
    exec dbo.column_dependencies_setup;

    exec(N'create view dbo.__sstr_dep_plain_vw as select Id, Price from dbo.__sstr_dep_tbl;');

    declare @has_view bit = case when exists (
        select 1 from $(SchemaName).column_dependencies(N'dbo.__sstr_dep_tbl.Price')
        where type = N'view'
          and dependency = N'[dbo].[__sstr_dep_plain_vw]'
    ) then 1 else 0 end;

    exec Assert.Equals @has_view, 0;
end
go