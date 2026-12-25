create or alter function $(SchemaName).column_constraints
(
    @column $(SchemaName).object_name,
    @type   varchar(200)
)
returns table
as
return
(
    with parsed as
    (
        select  p.object_id, p.[schema], p.[table], p.[column]
        from    $(SchemaName).parse_column_name(@column) p
        where   p.[column] is not null

        union all

        select  p.object_id, p.[schema], p.[table], p.[column]
        from    $(SchemaName).parse_table_name(@column) p
        where   p.[column] is null
    ),
    t as
    (
        select  ltrim(rtrim(lower(value))) as token
        from    string_split(case when $(SchemaName).is_empty(@type) = 1 then 'All' else @type end, ',')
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
        where   p.[column] is not null
    )
    -- Check constraints
    select  'CC'                                                as constraint_type          ,
            cc.name                                             as constraint_name          ,
            cc.object_id                                        as constraint_object_id     ,
            cc.parent_object_id                                 as parent_object_id         ,
            quotename(object_schema_name(cc.parent_object_id))
            + '.' +
            quotename(object_name(cc.parent_object_id))         as parent_object            ,
            cc.parent_column_id                                 as parent_column_id         ,
            col_name(cc.parent_object_id, cc.parent_column_id)  as parent_column            ,
            cc.definition                                       as definition               ,
            cc.create_date                                      as create_date              ,
            cc.modify_date                                      as modify_date              ,
            cc.is_ms_shipped                                    as ms_shipped               ,
            cc.is_published                                     as published                ,
            cc.is_schema_published                              as schema_published         ,
            cc.is_disabled                                      as disabled                 ,
            cc.is_not_for_replication                           as not_for_replication      ,
            cc.is_not_trusted                                   as not_trusted              ,
            cc.uses_database_collation                          as uses_database_collation  ,
            cc.is_system_named                                  as system_named             ,
            cast(null as int)                                   as unique_index_id
    from            sys.check_constraints   cc
        inner join  parsed                  p on p.object_id = cc.parent_object_id
        cross join  want                    w
    where   w.cc = 1
      and   (
                p.[column] is null
                or cc.parent_column_id = columnproperty(p.object_id, p.[column], 'columnid')
                or (cc.parent_column_id = 0
                    and $(SchemaName)._normalize_check_constraint(cc.definition) like N'%' + lower(p.[column]) + N'%')
            )

    union all
    -- Default constraints
    select  'D'                                                 as constraint_type          ,
            dc.name                                             as constraint_name          ,
            dc.object_id                                        as constraint_object_id     ,
            dc.parent_object_id                                 as parent_object_id         ,
            quotename(object_schema_name(dc.parent_object_id))
            + '.' +
            quotename(object_name(dc.parent_object_id))         as parent_object            ,
            dc.parent_column_id                                 as parent_column_id         ,
            col_name(dc.parent_object_id, dc.parent_column_id)  as parent_column            ,
            dc.definition                                       as definition               ,
            dc.create_date                                      as create_date              ,
            dc.modify_date                                      as modify_date              ,
            dc.is_ms_shipped                                    as ms_shipped               ,
            dc.is_published                                     as published                ,
            dc.is_schema_published                              as schema_published         ,
            cast(0 as bit)                                      as disabled                 ,
            cast(0 as bit)                                      as not_for_replication      ,
            cast(0 as bit)                                      as not_trusted              ,
            cast(0 as bit)                                      as uses_database_collation  ,
            dc.is_system_named                                  as system_named             ,
            null                                                as unique_index_id
    from            sys.default_constraints dc
        inner join  parsed                  p on p.object_id = dc.parent_object_id
        cross join  want                    w
    where   w.d = 1
      and   (
                p.[column] is null
                or dc.parent_column_id = columnproperty(p.object_id, p.[column], 'columnid')
            )

    union all
    -- Unique constraints (via their backing unique index)
    select  'UC'                                                as constraint_type          ,
            kc.name                                             as constraint_name          ,
            kc.object_id                                        as constraint_object_id     ,
            kc.parent_object_id                                 as parent_object_id         ,
            quotename(object_schema_name(kc.parent_object_id))
                    + '.' +
            quotename(object_name(kc.parent_object_id))         as parent_object            ,
            ic.column_id                                        as parent_column_id         ,
            col_name(ic.object_id, ic.column_id)                as parent_column            ,
            cast(null as nvarchar(max))                         as definition               ,
            kc.create_date                                      as create_date              ,
            kc.modify_date                                      as modify_date              ,
            cast(0 as bit)                                      as ms_shipped               ,
            cast(0 as bit)                                      as published                ,
            cast(0 as bit)                                      as schema_published         ,
            cast(0 as bit)                                      as disabled                 ,
            cast(0 as bit)                                      as not_for_replication      ,
            cast(0 as bit)                                      as not_trusted              ,
            cast(0 as bit)                                      as uses_database_collation  ,
            kc.is_system_named                                  as system_named             ,
            kc.unique_index_id                                  as unique_index_id
    from            sys.key_constraints     kc
        join        sys.index_columns       ic  on ic.object_id = kc.parent_object_id and ic.index_id = kc.unique_index_id
        join        parsed                  p   on p.object_id = kc.parent_object_id
        cross join  want                    w
    where   w.uc = 1
      and   kc.type = 'UQ'
      and   ic.key_ordinal > 0
      and   (
                p.[column] is null
                or
                ic.column_id = columnproperty(p.object_id, p.[column], 'columnid')
            )

    union all
    -- Foreign keys (as the referencing side)
    select  'FKC'                                                   as constraint_type          ,
            fk.name                                                 as constraint_name          ,
            fk.object_id                                            as constraint_object_id     ,
            fkc.parent_object_id                                    as parent_object_id         ,
            quotename(object_schema_name(fkc.parent_object_id))
                    + '.' +
            quotename(object_name(fkc.parent_object_id))            as parent_object            ,
            fkc.parent_column_id                                    as parent_column_id         ,
            col_name(fkc.parent_object_id, fkc.parent_column_id)    as parent_column            ,
            cast(null as nvarchar(max))                             as definition               ,
            fk.create_date                                          as create_date              ,
            fk.modify_date                                          as modify_date              ,
            cast(0 as bit)                                          as ms_shipped               ,
            cast(0 as bit)                                          as published                ,
            cast(0 as bit)                                          as schema_published         ,
            fk.is_disabled                                          as disabled                 ,
            fk.is_not_for_replication                               as not_for_replication      ,
            fk.is_not_trusted                                       as not_trusted              ,
            cast(0 as bit)                                          as uses_database_collation  ,
            fk.is_system_named                                      as system_named             ,
            null                                                    as unique_index_id
    from            sys.foreign_keys        fk
        join        sys.foreign_key_columns fkc on fkc.constraint_object_id = fk.object_id
        join        parsed                  p   on p.object_id = fkc.parent_object_id
        cross join  want w
    where   w.fkc = 1
      and   (
                p.[column] is null
                or
                fkc.parent_column_id = columnproperty(p.object_id, p.[column], 'columnid')
            )
);
go

create or alter function $(SchemaName).col_constraints
(
    @column $(SchemaName).object_name,
    @type   varchar(200)
)
returns table
as
    return (select * from $(SchemaName).column_constraints(@column, @type));
go

create or alter function $(SchemaName).column_check_constraints
(
    @column $(SchemaName).object_name
)
returns table
as
return
(
    select
        constraint_name         ,
        constraint_object_id    ,
        parent_object           ,
        parent_column           ,
        definition              ,
        create_date             ,
        modify_date             ,
        ms_shipped              ,
        disabled                ,
        not_for_replication     ,
        not_trusted             ,
        published               ,
        schema_published        ,
        system_named            ,
        uses_database_collation
    from    $(SchemaName).column_constraints(@column, 'CC')
);
go

create or alter function $(SchemaName).col_ccs
(
    @column $(SchemaName).object_name
)
returns table
as
    return (select * from $(SchemaName).column_check_constraints(@column));
go

create or alter function $(SchemaName).col_ucs
(
    @column $(SchemaName).object_name
)
returns table
as
    return (select * from $(SchemaName).column_constraints(@column, 'UC'));
go