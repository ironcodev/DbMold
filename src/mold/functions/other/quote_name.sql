-- =============================================
-- $(SchemaName).quote_name
-- =============================================
-- returns quoted name of an object denoted by db, schema, table, column.
--
-- Notes:
-- 	- Supports temp tables as well.
--	- db will be 'tempdb' if @name starts with #.
--	- schema will be 'dbo' if @name starts with #.
--
-- Examples:
--   $(SchemaName).quote_name(null, null, 'Table', null)			-> [{db_name()}].[dbo].[Table]
--   $(SchemaName).quote_name('mydb', null, 'Table', null)			-> [mydb].[dbo].[Table]
--   $(SchemaName).quote_name(null, 'dbo', 'Table', null)			-> [{db_name()}].[dbo].[Table]
--   $(SchemaName).quote_name(null, 'sales', 'Table', null)			-> [{db_name()}].[sales].[Table]
--   $(SchemaName).quote_name('mydb', 'sales', 'Table', null)		-> [mydb].[sales].[Table]
--   $(SchemaName).quote_name(null, null, 'Table', 'Column')		-> [{db_name()}].[dbo].[Table].[Column]
--   $(SchemaName).quote_name(null, null, '#Table', null)			-> [tempdb].[dbo].[Table]
--   $(SchemaName).quote_name('mydb', null, '#Table', null)			-> [tempdb].[dbo].[Table]
--   $(SchemaName).quote_name('mydb', 'sales', '#Table', null)		-> [tempdb].[dbo].[Table]
--   $(SchemaName).quote_name('mydb', 'sales', '#Table', 'Column')	-> [tempdb].[dbo].[Table].[Column]
--
-- Dependens on:
--		$(SchemaName)._resolve_db
--		$(SchemaName)._resolve_schema
-- =============================================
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
	return
	(
		                quotename($(SchemaName)._resolve_db(@db, @table))
		       + N'.' + quotename($(SchemaName)._resolve_schema(@db, @schema, @table))
		+ isnull(N'.' + quotename(@table), N'')
		+ isnull(N'.' + quotename(@column), N'')
	);
end
go