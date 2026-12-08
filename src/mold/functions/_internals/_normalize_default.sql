-- =============================================
-- $(SchemaName)._normalize_default
-- =============================================
-- Normalizes a default-constraint definition for comparison.
--
--   - trims whitespace
--   - strips wrapping parentheses (repeatedly, up to 10 levels)
--
-- Examples:
--   '((10))'      -> '10'
--   '(getdate())' -> 'getdate()'
--   'N''x'''      -> 'N''x'''
--   null          -> null
-- =============================================
create or alter function $(SchemaName)._normalize_default
(
    @default nvarchar(max)
)
returns nvarchar(max)
as
begin
    if @default is null return null;

    -- Peel one balanced outer wrapper (trim is inside the helper)
    declare @s1 nvarchar(max) = $(SchemaName)._strip_one_outer_paren(@default);

    -- Try a second peel
    declare @s2 nvarchar(max) = $(SchemaName)._strip_one_outer_paren(@s1);

    -- If the second peel actually removed another wrapper AND the inner
    -- expression is a simple value (no top-level binary operator), take it.
    -- Otherwise keep the single-peel result.
    if @s2 <> @s1 and $(SchemaName)._is_simple_value(@s2) = 1
        return @s2;

    return @s1;
end;
go