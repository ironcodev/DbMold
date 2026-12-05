create or alter function $(SchemaName)._resolve_schema(@db sysname, @schema sysname, @table sysname)
returns sysname
as
begin
	return
	(
		case $(SchemaName)._resolve_db(@db, @table)
			when N'tempdb' then N'dbo'
			when DB_NAME() then ISNULL(@schema, ISNULL(SCHEMA_NAME(), N'dbo'))
			else N'dbo'
		end
	);
end
go