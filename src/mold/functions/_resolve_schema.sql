-- =============================================
-- $(SchemaName)._resolve_schema
-- =============================================
-- validates @schema based on @db and @table and returns an always not null value.
--
-- Notes:
-- 	- ignores @db, @schema and returns 'dbo' if @table starts with # (temp table).
--	- returns SCHEMA_NAME() if @db and @schema are null or empty (zero-length string).
--	- otherwise returns @schema if it is not null or 'dbo' as a last fallback.
--	- does not check whether the @db database or @schema are really exist or not.
--
-- Examples:
--   $(SchemaName)._resolve_schema(null, null)				-> DB_NAME()
--   $(SchemaName)._resolve_schema('', null)				-> DB_NAME()
--   $(SchemaName)._resolve_schema('', '')					-> DB_NAME()
--   $(SchemaName)._resolve_schema('mydb', 'Table')			-> mydb
--   $(SchemaName)._resolve_schema(null, 'Table')			-> DB_NAME()
--   $(SchemaName)._resolve_schema(null, '#Table')			-> tempdb
--   $(SchemaName)._resolve_schema('mydb', '#Table')		-> tempdb
--
-- Dependens on:
--		$(SchemaName)._resolve_db
-- =============================================
create or alter function $(SchemaName)._resolve_schema(@db sysname, @schema sysname, @table sysname)
returns sysname
as
begin
	return
	(
		case $(SchemaName)._resolve_db(@db, @table)
			when N'tempdb' then N'dbo'
			when DB_NAME() then ISNULL(@schema, ISNULL(SCHEMA_NAME(), N'dbo'))
			else ISNULL(@schema, N'dbo')
		end
	);
end
go