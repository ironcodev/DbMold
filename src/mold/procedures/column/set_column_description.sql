set ansi_nulls on
go
set quoted_identifier on
go
-- =============================================
-- $(SchemaName).set_column_description
-- =============================================
-- sets description for a column
--
-- Notes:
--	- temp tables are not supported.
--
-- Depends on:
--      $(SchemaName).is_empty
--      $(SchemaName).parse_column_name
-- =============================================
create or alter proc $(SchemaName).set_column_description
(
	@name			$(SchemaName).object_name,
	@description	nvarchar(4000)
) as
begin
	set nocount on

	declare
		@schema		sysname,
		@table		sysname,
		@column		sysname

	select
		@schema		= [schema],
		@table		= [table],
		@column		= [column]
	from $(SchemaName).parse_column_name(@name)

	if @schema is null or @table is null or @column is null
		throw 50000, N'set_column_description: column not found.', 1;

	if not exists
	(
		select 
			1
		from			sys.extended_properties	ep
			inner join	sys.columns				c on ep.major_id = c.object_id and ep.minor_id = c.column_id
			inner join	sys.tables				t on c.object_id = t.object_id
			inner join	sys.schemas				s on t.schema_id = s.schema_id
		where 1 = 1
			and ep.name = 'MS_Description'
			and s.name = @schema
			and t.name = @table
			and c.name = @column
	)
	begin
		exec sp_addextendedproperty 
			@name = N'MS_Description', 
			@value = @description, 
			@level0type = N'schema', @level0name = @schema,
			@level1type = N'table',  @level1name = @table,
			@level2type = N'COLUMN', @level2name = @column;
		
		print @schema + '.' + @table + '.' + @column + ' : desciption added'
	end
	else
	begin
		exec sp_updateextendedproperty 
			@name = N'MS_Description', 
			@value = @description, 
			@level0type = N'schema', @level0name = 'dbo',
			@level1type = N'table',  @level1name = @table,
			@level2type = N'COLUMN', @level2name = @column;

		print @schema + '.' + @table + '.' + @column + ' : desciption updated'
	end
end
go

create or alter proc $(SchemaName).set_col_desc
(
	@name	$(SchemaName).object_name,
	@desc	nvarchar(4000)
) as
begin
	set nocount on

	exec $(SchemaName).set_column_description @name, @desc
end
go