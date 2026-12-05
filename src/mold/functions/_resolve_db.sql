create or alter function $(SchemaName)._resolve_db(@db sysname, @table sysname)
returns sysname
as
begin
	return
	(
		case when left(@table, 1) = '#' then 'tempdb'
		else
			case when $(SchemaName).is_null_or_empty(@db) = 1 THEN DB_NAME() else @db end
		end
	);
end
go