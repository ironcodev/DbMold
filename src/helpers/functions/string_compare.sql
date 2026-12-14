create or alter function dbo.__string_compare_case(@collation sysname)
returns nvarchar(max)
as
begin
    declare @result nvarchar(max)
    declare @collation_name sysname
    declare @collation_short_name sysname
    
    select
        @collation_name = [left],
        @collation_short_name = [right]
    from $(SchemaName).split_pair(@collation, N':')
    where len(trim(isnull([left] + [right], N''))) > 0

    if @collation_name is not null and @collation_short_name is not null
        set @result = N'
    if @c in (N''' + @collation_name + ''', N''' + @collation_short_name + ''')
        return case
                 when ' + $(SchemaName)._collator('@a', @collation_short_name) + ' collate ' + @collation_name + '
                    = ' + $(SchemaName)._collator('@b', @collation_short_name) + ' collate ' + @collation_name + ' then 0
                 when ' + $(SchemaName)._collator('@a', @collation_short_name) + ' collate ' + @collation_name + '
                    < ' + $(SchemaName)._collator('@b', @collation_short_name) + ' collate ' + @collation_name + ' then -1
                 else 1
               end;
'
    return @result
end
go

declare @_string_compare_query nvarchar(max)

set @_string_compare_query = N'
-- =============================================
-- $(SchemaName).string_compare
-- =============================================
-- Based on given collation returns:
--       0 if @a and @b are equal
--       1 if @a is greater than @b
--      -1 if @a is lower than @b
--      NULL if @collation is not recognized
--
-- @trim        1 = trim both values before comparing
-- @collation   a collation to perfrm comparison based on it (default is Latin1_General_100_CI_AS_SC)
--
-- Null is treated as the empty string, so string_compare(null, '''', ...) = 0.
-- That matches the two-value semantics of a string comparison; if a
-- caller needs null to be distinct from '''', check @a is null and @b is
-- null before calling.
--
-- Examples:
--   string_compare(N'' a '',   N''a'', 1,    null) -> 1 -- trim, case-insensitive
--   string_compare(N''a''  ,   N''A'', 0,      '''') -> 1 -- no trim, case-insensitive
--   string_compare(N''a''  ,   N''A'', 0, ''cs-as'') -> 0 -- no trim, case-sensitive
-- =============================================
create or alter function $(SchemaName).string_compare
(
    @a         nvarchar(max),
    @b         nvarchar(max),
    @trim      bit,
    @collation sysname
)
returns smallint
as
begin
    set @a = isnull(case when @trim = 1 then $(SchemaName).trim_whitespace(@a) else @a end, N'''');
    set @b = isnull(case when @trim = 1 then $(SchemaName).trim_whitespace(@b) else @b end, N'''');

    if @a = N'''' and @b = N''''
        return 1;
    
    if @a = N'''' or @b = N''''
        return 0;

    declare @c sysname, @valid bit

    select @c = [name], @valid = [valid] from $(SchemaName)._get_collation(@collation, null)
    
    if @valid = 0
        return null;
';

    exec $(SchemaName)._build_collation_based_query N'dbo.__string_compare_case', @_string_compare_query out
    
    set @_string_compare_query = @_string_compare_query + N'
    -- Unreachable if _is_valid_collation and the branches stay in sync,
    -- but belt-and-braces:
    return null;
end'

exec(@_string_compare_query);
go

drop function if exists dbo.__string_compare_case;
go
