create or alter function $(SchemaName).json_object_equals
(
    @Json1 nvarchar(max),
    @Json2 nvarchar(max),
    @case_sensitive bit = 0
)
returns bit
as
begin
    declare @Result bit = 0

    -- Use table variables instead of temp tables
    declare @Object1 table
    (
        [position] int,
        [name] nvarchar(400),
        [type] int,
        [value] nvarchar(max)
    )

    declare @Object2 table
    (
        [position] int,
        [name] nvarchar(400),
        [type] int,
        [value] nvarchar(max)
    )

    -- Parse JSON objects
    insert into @Object1 ([position], [name], [type], [value])
    select
        row_number() over (order by [key]),
        [key],
        [type],
        [value]
    from openjson(@Json1)
    order by [key]

    insert into @Object2 ([position], [name], [type], [value])
    select
        row_number() over (order by [key]),
        [key],
        [type],
        [value]
    from openjson(@Json2)
    order by [key]

    -- Check property count
    declare @Count1 int, @Count2 int

    select @Count1 = count(*) from @Object1
    select @Count2 = count(*) from @Object2

    if (@Count1 != @Count2)
        return 0;

    with
        Sorted1 as (select * from @Object1),
        Sorted2 as (select * from @Object2)
    select @Result = case
        when exists (
            select 1
            from Sorted1 s1
            inner join Sorted2 s2 on s1.[position] = s2.[position]
            where
                -- property names: case-sensitive only when requested
                (
                    (@case_sensitive = 1
                        and s1.[name] COLLATE Latin1_General_100_BIN2
                            != s2.[name] COLLATE Latin1_General_100_BIN2)
                    or
                    (@case_sensitive = 0
                        and s1.[name] != s2.[name])
                )
                or s1.[type] != s2.[type]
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