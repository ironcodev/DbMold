-- =============================================
-- $(SchemaName)._normalize_check_expression
-- =============================================
-- Normalizes a CHECK constraint expression for structural comparison.
-- sys.check_constraints.definition returns SQL Server's normalized form
-- (bracketed identifiers, redundant parentheses around operands), which never
-- equals the caller's raw expression text. This helper maps both sides to one
-- canonical form: lowercase, no whitespace, no bracket / double-quote
-- identifier quoting, and no parentheses.
--
-- Signature:
--   create or alter function $(SchemaName)._normalize_check_expression
--   (
--       @expression nvarchar(max)
--   )
--   returns nvarchar(max)
--
-- Notes:
--   - null -> null; the empty string -> N''.
--   - The comparison is structural, not semantic: expressions that differ only
--     in whitespace, identifier quoting, parentheses or letter case compare
--     equal. Grouping parentheses are also collapsed (e.g. "a and (b or c)"
--     vs "(a and b) or c"), so a caller must accept that edge case.
--   - Whitespace inside string literals is removed too (N'a b' -> N'ab').
--
-- Depends on: nothing.
-- =============================================
create or alter function $(SchemaName)._normalize_check_expression
(
    @expression nvarchar(max)
)
returns nvarchar(max)
as
begin
    if @expression is null
        return null;

    declare @result nvarchar(max) = lower(@expression);

    -- Whitespace: space, tab, line feed, carriage return.
    set @result = replace(@result, N' ',      N'');
    set @result = replace(@result, nchar(9),  N'');
    set @result = replace(@result, nchar(10), N'');
    set @result = replace(@result, nchar(13), N'');

    -- Identifier quoting.
    set @result = replace(@result, N'[', N'');
    set @result = replace(@result, N']', N'');
    set @result = replace(@result, N'"', N'');

    -- Parentheses (SQL Server adds redundant pairs when it normalizes).
    set @result = replace(@result, N'(', N'');
    set @result = replace(@result, N')', N'');

    return @result;
end;
go
