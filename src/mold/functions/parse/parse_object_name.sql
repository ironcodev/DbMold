-- =============================================
-- $(SchemaName).parse_object_name
-- =============================================
-- parses a string assuming it contains an object name,
-- and returns its db, schema, name parts as a row.
-- Can be used for parsing names of primary keys, foreign keys,
-- indexes, constraints, procedures, functions, etc.,
-- but not for tables and columns, since they can have more than 2 parts.
--
-- Input formats:
--   'Suffix_Name'            -> {db_name()}.dbo.Suffix_Name
--   'Schema.Suffix_Name'     -> {db_name()}.Schema.Suffix_Name
--   'Db.Schema.Suffix_Name'  -> {db_name()}.Db.Schema.Suffix_Name
--   '[sales].[My.Object]'	  -> {db_name()}.sales.[My.Object]
--
-- Returned table:
-- (
--		[object_id]		int null,
--		[db] 			sysname null,
--		[schema] 		sysname null,
--		[name] 			sysname null,
--		[quoted_name]	$(SchemaName).object_name null
-- )
--
-- Dependens on:
--      $(SchemaName).is_null_or_empty
--      $(SchemaName).object_id
--      $(SchemaName).quote_name
--      $(SchemaName)._resolve_db
--      $(SchemaName)._resolve_schema
-- =============================================
create or alter function $(SchemaName).parse_object_name
(
	@object_name 	$(SchemaName).object_name,
	@type			nvarchar(2)
)
returns @result table 
(
	[object_id]		int null,
	[db] 			sysname null,
	[schema] 		sysname null,
	[name] 			sysname null,
	[quoted_name]	$(SchemaName).object_name null
)
as
begin
	if $(SchemaName).is_null_or_empty(@object_name) = 1
		return
	
	declare @object_id 	int
	declare @db 		sysname
	declare @schema 	sysname
	declare @name 		sysname

	declare @part1 sysname
	declare @part2 sysname
	declare @part3 sysname
	declare @part4 sysname

	select
		@part1 = parsename(@object_name, 4),
		@part2 = parsename(@object_name, 3),
		@part3 = parsename(@object_name, 2),
		@part4 = parsename(@object_name, 1)

	if @part1 is null and @part2 is null and @part3 is null
	begin
		set @name = @part4
	end
	else
	if @part1 is null and @part2 is null
	begin
		set @schema = @part3
		set @name = @part4
	end
	else
	if @part1 is null
	begin
		set @db = @part2
		set @schema = @part3
		set @name = @part4
	end
	else
	begin
		set @db = @part1
		set @schema = @part2
		set @name = @part3 + isnull(N'.' + @part4, N'')
	end

	set @object_id = $(SchemaName).object_id(@db, @schema, @name, @type)
	set @db = $(SchemaName)._resolve_db(@db, @name)
	set @schema = $(SchemaName)._resolve_schema(@db, @schema, @name);

	insert into @result
	(
		[object_id],
		[db],
		[schema],
		[name],
		[quoted_name]
	)
	values
	(
		@object_id,
		@db,
    	@schema,
		@name,
		$(SchemaName).quote_name(@db, @schema, @name, null)
	)
	
	return
end
go