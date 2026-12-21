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
--      $(SchemaName).parse_column_names
-- =============================================
create or alter function $(SchemaName).foreign_key_info
(
	@name $(SchemaName).object_name,
    @dir    varchar(8)
)
returns @result table
(
    direction               varchar(8) null ,
    constraint_name         sysname null    ,
    constraint_object_id    int null        ,

    child_schema            sysname null    ,
    child_table             sysname null    ,
    child_column            sysname null    ,

    parent_schema           sysname null    ,
    parent_table            sysname null    ,
    parent_column           sysname null    ,

    key_index_id            int null        ,
    constraint_column_id    int null        ,
    create_date             datetime null   ,
    modify_date             datetime null   ,
    ms_shipped              bit null        ,
    disabled                bit null        ,
    not_for_replication     bit null        ,
    not_trusted             bit null        ,
    published               bit null        ,
    schema_published        bit null        ,
    system_named            bit null        ,
    delete_rule             varchar(12) null,
    update_rule             varchar(12) null
)
as
begin
    declare @constraint_object_id int

    select @constraint_object_id = object_id from $(SchemaName).parse_object_name(@name, 'F')

    if @constraint_object_id is not null
        insert into @result
        select
            direction               = cast('outgoing' as varchar(8)),
            constraint_name         = fk.name,
            constraint_object_id    = fk.object_id,
            child_schema            = object_schema_name(fk.parent_object_id),
            child_table             = object_name(fk.parent_object_id),
            child_column            = pc.name,

            parent_schema           = object_schema_name(fk.referenced_object_id),
            parent_table            = object_name(fk.referenced_object_id),
            parent_column           = rc.name,

            key_index_id            = fk.key_index_id,
            constraint_column_id    = fkc.constraint_column_id,
            create_date             = fk.create_date,
            modify_date             = fk.modify_date,
            ms_shipped              = fk.is_ms_shipped,
            disabled                = fk.is_disabled,
            not_for_replication     = fk.is_not_for_replication,
            not_trusted             = fk.is_not_trusted,
            published               = fk.is_published,
            schema_published        = fk.is_schema_published,
            system_named            = fk.is_system_named,
            delete_rule             = fk.delete_referential_action_desc,
            update_rule             = fk.update_referential_action_desc
        from            sys.foreign_key_columns fkc
            inner join  sys.foreign_keys        fk  on  fk.object_id = fkc.constraint_object_id
            inner join  sys.columns             pc  on  pc.object_id = fkc.parent_object_id and pc.column_id = fkc.parent_column_id
            inner join  sys.columns             rc  on  rc.object_id = fkc.referenced_object_id and rc.column_id = fkc.referenced_column_id
        where fk.object_id = @constraint_object_id

        union all

        select
            direction               = cast('incoming' as varchar(8)),
            constraint_name         = fk.name,
            constraint_object_id    = fk.object_id,
            child_schema            = object_schema_name(fk.parent_object_id),
            child_table             = object_name(fk.parent_object_id),
            child_column            = pc.name,

            parent_schema           = object_schema_name(fk.referenced_object_id),
            parent_table            = object_name(fk.referenced_object_id),
            parent_column           = rc.name,

            key_index_id            = fk.key_index_id,
            constraint_column_id    = fkc.constraint_column_id,
            create_date             = fk.create_date,
            modify_date             = fk.modify_date,
            ms_shipped              = fk.is_ms_shipped,
            disabled                = fk.is_disabled,
            not_for_replication     = fk.is_not_for_replication,
            not_trusted             = fk.is_not_trusted,
            published               = fk.is_published,
            schema_published        = fk.is_schema_published,
            system_named            = fk.is_system_named,
            delete_rule             = fk.delete_referential_action_desc,
            update_rule             = fk.update_referential_action_desc
        from            sys.foreign_key_columns fkc
            inner join  sys.foreign_keys        fk  on  fk.object_id = fkc.constraint_object_id
            inner join  sys.columns             pc  on  pc.object_id = fkc.parent_object_id and pc.column_id = fkc.parent_column_id
            inner join  sys.columns             rc  on  rc.object_id = fkc.referenced_object_id and rc.column_id = fkc.referenced_column_id
        where fk.object_id = @constraint_object_id
    else
        insert into @result
        select
            direction               = cast('outgoing' as varchar(8)),
            constraint_name         = fk.name,
            constraint_object_id    = fk.object_id,
            child_schema            = object_schema_name(fk.parent_object_id),
            child_table             = object_name(fk.parent_object_id),
            child_column            = pc.name,

            parent_schema           = object_schema_name(fk.referenced_object_id),
            parent_table            = object_name(fk.referenced_object_id),
            parent_column           = rc.name,

            key_index_id            = fk.key_index_id,
            constraint_column_id    = fkc.constraint_column_id,
            create_date             = fk.create_date,
            modify_date             = fk.modify_date,
            ms_shipped              = fk.is_ms_shipped,
            disabled                = fk.is_disabled,
            not_for_replication     = fk.is_not_for_replication,
            not_trusted             = fk.is_not_trusted,
            published               = fk.is_published,
            schema_published        = fk.is_schema_published,
            system_named            = fk.is_system_named,
            delete_rule             = fk.delete_referential_action_desc,
            update_rule             = fk.update_referential_action_desc
        from            sys.foreign_key_columns fkc
            inner join  sys.foreign_keys        fk  on  fk.object_id = fkc.constraint_object_id
            inner join  sys.columns             pc  on  pc.object_id = fkc.parent_object_id and pc.column_id = fkc.parent_column_id
            inner join  sys.columns             rc  on  rc.object_id = fkc.referenced_object_id and rc.column_id = fkc.referenced_column_id
            inner join  $(SchemaName).parse_column_names(@name)
                                                pcl on  fkc.parent_object_id = pcl.object_id
                                                            and object_name(fk.parent_object_id) = pcl.[table]
                                                            and pc.name = pcl.[column]

        union all

        select
            direction               = cast('incoming' as varchar(8)),
            constraint_name         = fk.name,
            constraint_object_id    = fk.object_id,
            child_schema            = object_schema_name(fk.parent_object_id),
            child_table             = object_name(fk.parent_object_id),
            child_column            = pc.name,

            parent_schema           = object_schema_name(fk.referenced_object_id),
            parent_table            = object_name(fk.referenced_object_id),
            parent_column           = rc.name,

            key_index_id            = fk.key_index_id,
            constraint_column_id    = fkc.constraint_column_id,
            create_date             = fk.create_date,
            modify_date             = fk.modify_date,
            ms_shipped              = fk.is_ms_shipped,
            disabled                = fk.is_disabled,
            not_for_replication     = fk.is_not_for_replication,
            not_trusted             = fk.is_not_trusted,
            published               = fk.is_published,
            schema_published        = fk.is_schema_published,
            system_named            = fk.is_system_named,
            delete_rule             = fk.delete_referential_action_desc,
            update_rule             = fk.update_referential_action_desc
        from            sys.foreign_key_columns fkc
            inner join  sys.foreign_keys        fk  on  fk.object_id = fkc.constraint_object_id
            inner join  sys.columns             pc  on  pc.object_id = fkc.parent_object_id and pc.column_id = fkc.parent_column_id
            inner join  sys.columns             rc  on  rc.object_id = fkc.referenced_object_id and rc.column_id = fkc.referenced_column_id
            inner join  $(SchemaName).parse_column_names(@name)
                                                pcl on  fkc.referenced_object_id = pcl.object_id
                                                            and object_name(fk.referenced_object_id) = pcl.[table]
                                                            and rc.name = pcl.[column]
	
    if @dir is not null and @dir <> '' and @dir in ('in', 'out', 'incoming', 'outgoing')
        delete from @result
        where
            (@dir in ('in', 'incoming') and [direction] <> 'incoming')
            or
            (@dir in ('out', 'outgoing') and [direction] <> 'outgoing');

    return
end

go

create or alter function $(SchemaName).fk_info
(
	@name $(SchemaName).object_name,
    @dir    varchar(8)
)
returns table
as
    return (select * from $(SchemaName).foreign_key_info(@name, @dir));
go