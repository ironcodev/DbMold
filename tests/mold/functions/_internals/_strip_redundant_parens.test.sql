-- ---------------------------------------------------------------------
-- internal: _strip_redundant_parens
-- ---------------------------------------------------------------------
create or alter procedure sstr.strip_redundant_parens_nothing_to_strip
as
begin
    declare @in nvarchar(max) = N'Price > 0 and Qty >= 1';
    declare @e nvarchar(max) = $(SchemaName)._strip_redundant_parens(@in);
    exec Assert.MaxEquals @e, N'Price > 0 and Qty >= 1', 'strip: no parens to strip';
end;
go

create or alter procedure sstr.strip_redundant_parens_outer_and_single_literal
as
begin
    declare @in nvarchar(max) = N'([Price]>(0) AND [Qty]>=(1))';
    declare @e nvarchar(max) = $(SchemaName)._strip_redundant_parens(@in);
    exec Assert.MaxEquals @e, N'[Price]>0 AND [Qty]>=1', 'strip: outer + single-literal parens removed';
end;
go

create or alter procedure sstr.strip_redundant_parens_expression_parens_preserved
as
begin
    declare @in nvarchar(max) = N'([Price]>(0+1) AND [Qty]>=(1))';
    declare @e nvarchar(max) = $(SchemaName)._strip_redundant_parens(@in);
    exec Assert.MaxEquals @e, N'[Price]>(0+1) AND [Qty]>=1', 'strip: expression parens preserved';
end;
go

create or alter procedure sstr.strip_redundant_parens_literal_parens_preserved
as
begin
    declare @in nvarchar(max) = N'Code <> ''('' AND Qty >= (1)';
    declare @e nvarchar(max) = $(SchemaName)._strip_redundant_parens(@in);
    exec Assert.MaxEquals @e, N'Code <> ''('' AND Qty >= 1', 'strip: literal parens kept, literal-number parens removed';
end;
go

create or alter procedure sstr.strip_redundant_parens_subquery_preserved
as
begin
    declare @in nvarchar(max) = N'Id IN (SELECT Id FROM dbo.T)';
    declare @e nvarchar(max) = $(SchemaName)._strip_redundant_parens(@in);
    exec Assert.MaxEquals @e, N'Id IN (SELECT Id FROM dbo.T)', 'strip: subquery parens preserved';
end;
go