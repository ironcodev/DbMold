create or alter function $(SchemaName).__json_equals_scalar(@collation sysname)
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
            when @cv in (N''' + @collation_name + ''', N''' + @collation_short_name + ''')
                then case when @TrimmedJson1 COLLATE ' + @collation_name + '
                             = @TrimmedJson2 COLLATE ' + @collation_name + '
                          then 1 else 0 end'
    return @result
end
go

declare @_json_equals_query nvarchar(max) = N'
create or alter function $(SchemaName).json_equals
(
    @Json1 nvarchar(max),
    @Json2 nvarchar(max),
    @prop_collation sysname,
    @value_collation sysname
)
returns bit
as
begin';
    
exec $(SchemaName)._json_equals_init null, null, 'values', @_json_equals_query out
    
set @_json_equals_query = @_json_equals_query + N'
    -- Validate JSON format
    -- Scalars
    if ISJSON(@TrimmedJson1) = 0 or ISJSON(@TrimmedJson2) = 0
        return case';
exec $(SchemaName)._build_collation_based_query N'$(SchemaName).__json_equals_scalar', @_json_equals_query out
    
set @_json_equals_query = @_json_equals_query + N'
                else null   -- unknown value collation
            end

    -- Check JSON types
    declare @FirstChar1 char(1) = left(@TrimmedJson1, 1)
    declare @FirstChar2 char(1) = left(@TrimmedJson2, 1)

    -- Different JSON types
    if (@FirstChar1 != @FirstChar2)
        return 0

    -- Arrays
    if (@FirstChar1 = ''['')
        return $(SchemaName).json_array_equals(@TrimmedJson1, @TrimmedJson2, @prop_collation, @cv)

    -- Objects
    if (@FirstChar1 = ''{'')
        return $(SchemaName).json_object_equals(@TrimmedJson1, @TrimmedJson2, @prop_collation, @cv)

    return 0;
end';

exec(@_json_equals_query);
go

drop function if exists $(SchemaName).__json_equals_scalar;
go
