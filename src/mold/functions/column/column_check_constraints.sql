create or alter function $(SchemaName).column_check_constraints
(
    @column $(SchemaName).object_name
)
returns table
as
return
(
    with parsed as
    (
        select  p.object_id,
                p.[schema],
                p.[table],
                p.[column],
                p.quoted_table,
                p.quoted_column
        from    $(SchemaName).parse_column_name(@column) p
    )
    select  cc.name                             as constraint_name,
            $(SchemaName)._normalize_check_constraint(cc.definition) as definition,
            cc.object_id                        as object_id,
            cc.create_date                      as create_date,
            cc.modify_date                      as modify_date,
            cc.is_ms_shipped                    as ms_shipped,
            cc.is_published                     as published,
            cc.is_schema_published              as schema_published,
            cc.is_disabled                      as disabled,
            cc.is_not_for_replication           as not_for_replication,
            cc.is_not_trusted                   as not_trusted,
            cc.uses_database_collation          as uses_db_collation,
            cc.is_system_named                  as system_named
    from    sys.check_constraints cc
    join    parsed p
            on  cc.parent_object_id = p.object_id
    where   (
            cc.parent_column_id = columnproperty(p.object_id, p.[column], 'columnid')
            or
            cc.parent_column_id = 0
            and $(SchemaName)._normalize_check_constraint(cc.definition)
                like N'%' + lower(p.[column]) + N'%'
        )
);
