create or alter proc $(SchemaName)._json_equals_init
(
    @valid_empty_json       varchar(2),
    @invalid_empty_json     varchar(2),
    @collation_validation   varchar(6),   -- props, values, both
    @query                  nvarchar(max) out
)
as
begin
    if @query is null
        set @query = N''
    
    set @query = @query + N'
    declare @Result bit = 0

    -- Handle null cases
    if @Json1 is null and @Json2 is null
        return 1

    if @Json1 is null or @Json2 is null
        return 0

    declare @TrimmedJson1 nvarchar(max) = $(SchemaName).trim_whitespace(@Json1)
    declare @TrimmedJson2 nvarchar(max) = $(SchemaName).trim_whitespace(@Json2)

    -- Handle empty strings
    if @TrimmedJson1 = '''' and @TrimmedJson2 = ''''
        return 1

    if @TrimmedJson1 = '''' or @TrimmedJson2 = ''''
        return 0
    ';
    if @valid_empty_json is not null
        set @query = @query + N'
    if @TrimmedJson1 = ''' + @valid_empty_json + ''' and @TrimmedJson2 = ''' + @valid_empty_json + '''
        return 1
    ';
    if @invalid_empty_json is not null
        set @query = @query + N'
    if @TrimmedJson1 = ''' + @invalid_empty_json + ''' or @TrimmedJson2 = ''' + @invalid_empty_json + '''
        return 0
    ';
    if @valid_empty_json is not null
        set @query = @query + N'
    -- Validate JSON format
    if ISJSON(@TrimmedJson1) = 0 or ISJSON(@TrimmedJson2) = 0
        return 0
    
    if left(@TrimmedJson1, 1) <> ''' + left(@valid_empty_json, 1) + ''' or left(@TrimmedJson2, 1) <> ''' + left(@valid_empty_json, 1) + '''
        return 0';

    if @collation_validation in ('props', 'both')
    set @query = @query + N'
    declare @cp sysname, @cp_valid bit

    select @cp = [name], @cp_valid = [valid] from $(SchemaName)._get_collation(@prop_collation, ''Latin1_General_100_CS_AI_SC'')
    
    if @cp_valid = 0
        return null;';

    if @collation_validation in ('values', 'both')
    set @query = @query + N'
    declare @cv sysname, @cv_valid bit

    select @cv = [name], @cv_valid = [valid] from $(SchemaName)._get_collation(@value_collation, ''Latin1_General_100_CI_AS_SC'')
    
    if @cv_valid = 0
        return null;
    ';
end
go