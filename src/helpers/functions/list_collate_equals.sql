/*
    Function: $(SchemaName).list_collate_equals

    Purpose:
        Compares two delimited string lists using a requested collation and
        returns 1 if they contain the same multiset of items (same items, same
        counts, order-independent), otherwise returns 0.

    Parameters:
        @List1     - First delimited list (nvarchar(max)).
        @List2     - Second delimited list (nvarchar(max)).
        @separator - Single-character delimiter used to split both lists.
        @collation - Collation to apply to item comparison. T-SQL functions
                     cannot use dynamic SQL and COLLATE requires a literal, so
                     only a fixed set of collations is supported (see below).
                     Any other value raises an error.

    Supported @collation values:
        'Latin1_General_CS_AS'  - case- and accent-sensitive
        'Latin1_General_CI_AS'  - case-insensitive, accent-sensitive
        'Latin1_General_CS_AI'  - case-sensitive, accent-insensitive
        'Latin1_General_CI_AI'  - case- and accent-insensitive

    Behavior:
        - NULL or whitespace-only inputs are treated as empty lists.
        - Both empty  -> returns 1.
        - One empty   -> returns 0.
        - Items are trimmed of surrounding whitespace before comparison.
        - Duplicate items are counted, so ('a,a,b') <> ('a,b,b').
        - Comparison is order-independent.

    Notes:
        - Uses STRING_SPLIT (requires SQL Server 2016+ / compat level 130+).
        - The collation is applied explicitly to every comparison, GROUP BY and
          UNION so the database/column default cannot silently collapse or
          distinguish items differently than requested.
*/
create or alter function dbo.__list_collate_equals_cte(@collation sysname)
returns nvarchar(max)
as
begin
    declare @list_collate_equals_cte nvarchar(max)

    set @list_collate_equals_cte = N'
	if @Result = 0 and @collation = N''' + @collation + N'''
    begin
        ;with CTE_List1 as (
            select trim(value) collate ' + @collation + N' as Item
            from string_split(@List1, @separator)
        ),
        CTE_List2 as (
            select trim(value) collate ' + @collation + N' as Item
            from string_split(@List2, @separator)
        ),
        CTE_List1_Counts as (
            select Item collate ' + @collation + N' as Item, count(*) as Count
            from CTE_List1
            group by Item collate ' + @collation + N'
        ),
        CTE_List2_Counts as (
            select Item collate ' + @collation + N' as Item, count(*) as Count
            from CTE_List2
            group by Item collate ' + @collation + N'
        ),
        CTE_AllItems as (
            select Item collate ' + @collation + N' as Item from CTE_List1
            union
            select Item collate ' + @collation + N' as Item from CTE_List2
        ),
        CTE_Comparison as (
            select 
                AI.Item,
                isnull(L1.Count, 0) as Count1,
                isnull(L2.Count, 0) as Count2
            from CTE_AllItems AI
            left join CTE_List1_Counts L1
                on AI.Item collate ' + @collation + N' = L1.Item collate ' + @collation + N'
            left join CTE_List2_Counts L2
                on AI.Item collate ' + @collation + N' = L2.Item collate ' + @collation + N'
        )
        select @Result = case 
            when exists (
                select 1 from CTE_Comparison 
                where Count1 != Count2
            ) then 0 
            else 1 
        end
    end';

    return @list_collate_equals_cte
end
go

declare @list_collate_equals_query nvarchar(max)

set @list_collate_equals_query = N'
create or alter function $(SchemaName).list_collate_equals
(
    @List1      nvarchar(max),
    @List2      nvarchar(max),
    @separator  nvarchar(1),
    @collation  sysname
)
returns bit
as
begin
    declare @Result bit = 0
    
    if @collation not in (
        N''Latin1_General_CS_AS'',
        N''Latin1_General_CI_AS'',
        N''Latin1_General_CS_AI'',
        N''Latin1_General_CI_AI''
    )
        return null;

    if (trim(isnull(@List1, '''')) = '''' and trim(isnull(@List2, '''')) = '''')
        return 1
        
    if (trim(isnull(@List1, '''')) = '''' or trim(isnull(@List2, '''')) = '''')
        return 0
    '

    set @list_collate_equals_query = @list_collate_equals_query + dbo.__list_collate_equals_cte('Latin1_General_CS_AS')
    set @list_collate_equals_query = @list_collate_equals_query + dbo.__list_collate_equals_cte('Latin1_General_CI_AS')
    set @list_collate_equals_query = @list_collate_equals_query + dbo.__list_collate_equals_cte('Latin1_General_CS_AI')
    set @list_collate_equals_query = @list_collate_equals_query + dbo.__list_collate_equals_cte('Latin1_General_CI_AI')
    set @list_collate_equals_query = @list_collate_equals_query + N'
    
    return @Result
end'

exec(@list_collate_equals_query)

go

drop function if exists dbo.__list_collate_equals_cte;

go