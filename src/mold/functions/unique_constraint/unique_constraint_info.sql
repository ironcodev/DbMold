-- =============================================
-- $(SchemaName).unique_constraint_info
-- =============================================
-- Returns unique constraint information as a table if given
-- table/column(s)/constraint name matches, otherwise returns no rows.
--
--  Input
--   name              type                       desc
-- ========== ========================= ============================
--   @name    $(SchemaName).object_name table/column(s)/constraint name
--
-- Notes:
--  - Current database only.
--  - Temp tables not supported.
--  - Check is done against sys.key_constraints joined to sys.index_columns
--  - @name is ...
--      - a table name
--      - a single column name, e.g. Users.Email
--      - a column list with sort order, e.g. 'dbo.Users(Email desc, TenantId)'
--      - a unique-constraint name.
--  - parent_columns is the key_ordinal-ordered, comma-separated column list.
--  - [definition] is that list with each column followed by ASC/DESC.
--
-- Examples:
--   select * from $(SchemaName).unique_constraint_info(N'dbo.Users')
--   select * from $(SchemaName).unique_constraint_info(N'dbo.Users.Email')
--   select * from $(SchemaName).unique_constraint_info(N'UQ_Users_Email')
--   select * from $(SchemaName).unique_constraint_info(N'dbo.Users(Email, TenantId desc)')
--
-- Depends on:
--      $(SchemaName).is_empty
--      $(SchemaName).parse_table_name
--      $(SchemaName).parse_object_name
--      $(SchemaName).parse_column_names
-- =============================================
create or alter function $(SchemaName).unique_constraint_info
(
    @name $(SchemaName).object_name
)
returns @result table
(
    constraint_name         sysname                     null,
    constraint_object_id    int                         null,
    parent_object_id        int                         null,
    parent_object           $(SchemaName).object_name   null,

    parent_columns          nvarchar(max)               null,
    [definition]            nvarchar(max)               null,

    create_date             datetime                    null,
    modify_date             datetime                    null,
    enforced                bit                         null,
    ms_shipped              bit                         null,
    published               bit                         null,
    schema_published        bit                         null,
    system_named            bit                         null,
    index_id                int                         null
)
as
begin
    if $(SchemaName).is_empty(@name) = 1
        return;

    declare @info table
    (
        [object_id] int null,
        [db]        sysname null,
        [schema]    sysname null,
        [name]      sysname null
    )
    declare @columns table
    (
        [object_id]     int null,
        [db]            sysname null,
        [schema]        sysname null,
        [table]         sysname null,
        [column]        sysname null,
        [ord]           int null,
        [sort]          varchar(4) null,
        [sort_valid]    bit null
    )

    insert into @info
    (
        [object_id] ,
        [db]        ,
        [schema]    ,
        [name]
    )
    select
        [object_id] ,
        [db]        ,
        [schema]    ,
        [name]
    from $(SchemaName).parse_object_name(@name, 'UQ')

    if exists (select 1 from @info where object_id is not null)
    begin
        if exists (select 1 from @info where [db] <> db_name())
            return;

        insert into @result
        (
            constraint_name     ,
            constraint_object_id,
            parent_object_id    ,
            parent_object       ,

            parent_columns      ,
            [definition]        ,

            create_date         ,
            modify_date         ,
            enforced            ,
            ms_shipped          ,
            published           ,
            schema_published    ,
            system_named        ,
            index_id            
        )
        select
            kc.name                     as constraint_name,
            kc.object_id                as constraint_object_id,
            kc.parent_object_id         as parent_object_id,
            quotename(object_schema_name(kc.parent_object_id))
                    + '.' +
            quotename(object_name(kc.parent_object_id))
                                        as parent_object,
            string_agg(c1.name, ',')    as parent_columns,
            string_agg(quotename(c1.name) + ' ' +
                case when ic.is_descending_key = 1 then 'desc' else 'asc' end, ',') as [definition],
            kc.create_date,
            kc.modify_date,

            kc.is_enforced              as enforced,
            kc.is_ms_shipped            as ms_shipped,
            kc.is_published             as published,
            kc.is_schema_published      as schema_published,
            kc.is_system_named          as system_named,
            ic.index_id
        from            sys.key_constraints kc
            inner join  sys.index_columns   ic on ic.object_id = kc.parent_object_id and ic.index_id = kc.unique_index_id
            inner join  sys.columns         c1 on kc.parent_object_id = c1.object_id and ic.column_id = c1.column_id
            inner join  sys.schemas         s  on kc.schema_id = s.schema_id
            inner join  @info               i  on s.name = i.[schema] and kc.[object_id] = i.[object_id]
        where kc.type = 'uq' and ic.is_included_column = 0
        group by
            kc.object_id,
            kc.name,
            kc.parent_object_id,
            kc.create_date,
            kc.modify_date,
            kc.is_enforced,
            kc.is_ms_shipped,
            kc.is_published,
            kc.is_schema_published,
            kc.is_system_named,
            ic.index_id
    end
    else
    begin
        delete from @info

        insert into @info
        (
            [object_id] ,
            [db]        ,
            [schema]
        )
        select
            [object_id] ,
            [db]        ,
            [schema]
        from $(SchemaName).parse_table_name(@name)
        where [object_id] is not null and [column] is null

        if exists (select 1 from @info)
        begin
            if exists (select 1 from @info where [db] <> db_name())
                return;

            insert into @result
            (
                constraint_name     ,
                constraint_object_id,
                parent_object_id    ,
                parent_object       ,

                parent_columns      ,
                [definition]        ,

                create_date         ,
                modify_date         ,
                enforced            ,
                ms_shipped          ,
                published           ,
                schema_published    ,
                system_named        ,
                index_id            
            )
            select
                kc.name                     as constraint_name,
                kc.object_id                as constraint_object_id,
                kc.parent_object_id         as parent_object_id,
                quotename(object_schema_name(kc.parent_object_id))
                        + '.' +
                quotename(object_name(kc.parent_object_id))
                                            as parent_object,
                string_agg(c1.name, ',')    as parent_columns,
                string_agg(quotename(c1.name) + ' ' +
                    case when ic.is_descending_key = 1 then 'desc' else 'asc' end, ',') as [definition],
                kc.create_date,
                kc.modify_date,

                kc.is_enforced              as enforced,
                kc.is_ms_shipped            as ms_shipped,
                kc.is_published             as published,
                kc.is_schema_published      as schema_published,
                kc.is_system_named          as system_named,
                ic.index_id
            from            sys.key_constraints kc
                inner join  sys.index_columns   ic on ic.object_id = kc.parent_object_id and ic.index_id = kc.unique_index_id
                inner join  sys.columns         c1 on kc.parent_object_id = c1.object_id and ic.column_id = c1.column_id
                inner join  sys.tables          t  on kc.parent_object_id = t.object_id
                inner join  sys.schemas         s  on t.schema_id = s.schema_id
                inner join  @info               i  on s.name = i.[schema] and kc.[parent_object_id] = i.[object_id]
            where kc.type = 'uq' and ic.is_included_column = 0
            group by
                kc.object_id,
                kc.name,
                kc.parent_object_id,
                kc.create_date,
                kc.modify_date,
                kc.is_enforced,
                kc.is_ms_shipped,
                kc.is_published,
                kc.is_schema_published,
                kc.is_system_named,
                ic.index_id
        end
        else
        begin
            insert into @columns
            (
                [object_id] ,
                [db]        ,
                [schema]    ,
                [table]     ,
                [column]    ,
                [ord]       ,
                [sort]      ,
                [sort_valid]
            )
            select
                [object_id] ,
                [db]        ,
                [schema]    ,
                [table]     ,
                [column]    ,
                [ord]       ,
                [sort]      ,
                [sort_valid]
            from $(SchemaName).parse_column_names(@name)

            if not exists (select 1 from @columns where [object_id] is not null)
                return;

            if exists (select 1 from @columns where [db] <> db_name())
                return;
            
            insert into @result
            (
                constraint_name     ,
                constraint_object_id,
                parent_object_id    ,
                parent_object       ,

                parent_columns      ,
                [definition]        ,

                create_date         ,
                modify_date         ,
                enforced            ,
                ms_shipped          ,
                published           ,
                schema_published    ,
                system_named        ,
                index_id            
            )
            select
                kc.name                     as constraint_name,
                kc.object_id                as constraint_object_id,
                kc.parent_object_id         as parent_object_id,
                quotename(object_schema_name(kc.parent_object_id))
                        + '.' +
                quotename(object_name(kc.parent_object_id))
                                            as parent_object,
                string_agg(c1.name, ',')    as parent_columns,
                string_agg(quotename(c1.name) + ' ' +
                    case when ic.is_descending_key = 1 then 'desc' else 'asc' end, ',') as [definition],
                kc.create_date,
                kc.modify_date,

                kc.is_enforced              as enforced,
                kc.is_ms_shipped            as ms_shipped,
                kc.is_published             as published,
                kc.is_schema_published      as schema_published,
                kc.is_system_named          as system_named,
                ic.index_id
            from            sys.key_constraints kc
                inner join  sys.index_columns   ic on ic.object_id = kc.parent_object_id and ic.index_id = kc.unique_index_id
                inner join  sys.columns         c1 on kc.parent_object_id = c1.object_id and ic.column_id = c1.column_id
                inner join  @columns            c2 on ic.[object_id] = c2.[object_id]
                                                    and c1.name = c2.[column]
                                                    and ic.[key_ordinal] = c2.[ord]
                                                    and ic.is_descending_key =
                                                        case when isnull(c2.[sort], 'asc') = 'desc' then 1 else 0 end
            where kc.type = 'uq' and isnull(c2.[sort_valid], 1) = 1 and ic.is_included_column = 0
            group by
                kc.object_id,
                kc.name,
                kc.parent_object_id,
                kc.create_date,
                kc.modify_date,
                kc.is_enforced,
                kc.is_ms_shipped,
                kc.is_published,
                kc.is_schema_published,
                kc.is_system_named,
                ic.index_id
        end
    end

    return;
end
go

create or alter function $(SchemaName).uc_info
(
    @name $(SchemaName).object_name
)
returns table
as
    return (select * from $(SchemaName).unique_constraint_info(@name));
go