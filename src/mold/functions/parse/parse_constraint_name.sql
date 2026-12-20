-- =============================================
-- $(SchemaName).parse_constraint_name
-- =============================================
-- parses a string assuming it contains
--		a column name
--		a table name
--		or a constraint name
-- and returns the object_id, parent_object_id (object_id of table) and column as a row.
--
-- Notes:
--	- Does not support temp tables.
--	- Applies to current database only.
--
-- Examples:
--	column:
--   'Table.Column'                 -> {db_name()}.dbo.Table.Column
--   'Schema.Table.Column'          -> {db_name()}.Schema.Table.Column
--   'Db.Schema.Table.Column'       -> {db_name()}.Db.Schema.Table.Column
--   '[sales].[My.Table].[Column]'	-> {db_name()}.sales.[My.Table].[Column]
--	table:
--   'Table'                  		-> {db_name()}.dbo.Table
--   'Schema.Table'           		-> {db_name()}.Schema.Table
--   'Db.Schema.Table'        		-> {db_name()}.Db.Schema.Table
--   '[sales].[My.Table]'	  		-> {db_name()}.sales.[My.Table]
--	name
--	 'DF_Users_IsActive'
--	 'CK_Users_AgeGt0'
--	 'UC_Users_username'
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
--      $(SchemaName).is_empty
--      $(SchemaName).parse_column_name
--      $(SchemaName).parse_table_name
--      $(SchemaName).parse_object_name
-- =============================================
create or alter function $(SchemaName).parse_constraint_name
(
	@name $(SchemaName).object_name,
    @type nvarchar(2)
)
returns @result table 
(
	[object_id]			int     null,
	[parent_object_id]	int     null,
	[column]			sysname null
)
as
begin
	if $(SchemaName).is_empty(@name) = 1
        return;

    declare
        @object_id          int,
        @parent_object_id   int,
        @column             sysname,
        @db                 sysname;

    select top (1)
        @parent_object_id   = [object_id],
        @db                 = [db],
        @column             = [column]
    from
    (
        select
            [object_id],
            [db],
            [column]
        from $(SchemaName).parse_column_name(@name)
        where [object_id] is not null and [column] is not null
        union all
        select
            [object_id],
            [db],
            null
        from $(SchemaName).parse_table_name(@name)
        where [object_id] is not null and [column] is null
    ) q

    if @parent_object_id is null
    begin
        set @column = null

        select top (1)
            @object_id  = [object_id],
            @db         = [db]
        from $(SchemaName).parse_object_name(@name, @type);
    end

    if (@parent_object_id is null and @object_id is null) or @db <> db_name()
        return;
	
	insert into @result
	(
		[object_id],
		[parent_object_id],
		[column]
	)
	values
	(
		@object_id,
		@parent_object_id,
		@column
	)

	return
end
go