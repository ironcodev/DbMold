-- =============================================
-- $(SchemaName).unique_constraint_exists
-- =============================================
-- Returns 1 if given table has a UNIQUE CONSTRAINT matching given definition,
-- and/or column/table/constraint name, otherwise returns 0.
--
--  Input
--      name                type                    desc
-- ===================== ========================= ============================
--      @name          $(SchemaName).object_name   column/table/constraint name
--                                                  (may also be 'Table(col1, col2)')
--      @definition     nvarchar(max)              key-column list (optional)
--
-- Notes:
--  - Current database only.
--  - Temp tables not supported.
--  - Check is done against sys.unique_constraints joined to the backing
--    unique index (sys.indexes.is_unique_constraint = 1) and its key columns.
--  - @name is ...
--      - a column name (together with its table), e.g. Users.Email
--      - a table name
--      - a unique-constraint name.
--      - a column list, e.g. 'dbo.Users(Email, TenantId)'
--  - @definition is a comma-separated key-column list, e.g. 'Email' or
--    'a ASC, b DESC'. Compared with unique_constraint_equals.
--  - A @definition that normalizes to the empty string is treated as
--    "no definition filter".
--  - Comparison is structural: quoting, whitespace and letter case are
--    ignored; column ORDER and sort direction are significant.
--
-- Filters:
--   @name only
--      - column name      -> 1 if at least one unique constraint on that column.
--      - table name       -> 1 if at least one unique constraint on that table.
--      - constraint name  -> 1 if a unique constraint with that name.
--   @name and @definition -> 1 if a unique constraint matching both.
--
-- Examples:
--   select $(SchemaName).unique_constraint_exists(N'dbo.Users.Email', null)
--   select $(SchemaName).unique_constraint_exists(N'dbo.Users.Email', N'Email')
--   select $(SchemaName).unique_constraint_exists(N'dbo.Users', N'Email ASC')
--   select $(SchemaName).unique_constraint_exists(N'dbo.Users(Email, TenantId)', null)
--   select $(SchemaName).unique_constraint_exists(N'UQ_Users_Email', null)
--
-- Depends on:
--      $(SchemaName).is_empty
--      $(SchemaName).parse_object_name
--      $(SchemaName).parse_column_list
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

    if exists (select 1 from @info)
    begin
        if exists (select 1 from @info where [db] <> db_name())
            return 0;

        set @result = case
            when exists
            (
                select 1
                from            sys.key_constraints kc
                    inner join  sys.schemas         s  on kc.schema_id = s.schema_id
                    inner join  @info               i  on s.name = i.[schema] and kc.[object_id] = i.[object_id]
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
        from $(SchemaName).parse_column_list(@name)

        if not exists (select 1 from @columns where [object_id] is not null)
            return 0;

        if exists (select 1 from @columns where [db] <> db_name())
            return 0;
        
        set @result = case
            when
            (
                select count(ic.*)
                from            sys.key_constraints kc
                    inner join  sys.index_columns   ic on ic.object_id = kc.parent_object_id and ic.index_id = kc.unique_index_id
                    inner join  sys.columns         c1 on kc.parent_object_id = c1.object_id and ic.column_id = c1.column_id
                    inner join  @columns            c2 on ic.[object_id] = c2.[object_id]
                                                        and c1.name = c2.[column]
                                                        and ic.[key_ordinal] = c2.[ord]
                                                        and ic.is_descending_key =
                                                            case when c2.[sort] = 'desc' then 1 else 0 end
                where kc.type = 'uq' and c2.[sort_valid] = 1 and ic.is_included_column = 0
            ) = (select count(*) from @columns) then 1
            else 0
            end
    end

    return @result;
end
go

create or alter function $(SchemaName).uc_exists
(
    @name       $(SchemaName).object_name,
    @definition nvarchar(max) = null
)
returns bit
as
begin
    return $(SchemaName).unique_constraint_exists(@name, @definition);
end
go