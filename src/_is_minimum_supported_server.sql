create or alter function $(SchemaName)._is_minimum_supported_server()
returns bit
as
begin
    return (
        case when $(SchemaName)._minimum_supported_server() > 2017 then 1 else 0 end
    )
end
go