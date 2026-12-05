create or alter function $(SchemaName).json_equals
(
    @Json1 nvarchar(max),
    @Json2 nvarchar(max)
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
    if (ISJSON(@Json1) = 0 or ISJSON(@Json2) = 0)
        return 0
    
    -- Fast path: identical strings
    if (@TrimmedJson1 = @TrimmedJson2)
        return 1
    
    -- Check JSON types
    declare @FirstChar1 char(1) = left(@TrimmedJson1, 1)
    declare @FirstChar2 char(1) = left(@TrimmedJson2, 1)
    
    -- Different JSON types
    if (@FirstChar1 != @FirstChar2)
        return 0
    
    -- Arrays
    if (@FirstChar1 = '[')
        return $(SchemaName).json_array_equals(@Json1, @Json2)
    
    -- Objects
    if (@FirstChar1 = '{')
        return $(SchemaName).json_object_equals(@Json1, @Json2)
    
    -- Scalars
    return case when @TrimmedJson1 = @TrimmedJson2 then 1 else 0 end
end
go