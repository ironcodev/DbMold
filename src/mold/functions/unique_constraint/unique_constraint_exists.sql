-- =============================================
-- $(SchemaName).unique_constraint_exists
-- =============================================
-- Returns 1 if given table has a UNIQUE CONSTRAINT matching given table/column(s)/constraint name
--  otherwise returns 0.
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
--
-- Examples:
--   select $(SchemaName).unique_constraint_exists(N'dbo.Users')
--   select $(SchemaName).unique_constraint_exists(N'dbo.Users.Email')
--   select $(SchemaName).unique_constraint_exists(N'UQ_Users_Email')
--   select $(SchemaName).unique_constraint_exists(N'dbo.Users(Email, TenantId desc)')
--
-- Depends on:
--      $(SchemaName).is_empty
--      $(SchemaName).parse_table_name
--      $(SchemaName).parse_object_name
--      $(SchemaName).parse_column_names
-- =============================================
create or alter function $(SchemaName).unique_constraint_exists
(
    @name nvarchar(4000)
)
returns bit
as
begin
    if $(SchemaName).is_empty(@name) = 1
        return 0;

    declare @result bit
    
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
    where [object_id] is not null

    if exists (select 1 from @info)
    begin
        if exists (select 1 from @info where [db] <> db_name())
            return 0;

        set @result = case
            when exists
            (
                select 1
                from            sys.key_constraints kc
                    inner join  sys.index_columns   ic on ic.object_id = kc.parent_object_id and ic.index_id = kc.unique_index_id
                    inner join  sys.schemas         s  on kc.schema_id = s.schema_id
                    inner join  @info               i  on s.name = i.[schema] and kc.[object_id] = i.[object_id]
                where kc.type = 'uq' and ic.is_included_column = 0
            ) then 1
            else 0
            end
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
                return 0;

            set @result = case
                when exists
                (
                    select 1
                    from            sys.key_constraints kc
                        inner join  sys.index_columns   ic on ic.object_id = kc.parent_object_id and ic.index_id = kc.unique_index_id
                        inner join  sys.tables          t  on kc.parent_object_id = t.object_id
                        inner join  sys.schemas         s  on t.schema_id = s.schema_id
                        inner join  @info               i  on s.name = i.[schema] and kc.[parent_object_id] = i.[object_id]
                    where kc.type = 'uq' and ic.is_included_column = 0
                ) then 1
                else 0
                end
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
                return 0;

            if exists (select 1 from @columns where [db] <> db_name())
                return 0;
            
            set @result = case
                when
                (
                    select count(ic.column_id)
                    from            sys.key_constraints kc
                        inner join  sys.index_columns   ic on ic.object_id = kc.parent_object_id and ic.index_id = kc.unique_index_id
                        inner join  sys.columns         c1 on kc.parent_object_id = c1.object_id and ic.column_id = c1.column_id
                        inner join  @columns            c2 on ic.[object_id] = c2.[object_id]
                                                            and c1.name = c2.[column]
                                                            and ic.[key_ordinal] = c2.[ord]
                                                            and ic.is_descending_key =
                                                                case when isnull(c2.[sort], 'asc') = 'desc' then 1 else 0 end
                    where kc.type = 'uq' and isnull(c2.[sort_valid], 1) = 1 and ic.is_included_column = 0
                ) = (select count(*) from @columns) then 1
                else 0
                end
        end
    end

    return @result;
end
go

create or alter function $(SchemaName).uc_exists
(
    @name $(SchemaName).object_name
)
returns bit
as
begin
    return $(SchemaName).unique_constraint_exists(@name);
end
go