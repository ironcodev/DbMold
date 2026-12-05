/* --- HAPPY PATH: Integers --- */

create or alter procedure sstr.is_decimal_returns_true_for_positive_integer
as
begin
    declare @r bit = $(SchemaName).is_decimal(N'123');
    exec Assert.Equals @r, 1;
end
go

create or alter procedure sstr.is_decimal_returns_true_for_zero
as
begin
    declare @r bit = $(SchemaName).is_decimal(N'0');
    exec Assert.Equals @r, 1;
end
go

create or alter procedure sstr.is_decimal_returns_true_for_negative_integer
as
begin
    -- Assuming is_integer handles the negative sign
    declare @r bit = $(SchemaName).is_decimal(N'-123');
    exec Assert.Equals @r, 1;
end
go

/* --- HAPPY PATH: Decimals --- */

create or alter procedure sstr.is_decimal_returns_true_for_standard_decimal
as
begin
    declare @r bit = $(SchemaName).is_decimal(N'123.45');
    exec Assert.Equals @r, 1;
end
go

create or alter procedure sstr.is_decimal_returns_true_for_decimal_with_leading_zero
as
begin
    declare @r bit = $(SchemaName).is_decimal(N'0.5');
    exec Assert.Equals @r, 1;
end
go

create or alter procedure sstr.is_decimal_returns_true_for_negative_decimal
as
begin
    declare @r bit = $(SchemaName).is_decimal(N'-12.34');
    exec Assert.Equals @r, 1;
end
go

/* --- EDGE CASES: Dot Placement --- */

create or alter procedure sstr.is_decimal_returns_true_for_leading_dot
as
begin
    -- Logic check: @left will be '', @right will be '5'. calls is_integer('5')
    declare @r bit = $(SchemaName).is_decimal(N'.5');
    exec Assert.Equals @r, 1;
end
go

create or alter procedure sstr.is_decimal_returns_true_for_trailing_dot
as
begin
    -- Logic check: @left will be '10', @right will be ''. calls is_integer('10')
    declare @r bit = $(SchemaName).is_decimal(N'10.');
    exec Assert.Equals @r, 1;
end
go

create or alter procedure sstr.is_decimal_returns_false_for_single_dot
as
begin
    -- Logic check: @left='', @right=''. returns 0.
    declare @r bit = $(SchemaName).is_decimal(N'.');
    exec Assert.Equals @r, 0;
end
go

create or alter procedure sstr.is_decimal_returns_false_for_multiple_dots
as
begin
    -- Logic check: charindex finds first dot. @left='1', @right='2.3'. 
    -- is_integer('2.3') should be false.
    declare @r bit = $(SchemaName).is_decimal(N'1.2.3');
    exec Assert.Equals @r, 0;
end
go

/* --- NEGATIVE PATH: Invalid Strings --- */

create or alter procedure sstr.is_decimal_returns_false_for_empty_string
as
begin
    declare @r bit = $(SchemaName).is_decimal(N'');
    exec Assert.Equals @r, 0;
end
go

create or alter procedure sstr.is_decimal_returns_false_for_whitespace
as
begin
    -- Depends on is_empty behavior, usually whitespace is not 'empty' but not a decimal
    declare @r bit = $(SchemaName).is_decimal(N'   ');
    exec Assert.Equals @r, 0;
end
go

create or alter procedure sstr.is_decimal_returns_false_for_alphabetic_string
as
begin
    declare @r bit = $(SchemaName).is_decimal(N'abc');
    exec Assert.Equals @r, 0;
end
go

create or alter procedure sstr.is_decimal_returns_false_for_mixed_alphanumeric
as
begin
    declare @r bit = $(SchemaName).is_decimal(N'12a.5');
    exec Assert.Equals @r, 0;
end
go

create or alter procedure sstr.is_decimal_returns_false_for_string_with_commas
as
begin
    -- Commas are usually not allowed in standard decimal parsing unless handled
    declare @r bit = $(SchemaName).is_decimal(N'1,234.56');
    exec Assert.Equals @r, 0;
end
go

create or alter procedure sstr.is_decimal_returns_false_for_scientific_notation
as
begin
    -- Standard is_integer usually fails on 'e'
    declare @r bit = $(SchemaName).is_decimal(N'1e10');
    exec Assert.Equals @r, 0;
end
go
