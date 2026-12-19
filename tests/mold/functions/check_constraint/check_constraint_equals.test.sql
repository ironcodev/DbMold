-- ---------------------------------------------------------------------
-- check_constraint_equals
-- ---------------------------------------------------------------------
create or alter procedure sstr.check_constraint_equals_keyword_case_and_literal_parens
as
begin
    declare @a nvarchar(max) = 'Price > 0 and Qty >= 1';
    declare @b nvarchar(max) = '([Price]>(0) AND [Qty]>=(1))';
    declare @eq bit = $(SchemaName).check_constraint_equals(@a, @b);
    exec Assert.IsTrue @eq, 'check: keyword case + single-literal parens + brackets';
end;
go

create or alter procedure sstr.check_constraint_equals_keyword_case
as
begin
    declare @a nvarchar(max) = N'price > 10';
    declare @b nvarchar(max) = N'Price > 10';
    declare @eq bit = $(SchemaName).check_constraint_equals(@a, @b);
    exec Assert.IsTrue @eq, 'check: price > 10 equals Price > 10';
end;
go

create or alter procedure sstr.check_constraint_equals_bracketed_identifier
as
begin
    declare @a nvarchar(max) = N'Price > 10';
    declare @b nvarchar(max) = N'[price] > 10';
    declare @eq bit = $(SchemaName).check_constraint_equals(@a, @b);
    exec Assert.IsTrue @eq, 'check: Price > 10 equals [price] > 10';
end;
go

create or alter procedure sstr.check_constraint_equals_outer_parenthesis
as
begin
    declare @a nvarchar(max) = N'[price] > 10';
    declare @b nvarchar(max) = N'(price > 10)';
    declare @eq bit = $(SchemaName).check_constraint_equals(@a, @b);
    exec Assert.IsTrue @eq, 'check: [price] > 10 equals (price > 10)';
end;
go

create or alter procedure sstr.check_constraint_equals_outer_parenthesis_and_brackets
as
begin
    declare @a nvarchar(max) = N'(price > 10)';
    declare @b nvarchar(max) = N'([price] > 10)';
    declare @eq bit = $(SchemaName).check_constraint_equals(@a, @b);
    exec Assert.IsTrue @eq, 'check: (price > 10) equals ([price] > 10)';
end;
go

create or alter procedure sstr.check_constraint_equals_structural_parens_preserved
as
begin
    declare @a nvarchar(max) = N'(A = 1) OR (B = 2)';
    declare @b nvarchar(max) = N'A = 1 OR B = 2';
    declare @eq bit = $(SchemaName).check_constraint_equals(@a, @b);
    exec Assert.IsFalse @eq, 'check: structural (A=1) OR (B=2) differs from A=1 OR B=2';
end;
go

create or alter procedure sstr.check_constraint_equals_literal_case_sensitive
as
begin
    declare @a nvarchar(max) = N'Code <> ''A''';
    declare @b nvarchar(max) = N'Code <> ''a''';
    declare @eq bit = $(SchemaName).check_constraint_equals(@a, @b);
    exec Assert.IsFalse @eq, 'check: Code <> ''A'' differs from Code <> ''a''';
end;
go

create or alter procedure sstr.check_constraint_equals_literal_parens_preserved
as
begin
    declare @a nvarchar(max) = N'Code <> ''(''';
    declare @b nvarchar(max) = N'Code <> '')''';
    declare @eq bit = $(SchemaName).check_constraint_equals(@a, @b);
    exec Assert.IsFalse @eq, 'check: Code <> ''('' differs from Code <> '')''';
end;
go

create or alter procedure sstr.check_constraint_equals_arithmetic_precedence
as
begin
    declare @a nvarchar(max) = N'((1+2)*3)';
    declare @b nvarchar(max) = N'1+2*3';
    declare @eq bit = $(SchemaName).check_constraint_equals(@a, @b);
    exec Assert.IsFalse @eq, 'check: ((1+2)*3) differs from 1+2*3';
end;
go

create or alter procedure sstr.check_constraint_equals_both_null
as
begin
    declare @a nvarchar(max) = null;
    declare @b nvarchar(max) = null;
    declare @eq bit = $(SchemaName).check_constraint_equals(@a, @b);
    exec Assert.IsTrue @eq, 'check: null equals null';
end;
go

create or alter procedure sstr.check_constraint_equals_one_null
as
begin
    declare @a nvarchar(max) = N'price > 10';
    declare @b nvarchar(max) = null;
    declare @eq bit = $(SchemaName).check_constraint_equals(@a, @b);
    exec Assert.IsFalse @eq, 'check: price > 10 differs from null';
end;
go