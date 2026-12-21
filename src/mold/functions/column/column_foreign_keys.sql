-- =============================================
-- $(SchemaName).column_foreign_keys
-- =============================================
-- Returns incoming and/or outgoing foreign keys of a given column.
--
-- Input formats:
--   'Table.Column'
--   'Schema.Table.Column'
--   'Db.Schema.Table.Column'
--   '[sales].[My.Table].[My.Column]'
--
-- Returns table
-- (
--      [direction]               varchar(8) -- 'incoming', 'outgoing',
--      [constraint_name]         sysname,
--      [child_schema]            sysname,
--      [child_table]             sysname,
--      [child_column]            sysname,
--      [parent_schema]           sysname,
--      [parent_table]            sysname,
--      [parent_column]           sysname,
--      [constraint_column_id]    int,
--      [is_disabled]             bit,
--      [is_not_trusted]          bit,
--      [delete_rule]             varchar(120),
--      [update_rule]             varchar(120)
-- )
--
-- Notes:
--   - does not support temp tables.
--
-- Dependens on:
--      $(SchemaName).parse_column_name
--      $(SchemaName).parse_table_name
-- =============================================
create or alter function $(SchemaName).column_foreign_keys
(
    @column $(SchemaName).object_name,
    @dir    varchar(8)
)
returns table
as
return
(
    with parsed as
    (
        select
            [object_id], [db], [schema], [table], [column]
        from $(SchemaName).parse_column_names(@column)
        where [column] is not null

        union all

        select
            [object_id], [db], [schema], [table], [column]
        from $(SchemaName).parse_table_name(@column)
        where [column] is null
    ),
    target_columns as
    (
        select
            c.[object_id],
            c.[column_id],
            p.[column]
        from            parsed      p
            inner join  sys.columns c   on  c.object_id = p.object_id
                                            and (c.name = p.[column] or p.[column] is null)
        where p.object_id is not null and p.[db] = db_name()
    )
    select
        direction               = cast('outgoing' as varchar(8)),
        constraint_name         = fk.name,
        constraint_object_id    = fk.object_id,
        original_child_column   = tc.[column],
        child_schema            = object_schema_name(fk.parent_object_id),
        child_table             = object_name(fk.parent_object_id),
        child_column            = pc.name,

        parent_schema           = object_schema_name(fk.referenced_object_id),
        parent_table            = object_name(fk.referenced_object_id),
        original_parent_column  = null,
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
        system_named            = fk.is_system_named,
        delete_rule             = fk.delete_referential_action_desc,
        update_rule             = fk.update_referential_action_desc
    from            target_columns          tc
        inner join  sys.foreign_key_columns fkc on  fkc.parent_object_id = tc.object_id and fkc.parent_column_id = tc.column_id
        inner join  sys.foreign_keys        fk  on  fk.object_id = fkc.constraint_object_id
        inner join  sys.columns             pc  on  pc.object_id = fkc.parent_object_id and pc.column_id = fkc.parent_column_id
        inner join  sys.columns             rc  on  rc.object_id = fkc.referenced_object_id and rc.column_id = fkc.referenced_column_id
    where @dir is null or @dir = '' or @dir in ('out', 'outgoing')

    union all

    select
        direction               = cast('incoming' as varchar(8)),
        constraint_name         = fk.name,
        constraint_object_id    = fk.object_id,
        original_child_column   = null,
        child_schema            = object_schema_name(fk.parent_object_id),
        child_table             = object_name(fk.parent_object_id),
        child_column            = pc.name,

        parent_schema           = object_schema_name(fk.referenced_object_id),
        parent_table            = object_name(fk.referenced_object_id),
        original_parent_column  = tc.[column],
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
        system_named            = fk.is_system_named,
        delete_rule             = fk.delete_referential_action_desc,
        update_rule             = fk.update_referential_action_desc
    from            target_columns          tc
        inner join  sys.foreign_key_columns fkc on  fkc.referenced_object_id = tc.object_id and fkc.referenced_column_id = tc.column_id
        inner join  sys.foreign_keys        fk  on  fk.object_id = fkc.constraint_object_id
        inner join  sys.columns             pc  on  pc.object_id = fkc.parent_object_id and pc.column_id = fkc.parent_column_id
        inner join  sys.columns             rc  on  rc.object_id = fkc.referenced_object_id and rc.column_id = fkc.referenced_column_id
    where @dir is null or @dir = '' or @dir in ('in', 'incoming')
);
go

create or alter function $(SchemaName).col_fks
(
    @column $(SchemaName).object_name,
    @dir varchar(8)
)
returns table
as
    return (select * from $(SchemaName).column_foreign_keys(@column, @dir))
go
