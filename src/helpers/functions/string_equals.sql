-- =============================================
-- $(SchemaName).string_equals
-- =============================================
-- Based on given collation returns:
--      0 if @a and @b are not equal
--      1 if @a and @b are equal
--      NULL if @collation is not recognized
--
-- @trim        1 = trim both values before comparing
-- @collation   a collation to perfrm comparison on it (default is Latin1_General_100_CI_AS_SC)
--
-- Null is treated as the empty string, so string_equals(null, '', ...) = 1.
-- That matches the two-value semantics of a string comparison; if a
-- caller needs null to be distinct from '', check @a is null and @b is
-- null before calling.
--
-- Examples:
--   string_equals(N' a ',   N'a', 1,    null) -> 1 -- trim, case-insensitive
--   string_equals(N'a'  ,   N'A', 0,      '') -> 1 -- no trim, case-insensitive
--   string_equals(N'a'  ,   N'A', 0, 'cs-as') -> 0 -- no trim, case-sensitive
-- =============================================
create or alter function $(SchemaName).string_equals
(
    @a          nvarchar(max),
    @b          nvarchar(max),
    @trim       bit,
    @collation sysname
)
returns bit
as
begin
    return case
        when $(SchemaName).string_compare(@a, @b, @trim, @collation) = 0
            then 1
        else 0
    end;
end
go