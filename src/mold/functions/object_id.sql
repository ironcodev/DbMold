-- =============================================
-- $(SchemaName).object_id
-- =============================================
-- returns object_id of an object denoted by db, schema, name and type
--
-- Notes:
-- 	- Supports temp tables as well.
-- 	- @type defaults to 'U' (table)
--	- db will be 'tempdb' if @name starts with #.
--	- schema will be 'dbo' if @name starts with #.
--
-- Examples:
--   $(SchemaName).object_id(null, null, 'Table', null)
--   $(SchemaName).object_id('mydb', null, 'Table', null)
--   $(SchemaName).object_id(null, 'dbo', 'Table', null)
--   $(SchemaName).object_id(null, 'sales', 'Table', null)
--   $(SchemaName).object_id(null, null, 'Table', 'U')
--   $(SchemaName).object_id(null, null, '#Table', null)
--   $(SchemaName).object_id('mydb', null, '#Table', null)
--   $(SchemaName).object_id('mydb', 'sales', '#Table', null)
--   $(SchemaName).object_id('mydb', 'sales', '#Table', 'U')
--
-- Dependens on:
--      $(SchemaName).quote_name
-- =============================================
create or alter function $(SchemaName).object_id
(
	@db		sysname,
	@schema	sysname,
	@name	sysname,
	@type	nvarchar(60)
)
returns int
as
begin
	return object_id($(SchemaName).quote_name(@db, @schema, @name, null), @type)
end
go