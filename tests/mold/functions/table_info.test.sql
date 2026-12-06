set ansi_nulls on
go

set quoted_identifier on
go
-- =============================================
-- Tests for $(SchemaName).column_info
-- (using in table mode)
-- =============================================

create or alter procedure dbo.table_info_setup
as
begin
    -- Drop tables from previous runs.
    if object_id('dbo.__sstr_ti_tbl1', 'U') is not null
        drop table dbo.__sstr_ti_tbl1;

    create table dbo.__sstr_ti_tbl1
    (
        Id int not null primary key,
        Name nvarchar(50) null
    );
end
go

create or alter procedure dbo.table_info_teardown
as
begin
    if object_id('dbo.__sstr_ti_tbl1', 'U') is not null
        drop table dbo.__sstr_ti_tbl1;
end
go

-- 1. A superset of a composite primary key does not match.
create or alter procedure sstr.table_info_should_return_2_for_two_column_tbl
as
begin
    exec dbo.table_info_setup;

    declare @count int;

    set @count = (select count(*) from $(SchemaName).column_info('dbo.__sstr_ti_tbl1'));

    exec Assert.Equals @count, 2;

    exec dbo.table_info_teardown;
end
go
