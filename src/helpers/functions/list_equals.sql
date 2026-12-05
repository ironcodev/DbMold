create or alter function $(SchemaName).list_equals
(
    @List1 nvarchar(max),
    @List2 nvarchar(max)
)
returns bit
as
begin
    declare @Result bit = 0
    
    if (trim(isnull(@List1, '')) = '' and trim(isnull(@List2, '')) = '')
        return 1
        
    if (trim(isnull(@List1, '')) = '' or trim(isnull(@List2, '')) = '')
        return 0
    
    -- Split strings into tables and compare
    ;with CTE_List1 as (
        select trim(value) as Item
        from string_split(@List1, ',')
    ),
    CTE_List2 as (
        select trim(value) as Item
        from string_split(@List2, ',')
    ),
    CTE_List1_Counts as (
        select Item, count(*) as Count
        from CTE_List1
        group by Item
    ),
    CTE_List2_Counts as (
        select Item, count(*) as Count
        from CTE_List2
        group by Item
    ),
    CTE_AllItems as (
        select Item from CTE_List1
        union
        select Item from CTE_List2
    ),
    CTE_Comparison as (
        select 
            AI.Item,
            isnull(L1.Count, 0) as Count1,
            isnull(L2.Count, 0) as Count2
        from CTE_AllItems AI
        left join CTE_List1_Counts L1 on AI.Item = L1.Item
        left join CTE_List2_Counts L2 on AI.Item = L2.Item
    )
    select @Result = case 
        when exists (
            select 1 from CTE_Comparison 
            where Count1 != Count2
        ) then 0 
        else 1 
    end
    
    return @Result
end

go