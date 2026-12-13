create or alter proc $(SchemaName).record_exists(@table sysname, @json nvarchar(max), @result bit out)
as
begin
    set nocount on;

    if $(SchemaName).table_exists(@table) = 0
        raiserror('record_exists: table does not exist', 16, 1);
    
    declare @query nvarchar(max)

    if $(SchemaName).is_empty(@json) = 1 or trim(@json) = N'{}'
        set @query = N'set @result = case when exists (select 1 from ' + @table + N') then 1 else 0 end)';
    else
    if isjson(@json) = 0
        raiserror('record_exists: invalid json query.', 16, 1);
    else
    if left(@json, 1) <> '{'
        raiserror('record_exists: json object expected.', 16, 1);
    else
    begin
        declare @conditions nvarchar(max) = char(10)
        declare @key sysname
        declare @type int
        declare @value nvarchar(max)
        declare @_op sysname
        declare @_fn sysname
        declare @_value nvarchar(max)
        declare @_type int
        declare cx cursor for select [type], [key], [value] from openjson(@json)

        open cx
        fetch next from cx into @type, @key, @value

        while @@fetch_status = 0
        begin
            if @type = 4    -- skip arrays
                continue;

            set @conditions = @conditions + N' and' +
                case @type
                    when 0 then -- NULL
                        N' [' + @key + N'] is null'
                    when 1 then -- string
                        N' [' + @key + N'] = N''' + @value + N''''
                    when 2 then -- number
                        N' [' + @key + N'] = ' + @value
                    when 3 then -- bool
                        N' [' + @key + N'] = ' + (case when @value = 'true' then N'1' else N'0' end) + N''
                    when 5 then -- object
                        isnull(json_value(@value, '$.operator'), '=') +
                        case
                            (select [type] from openjson(@value) where [key] = 'value')
                            when 0 then -- NULL
                                N' null'
                            when 1 then -- string
                                N' N''' + json_value(@value, N'$.value') + N''''
                            when 2 then -- number
                                N' ' + json_value(@value, N'$.value')
                            when 3 then -- bool
                                N' ' + (case when json_value(@value, N'$.value') = 'true' then N'1' else N'0' end) + N''
                            else    -- not supported
                                N''
                        end
                    else
                        N''
                end

            fetch next from cx into @type, @key, @value
        end

        close cx
        deallocate cx

        set @query = N'
set @result = case when exists
(
    select 1 from ' + @table + N'
    where 1 = 1' + @conditions + N'
) then 1 else 0 end';
    end

    exec sp_executesql @query, N'@result bit out', @result out;
end
go
