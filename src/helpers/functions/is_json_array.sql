declare @is_sql_server_2025_up bit =
    case when $(SchemaName)._minimum_supported_server() >= 2025 then 1 else 0 end

declare @_is_json_array_query nvarchar(max) = N'
create or alter function $(SchemaName).is_json_array
(
    @json nvarchar(max)
)
returns bit
as
begin' +
    case when @is_sql_server_2025_up = 0 then N'
    return case
        when isjson(@json) = 1 and left(ltrim(@json), 1) = N''['' then 1
        else 0
    end;' else N'
    return case when isjson(@json, ARRAY) = 1 then 1 else 0 end;' end + N'
end'

exec(@_is_json_array_query)
go