-- =============================================
-- Tests for $(SchemaName)._normalize_default
-- =============================================

create or alter procedure sstr.normalize_default_should_strip_double_parens
as
begin
    declare @r nvarchar(4000) = $(SchemaName)._normalize_default(N'((10))');
    exec Assert.Equals @r, '10';
end
go

create or alter procedure sstr.normalize_default_should_strip_single_parens
as
begin
    declare @r nvarchar(4000) = $(SchemaName)._normalize_default(N'(0)');
    exec Assert.Equals @r, '0';
end
go

create or alter procedure sstr.normalize_default_should_preserve_function_call
as
begin
    declare @r nvarchar(4000) = $(SchemaName)._normalize_default(N'(getdate())');
    exec Assert.Equals @r, 'getdate()';
end
go

create or alter procedure sstr.normalize_default_should_handle_null
as
begin
    declare @r nvarchar(4000) = $(SchemaName)._normalize_default(null);
    exec Assert.IsNull @r;
end
go

create or alter procedure sstr.normalize_default_should_trim_whitespace
as
begin
    declare @r nvarchar(4000) = $(SchemaName)._normalize_default(N'  ((42))  ');
    exec Assert.Equals @r, '42';
end
go