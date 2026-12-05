create or alter function $(SchemaName).is_sql_server
(
    @version int
)
returns bit
as
begin
    return case
        when (select [version] from $(SchemaName).server_version()) = @version
        then 1
        else 0
    end;
end;
go