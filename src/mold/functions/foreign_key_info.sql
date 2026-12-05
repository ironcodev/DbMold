-- =============================================
-- $(SchemaName).foreign_key_info
-- =============================================
-- Returns foreign key information based on fk constraint name or table/column(s)
--
-- @name accepts the same forms as index_info/table_exists:
--   'Table', 'Schema.Table', 'Db.Schema.Table', '[sales].[My.Table]'.
--
-- @name examples:
--      'FK_OrderDetails_OrderId'
--      'OrderDetails.OrderId'
--      'UserRoles(UserId,RoleId)
--
-- Returns table:
-- (
--      [constraint_name]   sysname null,
--      [child_table]       sysname null,
--      [child_column]      sysname null,
-- 	    [parent_table]	    sysname null,
-- 	    [parent_column]	    sysname null,
--      [delete_rule]       nvarchar(120),
--      [update_rule]       nvarchar(120)
-- )
--
-- Notes:
--  - does not support temp tables.
--  - child/parent columns are a comma-separated list if foriegn key is composite.
--
-- Depends on:
--      $(SchemaName).quote_name
--      $(SchemaName).parse_column_list
-- =============================================
drop function if exists $(SchemaName).foreign_key_info
go

create function $(SchemaName).foreign_key_info
(
	@name $(SchemaName).object_name
)
returns @result table
(
    [constraint_name]   sysname null,
    [child_table]       sysname null,
    [child_column]      sysname null,
	[parent_table]	    sysname null,
	[parent_column]	    sysname null,
    [delete_rule]       nvarchar(120),
    [update_rule]       nvarchar(120)
)
as
begin
    if exists
    (
        select 1
        from           sys.foreign_key_columns		fkc
		    inner join sys.objects					obj	on obj.object_id = fkc.constraint_object_id
        where obj.name = @name
    )
        insert into @result
        (
            [constraint_name],
            [child_table],
            [child_column],
            [parent_table],
            [parent_column],
            [delete_rule],
            [update_rule]
        )
        select
            obj.name,
            $(SchemaName).quote_name(null, sch.name, tch.name, null),
            cfk.name,
            $(SchemaName).quote_name(null, sp.name, tp.name, null),
            cpk.name,
            fk.delete_referential_action_desc,
            fk.update_referential_action_desc
        from			sys.foreign_key_columns		fkc
            inner join  sys.foreign_keys             fk     on fk.object_id = fkc.constraint_object_id
            inner join  sys.objects					obj		on obj.object_id = fkc.constraint_object_id
            inner join  sys.tables					tch		on tch.object_id = fkc.parent_object_id
            inner join  sys.schemas					sch		on tch.schema_id = sch.schema_id
            inner join  sys.columns					cfk		on cfk.column_id = fkc.parent_column_id and cfk.object_id = tch.object_id
            inner join  sys.tables					tp		on tp.object_id = fkc.referenced_object_id
            inner join  sys.schemas					sp		on tp.schema_id = sp.schema_id
            inner join  sys.columns					cpk		on cpk.column_id = fkc.referenced_column_id and cpk.object_id = tp.object_id
        where obj.name = @name
    else
    begin
        insert into @result
        (
            [constraint_name],
            [child_table],
            [child_column],
            [parent_table],
            [parent_column],
            [delete_rule],
            [update_rule]
        )
        select
            obj.name,
            pcl.[table],
            pcl.[column],
            object_name(fk.referenced_object_id),
            col_name(fkc.referenced_object_id, fkc.referenced_column_id),
            fk.delete_referential_action_desc,
            fk.update_referential_action_desc
        from            sys.foreign_keys        fk
            inner join  sys.foreign_key_columns fkc on fk.object_id = fkc.constraint_object_id
            inner join  sys.objects				obj	on obj.object_id = fkc.constraint_object_id
            inner join  $(SchemaName).parse_column_list(@name) pcl on pcl.object_id = fk.parent_object_id
        where col_name(fkc.parent_object_id, fkc.parent_column_id) = pcl.[column]
    end

	return
end

go
