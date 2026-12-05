-- =============================================
-- $(SchemaName)._resolve_db
-- =============================================
-- validates @db based on @table and returns an always not null value.
--
-- Notes:
-- 	- ignores @db and returns 'tempdb' if @table starts with # (temp table).
--	- returns DB_NAME() if @db is null or empty (zero-length string).
--	- otherwise returns @db.
--	- does not check whether the @db database really exists or not.
--
-- Examples:
--   $(SchemaName)._resolve_db(null, null)				-> DB_NAME()
--   $(SchemaName)._resolve_db('', null)				-> DB_NAME()
--   $(SchemaName)._resolve_db('', '')					-> DB_NAME()
--   $(SchemaName)._resolve_db('mydb', 'Table')			-> mydb
--   $(SchemaName)._resolve_db(null, 'Table')			-> DB_NAME()
--   $(SchemaName)._resolve_db(null, '#Table')			-> tempdb
--   $(SchemaName)._resolve_db('mydb', '#Table')		-> tempdb
--
-- Dependens on:
--		$(SchemaName).is_null_or_empty
-- =============================================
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