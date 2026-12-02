-- =============================================
-- $(SchemaName).foreign_key_info
-- =============================================
-- Returns foreign key information based on fk constraint name or table/column(s)
--
-- @name accepts the same forms as index_info/table_exists:
--   'Table', 'Schema.Table', 'Db.Schema.Table', '[sales].[My.Table]'.
-- @name examples:
--      'FK_OrderDetails_OrderId'
--      'OrderDetails.OrderId'
--      'UserRoles(UserId,RoleId)
-- =============================================
create or alter function $(SchemaName).foreign_key_info
(
	@name $(SchemaName).object_name
)
returns @result table
(
    [name]          sysname null,
    [child_table]   sysname null,
    [child_column]  sysname null,
	[parent_table]	sysname null,
	[parent_column]	sysname null
)
as
begin
    if exists
    (
        select 1
        from           sys.foreign_key_columns		fkc
		    inner join sys.objects					obj		on obj.object_id = fkc.constraint_object_id
        where obj.name = @name
    )
        insert into @result
        (
            @name,
            [child_table],
            [child_column],
            [parent_table],
            [parent_column]
        )
        select
            $(SchemaName).quote_name(null, sch.name, tch.name, null),
            STRING_AGG(cfk.name, ','),
            $(SchemaName).quote_name(null, sp.name, tp.name, null),
            STRING_AGG(cpk.name, ',') as [parent_column]
        from			sys.foreign_key_columns		fkc
            inner join  sys.objects					obj		on obj.object_id = fkc.constraint_object_id
            inner join  sys.tables					tch		on tch.object_id = fkc.parent_object_id
            inner join  sys.schemas					sch		on tch.schema_id = sch.schema_id
            inner join  sys.columns					cfk		on cfk.column_id = fkc.parent_column_id AND cfk.object_id = tch.object_id
            inner join  sys.tables					tp		on tp.object_id = fkc.referenced_object_id
            inner join  sys.schemas					sp		on tp.schema_id = sp.schema_id
            inner join  sys.columns					cpk		on cpk.column_id = fkc.referenced_column_id AND cpk.object_id = tp.object_id
        where obj.name = @name
        group by
            obj.name,
            sch.name,
            tch.name,
            tp.name,
            sp.name
    else
    begin
        insert into @result
        (
            [name],
            [child_table],
            [child_column],
            [parent_table],
            [parent_column]
        )
        SELECT
            obj.name,
            pcl.table,
            STRING_AGG(pcl.column, ','),
            OBJECT_NAME(fk.referenced_object_id),
            COL_NAME(fkc.referenced_object_id, fkc.referenced_column_id)
        FROM            sys.foreign_keys        fk
            INNER JOIN  sys.foreign_key_columns fkc ON fk.object_id = fkc.constraint_object_id
            INNER JOIN  sys.objects				obj	ON obj.object_id = fkc.constraint_object_id
            INNER JOIN  $(SchemaName).parse_column_list(@name) pcl ON pcl.object_id = fk.parent_object_id
        WHERE COL_NAME(fkc.parent_object_id, fkc.parent_column_id) = @child_column
        GROUP BY obj.name, pcl.table, fk.referenced_object_id, fkc.referenced_object_id, fkc.referenced_column_id
    end

	return
end

GO
