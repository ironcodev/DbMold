SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE or ALTER PROC $(SchemaName).set_column_desc
(
	@column			$(SchemaName).object_name,
	@description	nvarchar(4000)
) as
begin
	set nocount on

	declare
		@schema		sysname,
		@table		sysname,
		@column		sysname

	select
		@schema		= [schema]
		@table		= [table],
		@column		= [column]
	from $(SchemaName).parse_column_name(@column)

	if @schema is null or @table is null or @column is null
		throw 50000, N'set_column_desc: column not found.', 1;

	if not exists
	(
		SELECT 
			1
		FROM			sys.extended_properties	ep
			INNER JOIN	sys.columns				c ON ep.major_id = c.object_id AND ep.minor_id = c.column_id
			INNER JOIN	sys.tables				t ON c.object_id = t.object_id
			INNER JOIN	sys.schemas				s ON t.schema_id = s.schema_id
		WHERE 1 = 1
			AND ep.name = 'MS_Description'
			AND s.name = @schema
			AND t.name = @table
			AND c.name = @column
	)
	begin
		EXEC sp_addextendedproperty 
			@name = N'MS_Description', 
			@value = @description, 
			@level0type = N'SCHEMA', @level0name = @schema,
			@level1type = N'TABLE',  @level1name = @table,
			@level2type = N'COLUMN', @level2name = @column;
		
		print @schema + '.' + @table + '.' + @column + ' : desciption added'
	end
	else
	begin
		EXEC sp_updateextendedproperty 
			@name = N'MS_Description', 
			@value = @description, 
			@level0type = N'SCHEMA', @level0name = 'dbo',
			@level1type = N'TABLE',  @level1name = @table,
			@level2type = N'COLUMN', @level2name = @column;

		print @schema + '.' + @table + '.' + @column + ' : desciption updated'
	end
end
GO
