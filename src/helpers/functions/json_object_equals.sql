create or alter function $(SchemaName).__json_object_equals_prop(@collation sysname)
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
                        (@cp in (N''' + @collation_name + ''', N''' + @collation_short_name + ''')
                            and    s1.[name] COLLATE ' + @collation_name + '
                                != s2.[name] COLLATE ' + @collation_name + '
                        )
                        or'
    return @result
end
go

create or alter function $(SchemaName).__json_object_equals_value(@collation sysname)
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

declare @_json_object_equals_query nvarchar(max) = N'
create or alter function $(SchemaName).json_object_equals
(
    @Json1 nvarchar(max),
    @Json2 nvarchar(max),
    @prop_collation sysname,
    @value_collation sysname
)
returns bit
as
begin';
    
exec $(SchemaName)._json_equals_init '{}', '[]', 'both', @_json_object_equals_query out
    
set @_json_object_equals_query = @_json_object_equals_query + N'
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
    from openjson(@TrimmedJson1)
    order by [key]

    insert into @Object2 ([position], [name], [type], [value])
    select
        row_number() over (order by [key]),
        [key],
        [type],
        [value]
    from openjson(@TrimmedJson2)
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
                (';
exec $(SchemaName)._build_collation_based_query N'$(SchemaName).__json_object_equals_prop', @_json_object_equals_query out
    
set @_json_object_equals_query = @_json_object_equals_query + N'
                    1 = 0
                )
                or s1.[type] != s2.[type]
                -- null, number, boolean: unaffected by case
                or (s1.[type] in (0,1,2,3)
                    and s1.[type] != 1
                    and s1.[value] != s2.[value])
                -- string: apply collation based on @cv (@value_collation)
                or (s1.[type] = 1
                    and (';
exec $(SchemaName)._build_collation_based_query N'$(SchemaName).__json_object_equals_value', @_json_object_equals_query out
    
set @_json_object_equals_query = @_json_object_equals_query + N'
                        1 = 0
                    ))
                -- array
                or (s1.[type] = 4
                    and $(SchemaName).json_array_equals(s1.[value], s2.[value], @cp, @cv) = 0)
                -- object
                or (s1.[type] = 5
                    and $(SchemaName).json_object_equals(s1.[value], s2.[value], @cp, @cv) = 0)
        ) then 0
        else 1
    end

    return @Result
end';

exec(@_json_object_equals_query);
go

drop function if exists $(SchemaName).__json_object_equals_prop;
drop function if exists $(SchemaName).__json_object_equals_value;
go
