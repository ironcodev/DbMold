create or alter function dbo.__list_collate_equals_cte(@collation sysname)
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
    if @Result = 0 and @c in (N''' + @collation_name + ''', N''' + @collation_short_name + ''')
    begin
        ;with CTE_List1 as (
            select
                case when @trim = 0 then
                    ' + $(SchemaName)._collator('value', @collation_short_name) + '
                else
                    trim(' + $(SchemaName)._collator('value', @collation_short_name) + ')
                end collate ' + @collation_name + N' as Item
            from string_split(@List1, @separator)
        ),
        CTE_List2 as (
            select
                case when @trim = 0 then
                    ' + $(SchemaName)._collator('value', @collation_short_name) + '
                else
                    trim(' + $(SchemaName)._collator('value', @collation_short_name) + ')
                end collate ' + @collation_name + N' as Item
            from string_split(@List2, @separator)
        ),
        CTE_List1_Counts as (
            select Item as Item, count(*) as Count
            from CTE_List1
            group by Item
        ),
        CTE_List2_Counts as (
            select Item as Item, count(*) as Count
            from CTE_List2
            group by Item
        ),
        CTE_AllItems as (
            select Item as Item from CTE_List1
            union
            select Item as Item from CTE_List2
        ),
        CTE_Comparison as (
            select 
                AI.Item,
                isnull(L1.Count, 0) as Count1,
                isnull(L2.Count, 0) as Count2
            from CTE_AllItems AI
            left join CTE_List1_Counts L1
                on AI.Item = L1.Item
            left join CTE_List2_Counts L2
                on AI.Item = L2.Item
        )
        select @Result = case 
            when exists (
                select 1 from CTE_Comparison 
                where Count1 != Count2
            ) then 0 
            else 1 
        end
    end';

    return @result
end
go

declare @list_equals_query nvarchar(max)

set @list_equals_query = N'
--    Function: $(SchemaName).list_equals
--
--    Purpose:
--        Compares two delimited string lists using a requested separator and collation
--        and returns 1 if they contain the same multiset of items (same items, same
--        counts, order-independent), otherwise returns 0.
--
--    Parameters:
--        @List1     - First delimited list (nvarchar(max)).
--        @List2     - Second delimited list (nvarchar(max)).
--        @separator - Single-character delimiter used to split both lists.
--        @trim       - should items be trimmed or not
--        @collation - Collation to apply to item comparison.
--                    default is Latin1_General_100_CI_AS_SC.
--
--    Supported @collation values:
--        ''cs-as''  - case- and accent-sensitive
--        ''ci-as''  - case-insensitive, accent-sensitive
--        ''cs-ai''  - case-sensitive, accent-insensitive
--        ''ci-ai''  - case- and accent-insensitive
--        ''bin''    - ordinal, case-sensitive
--        ''bin-ci'' - ordinal, case-insensitive
--
--        case-insensitive means ignore-case.
--        case-sensitive means do not ignore-case.
--
--    Behavior:
--        - NULL or whitespace-only inputs are treated as empty lists.
--        - Both empty  -> returns 1.
--        - One empty   -> returns 0.
--        - Duplicate items are counted, so (''a,a,b'') <> (''a,b,b'').
--        - Comparison is order-independent, so (''a,b'') = (''b,a'').
--
--    Notes:
--        - Uses STRING_SPLIT (requires SQL Server 2016+ / compat level 130+).
--        - The collation is applied explicitly to every comparison, GROUP BY and
--          UNION so the database/column default cannot silently collapse or
--          distinguish items differently than requested.
create or alter function $(SchemaName).list_equals
(
    @List1      nvarchar(max),
    @List2      nvarchar(max),
    @separator  nvarchar(1),
    @trim       bit,
    @collation  sysname
)
returns bit
as
begin
    if (trim(isnull(@List1, '''')) = '''' and trim(isnull(@List2, '''')) = '''')
        return 1
        
    if (trim(isnull(@List1, '''')) = '''' or trim(isnull(@List2, '''')) = '''')
        return 0

    declare @c sysname, @valid bit

    select @c = [name], @valid = [valid] from $(SchemaName)._get_collation(@collation, null)
    
    if @valid = 0 or @separator is null
        return null;

    declare @Result bit = 0
    '

    exec $(SchemaName)._build_collation_based_query N'dbo.__list_collate_equals_cte', @list_equals_query out

    set @list_equals_query = @list_equals_query + N'
    
    return @Result
end'

exec(@list_equals_query)

go

drop function if exists dbo.__list_collate_equals_cte;

go