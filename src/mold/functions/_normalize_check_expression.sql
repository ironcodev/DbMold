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
    if @expression is null return null;

    -- First peel: one balanced outer wrapper (literal-aware helper)
    declare @s1 nvarchar(max) = $(SchemaName)._strip_one_outer_paren(@expression);

    -- Second peel is allowed ONLY if the inner expression is a simple value.
    -- This collapses ((1)) -> 1 but leaves ((A) OR (B)) -> (A) OR (B).
    declare @s2 nvarchar(max) = $(SchemaName)._strip_one_outer_paren(@s1);

    if @s2 <> @s1 and $(SchemaName)._is_simple_value(@s2) = 1
        return @s2;

    return @s1;
end;
go
