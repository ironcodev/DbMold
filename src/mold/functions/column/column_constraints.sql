create or alter function $(SchemaName).column_constraints
(
    @column $(SchemaName).object_name,
    @type   varchar(200) = 'All'
)
returns table
as
return
(
    with parsed as
    (
        select  p.object_id, p.[schema], p.[table], p.[column]
        from    $(SchemaName).parse_column_name(@column) p
    ),
    t as
    (
        select  ltrim(rtrim(lower(value))) as token
        from    string_split(isnull(@type, 'All'), ',')
    ),
    want as
    (
        select  case when exists (select 1 from t where token in ('all')) then 1
                     when exists (select 1 from t where token in ('cc','check-constraint','check constraint')) then 1
                     else 0 end as cc,
                case when exists (select 1 from t where token in ('all')) then 1
                     when exists (select 1 from t where token in ('uc','unique-constraint','unique constraint')) then 1
                     else 0 end as uc,
                case when exists (select 1 from t where token in ('all')) then 1
                     when exists (select 1 from t where token in ('d','default','default-constraint','default constraint')) then 1
                     else 0 end as d,
                case when exists (select 1 from t where token in ('all')) then 1
                     when exists (select 1 from t where token in ('fkc','foreign-key','foreign key','foreign-key-constraint','foreign key constraint')) then 1
                     else 0 end as fkc
    ),
    colid as
    (
        select  p.object_id,
                columnproperty(p.object_id, p.[column], 'columnid') as column_id,
                lower(p.[column]) as column_name
        from    parsed p
    )
    -- Check constraints
    select  'CC'                                as constraint_type,
            cc.name                             as constraint_name,
            cc.object_id                        as object_id,
            $(SchemaName)._normalize_check_constraint(cc.definition) as definition,
            cc.create_date, cc.modify_date,
            cc.is_ms_shipped                    as ms_shipped,
            cc.is_published                     as published,
            cc.is_schema_published              as schema_published,
            cc.is_disabled                      as disabled,
            cc.is_not_for_replication           as not_for_replication,
            cc.is_not_trusted                   as not_trusted,
            cc.uses_database_collation          as uses_db_collation,
            cc.is_system_named                  as system_named,
            cast(null as int)                   as unique_index_id,
            cast(null as int)                   as referenced_object_id,
            cast(null as int)                   as key_index_id,
            cast(null as tinyint)               as delete_referential_action,
            cast(null as tinyint)               as update_referential_action
    from    sys.check_constraints cc
    join    colid c on c.object_id = cc.parent_object_id
    cross join want w
    where   w.cc = 1
      and   (cc.parent_column_id = c.column_id
             or (cc.parent_column_id = 0
                 and $(SchemaName)._normalize_check_constraint(cc.definition) like N'%' + c.column_name + N'%'))

    union all
    -- Default constraints
    select  'D', dc.name, dc.object_id,
            $(SchemaName)._normalize_check_constraint(dc.definition),
            dc.create_date, dc.modify_date,
            dc.is_ms_shipped, dc.is_published, dc.is_schema_published,
            cast(0 as bit) as disabled,
            cast(0 as bit) as not_for_replication,
            cast(0 as bit) as not_trusted,
            cast(0 as bit) as uses_db_collation,
            dc.is_system_named,
            null, null, null, null, null
    from    sys.default_constraints dc
    join    colid c on c.object_id = dc.parent_object_id and c.column_id = dc.parent_column_id
    cross join want w
    where   w.d = 1

    union all
    -- Unique constraints (via their backing unique index)
    select  'UC', kc.name, kc.object_id,
            cast(null as nvarchar(max)) as definition,
            kc.create_date, kc.modify_date,
            cast(0 as bit), cast(0 as bit), cast(0 as bit),
            cast(0 as bit), cast(0 as bit), cast(0 as bit), cast(0 as bit),
            kc.is_system_named,
            kc.unique_index_id, null, null, null, null
    from    sys.key_constraints kc
    join    sys.index_columns ic on ic.object_id = kc.parent_object_id and ic.index_id = kc.unique_index_id
    join    colid c on c.object_id = kc.parent_object_id and c.column_id = ic.column_id
    cross join want w
    where   w.uc = 1
      and   kc.type = 'UQ'
      and   ic.key_ordinal > 0

    union all
    -- Foreign keys (as the referencing side)
    select  'FKC', fk.name, fk.object_id,
            cast(null as nvarchar(max)) as definition,
            fk.create_date, fk.modify_date,
            cast(0 as bit), cast(0 as bit), cast(0 as bit),
            fk.is_disabled, fk.is_not_for_replication, fk.is_not_trusted, cast(0 as bit),
            fk.is_system_named,
            null, fk.referenced_object_id, fk.key_index_id,
            fk.delete_referential_action, fk.update_referential_action
    from    sys.foreign_keys fk
    join    sys.foreign_key_columns fkc on fkc.constraint_object_id = fk.object_id
    join    colid c on c.object_id = fkc.parent_object_id and c.column_id = fkc.parent_column_id
    cross join want w
    where   w.fkc = 1
);