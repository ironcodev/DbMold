-- =============================================
-- Tests for $(SchemaName)._normalize_check_expression
-- =============================================

create or alter procedure sstr.normalize_check_expression_should_handle_null
as
begin
    declare @r nvarchar(4000) = $(SchemaName)._normalize_check_expression(null);
    exec Assert.IsNull @r;
end
go

create or alter procedure sstr.normalize_check_expression_should_strip_quoting_and_parens
as
begin
    declare @r nvarchar(4000) = $(SchemaName)._normalize_check_expression(N'([Price] > (0))');
    exec Assert.Equals @r, '[Price] > (0)';
end
go

create or alter procedure sstr.normalize_check_expression_should_strip_whitespace
as
begin
    declare @r nvarchar(4000) = $(SchemaName)._normalize_check_expression(N'  [Code]   <>   [Other]  ');
    exec Assert.Equals @r, '[Code]   <>   [Other]';
end
go

create or alter procedure sstr.normalize_check_expression_should_match_sql_server_form
as
begin
    declare @raw nvarchar(4000) = $(SchemaName)._normalize_check_expression(N'Price > 0 and Qty >= 1');
    declare @catalog nvarchar(4000) = $(SchemaName)._normalize_check_expression(N'([Price]>(0) AND [Qty]>=(1))');
    declare @eq bit = $(SchemaName).check_constraint_equals(@raw, @catalog)
    exec Assert.IsTrue @eq;
end
go
