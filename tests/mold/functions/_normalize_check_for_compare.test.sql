-- ---------------------------------------------------------------------
-- internal: _normalize_check_constraint_for_compare
-- ---------------------------------------------------------------------
create or alter procedure sstr.normalize_check_constraint_for_compare_basic_lowercase
as
begin
    declare @in nvarchar(max) = N'Price > 0 and Qty >= 1';
    declare @e nvarchar(max) = $(SchemaName)._normalize_check_constraint_for_compare(@in);
        exec Assert.MaxEquals @e, N'price>0 and qty>=1', 'norm-check: basic lowercase';
end;
go

create or alter procedure sstr.normalize_check_constraint_for_compare_parens_brackets
as
begin
    declare @in nvarchar(max) = N'([Price]>(0) AND [Qty]>=(1))';
    declare @e nvarchar(max) = $(SchemaName)._normalize_check_constraint_for_compare(@in);
    exec Assert.MaxEquals @e, N'price>0 and qty>=1', 'norm-check: literal+outer parens, brackets, case';
end;
go