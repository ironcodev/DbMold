create or alter function $(SchemaName)._minimum_supported_server()
returns int
as
begin
    return isnull((select [version] from $(SchemaName).server_version()), 2017)
end
go