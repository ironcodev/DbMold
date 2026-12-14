-- =============================================
-- $(SchemaName).json_array_equals
-- =============================================
-- Notes:
--  - equal items in both array should be at adjacent order.
-- [10,20] <> [20,10]
--  - uses case-insensitive equality for string items by default;
--    pass a supported collation for case-sensitive string equality
-- Examples:
--  ["a", "b"] == ["A", "b"]           (default)
--  ["a", "b"] <> ["A", "b"]           (@value_collation = 'cs', 'cs-ai', 'cs-as')
--  - calls json_object_equals/json_array_equals recursively
--      for nested array/objects, forwarding @prop_collation, @value_collation.
-- json_array_equals('[{"a": 10, "b": true }]', '[{"a": 10, "b": true }]')
--  returns 1
-- =============================================
create or alter function $(SchemaName).__json_array_equals_case(@collation sysname)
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
                        (@cv in (N''' + @collation_name + ''', N''' + @collation_short_name + ''')
                            and    s1.[value] COLLATE ' + @collation_name + '
                                != s2.[value] COLLATE ' + @collation_name + '
                        )
                        or'
    return @result
end
go

declare @_json_array_equals_query nvarchar(max) = N'
create or alter function $(SchemaName).json_array_equals
(
    @Json1 nvarchar(max),
    @Json2 nvarchar(max),
    @prop_collation sysname,
    @value_collation sysname
)
returns bit
as
begin';
    
exec $(SchemaName)._json_equals_init '[]', '{}', 'values', @_json_array_equals_query out
    
set @_json_array_equals_query = @_json_array_equals_query + N'
    -- Create table variables for array items
    declare @Array1 table
    (
        [position] int,
        [type] int,
        [value] nvarchar(max)
    )

    declare @Array2 table
    (
        [position] int,
        [type] int,
        [value] nvarchar(max)
    )

    -- Parse arrays
    insert into @Array1 ([position], [value], [type])
    select
        [key],
        [value],
        [type]
    from openjson(@TrimmedJson1)

    insert into @Array2 ([position], [value], [type])
    select
        [key],
        [value],
        [type]
    from openjson(@TrimmedJson2)

    -- Check counts
    declare @Count1 int, @Count2 int

    select @Count1 = count(*) from @Array1
    select @Count2 = count(*) from @Array2

    if (@Count1 != @Count2)
        return 0;

    -- Check count of items based on their type
    with
        Counts1 as
        (
            select [type], count(*) as [count] from @Array1 group by [type]
        ),
        Counts2 as
        (
            select [type], count(*) as [count] from @Array2 group by [type]
        ),
        AllItems as
        (
            select * from Counts1
            union
            select * from Counts2
        ),
        Comparison as
        (
            select
                AI.[type],
                isnull(C1.[count], 0) as Count1,
                isnull(C2.[count], 0) as Count2
            from AllItems AI
                left join Counts1 C1 on AI.[type] = C1.[type]
                left join Counts2 C2 on AI.[type] = C2.[type]
        )
    select @Result = case
        when exists (select 1 from Comparison where Count1 != Count2) then 0
        else 1
    end;

    if @Result = 1
    with
        Sorted1 as (select * from @Array1),
        Sorted2 as (select * from @Array2)
    select @Result = case
        when exists
        (
            select 1
            from Sorted1 s1
                inner join Sorted2 s2 on s1.[position] = s2.[position]
            where s1.[type] != s2.[type]
                -- null, number, boolean: unaffected by case
                or (s1.[type] in (0,1,2,3)
                    and s1.[type] != 1
                    and s1.[value] != s2.[value])
                -- string: apply collation based on @value_collation
                or (s1.[type] = 1
                    and (';
exec $(SchemaName)._build_collation_based_query N'$(SchemaName).__json_array_equals_case', @_json_array_equals_query out
    
set @_json_array_equals_query = @_json_array_equals_query + N'
                        1 = 0
                    )
                )
                -- array
                or (s1.[type] = 4
                    and $(SchemaName).json_array_equals(s1.[value], s2.[value], @prop_collation, @cv) = 0)
                -- object
                or (s1.[type] = 5
                    and $(SchemaName).json_object_equals(s1.[value], s2.[value], @prop_collation, @cv) = 0)
        ) then 0
        else 1
    end

    return @Result
end';

exec(@_json_array_equals_query);
go

drop function if exists $(SchemaName).__json_array_equals_case;
go
