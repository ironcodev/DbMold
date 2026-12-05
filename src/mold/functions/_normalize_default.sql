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
    @value nvarchar(max)
)
returns nvarchar(max)
as
begin
    if @value is null
        return null;

    declare @v nvarchar(max) = ltrim(rtrim(@value));
    declare @i int = 0;

    -- Strip wrapping parentheses up to 20 levels deep.
    while @i < 20
      and len(@v) >= 2
      and left(@v, 1) = N'('
      and right(@v, 1) = N')'
    begin
        set @v = ltrim(rtrim(substring(@v, 2, len(@v) - 2)));
        set @i += 1;
    end

    return @v;
end;
go