create or alter function $(SchemaName).json_equals
(
    @Json1 nvarchar(max),
    @Json2 nvarchar(max),
    @case_sensitive bit = 0
)
returns bit
as
begin
    declare @Result bit = 0

    -- Handle null cases
    if (@Json1 is null and @Json2 is null)
        return 1

    if (@Json1 is null or @Json2 is null)
        return 0

    -- Handle empty strings
    declare @TrimmedJson1 nvarchar(max) = ltrim(rtrim(@Json1))
    declare @TrimmedJson2 nvarchar(max) = ltrim(rtrim(@Json2))

    if (@TrimmedJson1 = '' and @TrimmedJson2 = '')
        return 1

    if (@TrimmedJson1 = '' or @TrimmedJson2 = '')
        return 0

    -- Validate JSON format
    -- Scalars
    if (ISJSON(@Json1) = 0 or ISJSON(@Json2) = 0)
        return case
            when @case_sensitive = 1
                then case when @TrimmedJson1 COLLATE Latin1_General_100_BIN2
                             = @TrimmedJson2 COLLATE Latin1_General_100_BIN2
                          then 1 else 0 end
            else case when @TrimmedJson1 = @TrimmedJson2 then 1 else 0 end
        end

    -- Fast path: identical strings
    if (@case_sensitive = 1)
    begin
        if (@TrimmedJson1 COLLATE Latin1_General_100_BIN2
            = @TrimmedJson2 COLLATE Latin1_General_100_BIN2)
            return 1
    end
    else
    begin
        if (@TrimmedJson1 = @TrimmedJson2)
            return 1
    end

    -- Check JSON types
    declare @FirstChar1 char(1) = left(@TrimmedJson1, 1)
    declare @FirstChar2 char(1) = left(@TrimmedJson2, 1)

    -- Different JSON types
    if (@FirstChar1 != @FirstChar2)
        return 0

    -- Arrays
    if (@FirstChar1 = '[')
        return $(SchemaName).json_array_equals(@Json1, @Json2, @case_sensitive)

    -- Objects
    if (@FirstChar1 = '{')
        return $(SchemaName).json_object_equals(@Json1, @Json2, @case_sensitive)

    return 0;
end
go