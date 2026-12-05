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
--   $(SchemaName).quote_name(null, null, 'Table', null)			-> [{DB_NAME()}].[dbo].[Table]
--   $(SchemaName).quote_name('mydb', null, 'Table', null)			-> [mydb].[dbo].[Table]
--   $(SchemaName).quote_name(null, 'dbo', 'Table', null)			-> [{DB_NAME()}].[dbo].[Table]
--   $(SchemaName).quote_name(null, 'sales', 'Table', null)			-> [{DB_NAME()}].[sales].[Table]
--   $(SchemaName).quote_name('mydb', 'sales', 'Table', null)		-> [mydb].[sales].[Table]
--   $(SchemaName).quote_name(null, null, 'Table', 'Column')		-> [{DB_NAME()}].[dbo].[Table].[Column]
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
	RETURN
	(
		                QUOTENAME($(SchemaName)._resolve_db(@db, @table))
		       + N'.' + QUOTENAME($(SchemaName)._resolve_schema(@db, @schema, @table))
		+ ISNULL(N'.' + QUOTENAME(@table), N'')
		+ ISNULL(N'.' + QUOTENAME(@column), N'')
	);
end
go