-- =============================================
-- $(SchemaName).json_array_equals
-- =============================================
-- Notes:
--  - equal items in both array should be at adjacent order.
-- [10,20] <> [20,10]
--  - uses case-insensitive equality for string items by default;
--    pass @case_sensitive = 1 for case-sensitive string equality
--  ["a", "b"] == ["A", "b"]           (default)
--  ["a", "b"] <> ["A", "b"]           (@case_sensitive = 1)
--  - calls json_object_equals/json_array_equals recursively
--      for nested array/objects, forwarding @case_sensitive.
-- json_array_equals('[{"a": 10, "b": true }]', '[{"a": 10, "b": true }]')
--  returns 1
-- =============================================
create or alter function $(SchemaName).json_array_equals
(
    @JsonArray1 nvarchar(max),
    @JsonArray2 nvarchar(max),
    @case_sensitive bit = 0
)
returns bit
as
begin
    declare @Result bit = 0

    -- Handle null cases
    if (@JsonArray1 is null and @JsonArray2 is null)
        return 1

    if (@JsonArray1 is null or @JsonArray2 is null)
        return 0

    -- Handle empty strings
    declare @Trimmed1 nvarchar(max) = ltrim(rtrim(@JsonArray1))
    declare @Trimmed2 nvarchar(max) = ltrim(rtrim(@JsonArray2))

    if (@Trimmed1 = '[]' and @Trimmed2 = '[]')
        return 1

    if (@Trimmed1 = '[]' or @Trimmed2 = '[]')
        return 0

    -- Validate JSON format
    if (ISJSON(@JsonArray1) = 0 or ISJSON(@JsonArray2) = 0)
        return 0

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
    from openjson(@JsonArray1)

    insert into @Array2 ([position], [value], [type])
    select
        [key],
        [value],
        [type]
    from openjson(@JsonArray2)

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
                -- string: apply collation based on @case_sensitive
                or (s1.[type] = 1
                    and (
                        (@case_sensitive = 1
                            and s1.[value] COLLATE Latin1_General_100_BIN2
                                != s2.[value] COLLATE Latin1_General_100_BIN2)
                        or
                        (@case_sensitive = 0
                            and s1.[value] != s2.[value])
                    ))
                -- array
                or (s1.[type] = 4
                    and $(SchemaName).json_array_equals(s1.[value], s2.[value], @case_sensitive) = 0)
                -- object
                or (s1.[type] = 5
                    and $(SchemaName).json_object_equals(s1.[value], s2.[value], @case_sensitive) = 0)
        ) then 0
        else 1
    end

    return @Result
end
go