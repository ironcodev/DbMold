-- =============================================
-- $(SchemaName).parse_table_name
-- =============================================
-- parses a string assuming it contains a table name,
-- and returns its db, schema, table parts as a row.
--
-- Notes:
--	- Supports temp tables as well.
--
-- Input formats:
--   'Table'                  -> {db_name()}.dbo.Table
--   '#Table'                 -> tempdb.dbo.#Table
--   '##Table'                -> tempdb.dbo.##Table
--   'Schema.Table'           -> {db_name()}.Schema.Table
--   'Db.Schema.Table'        -> {db_name()}.Db.Schema.Table
--   '[sales].[My.Table]'	  -> {db_name()}.sales.[My.Table]
--
-- Returned table:
-- (
--		[object_id]		int null,
--		[db] 			sysname null,
--		[schema] 		sysname null,
--		[table] 		sysname null,
--		[column] 		sysname null,
--		[real_table]	sysname null,
--		[quoted_table]	$(SchemaName).object_name null,
--		[quoted_column]	$(SchemaName).object_name null
-- )
--
-- Dependens on:
--      $(SchemaName).is_null_or_empty
--      $(SchemaName).object_id
--      $(SchemaName).quote_name
--      $(SchemaName)._resolve_db
--      $(SchemaName)._resolve_schema
-- =============================================
create or alter function $(SchemaName).parse_table_name
(
	@name $(SchemaName).object_name
)
returns @result table 
(
	[object_id]		int null,
	[db] 			sysname null,
	[schema] 		sysname null,
	[table] 		sysname null,
	[column] 		sysname null,
	[real_table]	sysname null,
	[quoted_table]	$(SchemaName).object_name null,
	[quoted_column]	$(SchemaName).object_name null
)
as
begin
	if $(SchemaName).is_null_or_empty(@name) = 1
		return
	
	declare @object_id 	int
	declare @db 		sysname
	declare @schema 	sysname
	declare @table 		sysname
	declare @real_table sysname
	declare @column 	sysname

	declare @part1 sysname
	declare @part2 sysname
	declare @part3 sysname
	declare @part4 sysname

	select
		@part1 = parsename(@name, 4),
		@part2 = parsename(@name, 3),
		@part3 = parsename(@name, 2),
		@part4 = parsename(@name, 1)

	if @part1 is null and @part2 is null and @part3 is null
	begin
		set @table = @part4
	end
	else
	if @part1 is null and @part2 is null
	begin
		set @schema = @part3
		set @table = @part4
	end
	else
	if @part1 is null
	begin
		set @db = @part2
		set @schema = @part3
		set @table = @part4

		if exists (select 1 from sys.schemas where name = @db)
		begin
			set @db = null
			set @schema = @part2
			set @table = @part3
			set @column = @part4
		end
	end
	else
	begin
		set @db = @part1
		set @schema = @part2
		set @table = @part3
		set @column = @part4
	end

	set @object_id = $(SchemaName).object_id(@db, @schema, @table, N'U')
	set @db = $(SchemaName)._resolve_db(@db, @table)
	set @schema = $(SchemaName)._resolve_schema(@db, @schema, @table);

	if @db = N'tempdb' and @object_id is not null
		set @real_table = (select name from tempdb.sys.tables where object_id = @object_id)
	else
		set @real_table = @table

	insert into @result
	(
		[object_id],
		[db],
		[schema],
		[table],
		[column],
		[real_table],
		[quoted_table]
	)
	values
	(
		@object_id,
		@db,
    	@schema,
		@table,
		@column,
		@real_table,
		$(SchemaName).quote_name(@db, @schema, @table, null)
	)
	
	return
end
go