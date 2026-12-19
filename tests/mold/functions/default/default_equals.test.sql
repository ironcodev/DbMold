create or alter procedure sstr.default_equals_single_literal_and_parenthesis
as
begin
    declare @a nvarchar(max) = N'(42)';
    declare @b nvarchar(max) = N'42';
    declare @eq bit = $(SchemaName).default_equals(@a, @b);
    exec Assert.IsTrue @eq, 'default: (42) equals 42';
end;
go

create or alter procedure sstr.default_equals_double_parenthesis_and_literal
as
begin
    declare @a nvarchar(max) = N'((42))';
    declare @b nvarchar(max) = N'42';
    declare @eq bit = $(SchemaName).default_equals(@a, @b);
    exec Assert.IsTrue @eq, 'default: ((42)) equals 42';
end;
go

create or alter procedure sstr.default_equals_function_case_insensitive
as
begin
    declare @a nvarchar(max) = N'getdate()';
    declare @b nvarchar(max) = N'GETDATE()';
    declare @eq bit = $(SchemaName).default_equals(@a, @b);
    exec Assert.IsTrue @eq, 'default: getdate() equals GETDATE()';
end;
go

create or alter procedure sstr.default_equals_arithmetic_precedence_differs
as
begin
    declare @a nvarchar(max) = N'(1)+(2)';
    declare @b nvarchar(max) = N'1+2';
    declare @eq bit = $(SchemaName).default_equals(@a, @b);
    exec Assert.IsFalse @eq, 'default: (1)+(2) differs from 1+2';
end;
go

create or alter procedure sstr.default_equals_literal_case_sensitive
as
begin
    declare @a nvarchar(max) = N'''ABC''';
    declare @b nvarchar(max) = N'''abc''';
    declare @eq bit = $(SchemaName).default_equals(@a, @b);
    exec Assert.IsFalse @eq, 'default: ''ABC'' differs from ''abc''';
end;
go

create or alter procedure sstr.default_equals_both_null
as
begin
    declare @a nvarchar(max) = null;
    declare @b nvarchar(max) = null;
    declare @eq bit = $(SchemaName).default_equals(@a, @b);
    exec Assert.IsTrue @eq, 'default: null equals null';
end;
go

create or alter procedure sstr.default_equals_one_null
as
begin
    declare @a nvarchar(max) = N'42';
    declare @b nvarchar(max) = null;
    declare @eq bit = $(SchemaName).default_equals(@a, @b);
    exec Assert.IsFalse @eq, 'default: 42 differs from null';
end;
go