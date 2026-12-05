create or alter function $(SchemaName).quote_name
(
	@db			sysname,
	@schema		sysname,
	@table		sysname,
	@column		sysname
)
returns $(SchemaName).object_name
as
begin
	RETURN
	(
		                QUOTENAME($(SchemaName)._resolve_db(@db, @table))
		       + N'.' + QUOTENAME($(SchemaName)._resolve_schema(@db, @schema, @table))
		+ ISNULL(N'.' + QUOTENAME(@table), N'')
		+ ISNULL(N'.' + QUOTENAME(@column), N'')
	);
end
go