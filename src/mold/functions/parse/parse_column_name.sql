-- =============================================
-- $(SchemaName).parse_column_name
-- =============================================
-- parses a string assuming it contains a column name,
-- and returns its db, schema, table, column parts as a row.
--
-- Notes:
--	- Supports temp tables as well.
--	- each segment must either have no brackets or enclosed with brackets.
--	- no whitespace is allowed before/after dot separator.
--	- mixed bracketed and non-bracketed values are not supported, e.g. '[a]b', 'a [b]'.
--	- missing closing/opening bracket causes all segments to be null, e.g. '[a' , 'b]'
--		(these are all the built-in PARSENAME limitation).
--
-- Input formats:
--   'Table.Column'                  -> {db_name()}.dbo.Table.Column
--   '#Table.Column'                 -> tempdb.dbo.#Table.Column
--   '##Table.Column'                -> tempdb.dbo.##Table.Column
--   'Schema.Table.Column'           -> {db_name()}.Schema.Table.Column
--   'Db.Schema.Table.Column'        -> Db.Schema.Table.Column
--   '[sales].[My.Table].[My.Column]'-> {db_name()}.sales.[My.Table].[My.Column]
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
create or alter function $(SchemaName).parse_column_name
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
	declare @db			sysname
	declare @schema 	sysname
	declare @table		sysname
	declare @column 	sysname
	declare @real_table sysname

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
		set @column = @part4
	end
	else
	if @part1 is null and @part2 is null
	begin
		set @table = @part3
		set @column = @part4
	end
	else
	if @part1 is null
	begin
		set @schema = @part2
		set @table = @part3
		set @column = @part4
	end
	else
	begin
		set @db = @part1
		set @schema = @part2
		set @table = @part3
		set @column = @part4
	end

	set @db = $(SchemaName)._resolve_db(@db, @table)
	set @schema = $(SchemaName)._resolve_schema(@db, @schema, @table);
	set @object_id = $(SchemaName).object_id(@db, @schema, @table, N'U')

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
		[quoted_table],
		[quoted_column]
	)
	values
	(
		@object_id,
		@db,
    	@schema,
		@table,
		@column,
		@real_table,
		$(SchemaName).quote_name(@db, @schema, @table, null),
		$(SchemaName).quote_name(@db, @schema, @table, @column)
	)

	return
end

go