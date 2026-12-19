-- =============================================
-- Tests for $(SchemaName)._index_column_info
-- =============================================

-- 1. Plain name -> ascending.
create or alter procedure sstr._index_column_info_should_parse_plain_name
as
begin
    declare @name sysname, @sort nvarchar(20), @valid bit;
    select @name = [name], @sort = sort_order, @valid = sort_order_valid
    from $(SchemaName)._index_column_info(N'Code');

    exec Assert.Equals @name, N'Code';
    exec Assert.Equals @sort, N'ASC';
    exec Assert.Equals @valid, 1;
end
go

-- 2. Bracketed name -> brackets stripped.
create or alter procedure sstr._index_column_info_should_strip_brackets
as
begin
    declare @name sysname, @sort nvarchar(20), @valid bit;
    select @name = [name], @sort = sort_order, @valid = sort_order_valid
    from $(SchemaName)._index_column_info(N'[Code]');

    exec Assert.Equals @name, N'Code';
    exec Assert.Equals @sort, N'ASC';
    exec Assert.Equals @valid, 1;
end
go

-- 3. Object form with descending sort.
create or alter procedure sstr._index_column_info_should_parse_desc_object
as
begin
    declare @name sysname, @sort nvarchar(20), @valid bit;
    select @name = [name], @sort = sort_order, @valid = sort_order_valid
    from $(SchemaName)._index_column_info(N'{"name":"Price","sort":"desc"}');

    exec Assert.Equals @name, N'Price';
    exec Assert.Equals @sort, N'DESC';
    exec Assert.Equals @valid, 1;
end
go

-- 4. Sort is case-insensitive.
create or alter procedure sstr._index_column_info_should_normalize_sort_case
as
begin
    declare @sort nvarchar(20), @valid bit;
    select @sort = sort_order, @valid = sort_order_valid
    from $(SchemaName)._index_column_info(N'{"name":"Price","sort":"ASC"}');

    exec Assert.Equals @sort, N'ASC';
    exec Assert.Equals @valid, 1;
end
go

-- 5. Object without sort -> ascending.
create or alter procedure sstr._index_column_info_should_default_missing_sort
as
begin
    declare @name sysname, @sort nvarchar(20), @valid bit;
    select @name = [name], @sort = sort_order, @valid = sort_order_valid
    from $(SchemaName)._index_column_info(N'{"name":"Price"}');

    exec Assert.Equals @name, N'Price';
    exec Assert.Equals @sort, N'ASC';
    exec Assert.Equals @valid, 1;
end
go

-- 6. Invalid sort -> valid = 0.
create or alter procedure sstr._index_column_info_should_flag_invalid_sort
as
begin
    declare @sort nvarchar(20), @valid bit;
    select @sort = sort_order, @valid = sort_order_valid
    from $(SchemaName)._index_column_info(N'{"name":"Price","sort":"bogus"}');

    exec Assert.Equals @sort, N'BOGUS';
    exec Assert.Equals @valid, 0;
end
go

-- 7. Trims surrounding whitespace in names.
create or alter procedure sstr._index_column_info_should_trim_whitespace
as
begin
    declare @name sysname;
    select @name = [name]
    from $(SchemaName)._index_column_info(N'  Code  ');

    exec Assert.Equals @name, N'Code';
end
go
