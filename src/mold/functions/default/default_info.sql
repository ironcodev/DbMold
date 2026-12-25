-- =============================================
-- $(SchemaName).default_info
-- =============================================
-- Returns default constraint information as a table
--  if given table has a default constraint matching given,
--  column/table/constraint name, otherwise returns nothing (no rows).
--
--  Input
--      name                type                    desc
-- ========== ========================= ====================================
--   @name    $(SchemaName).object_name column/table/default constraint name
--
-- Notes:
--  - Current database only.
--  - Temp tables not supported.
--  - Check is done against rows in sys.default_constraints.
--  - @name is ...
--      - a column name (together with its table), e.g. Users.Age
--      - a table name
--      - a default-constraint name.
--
-- Filters:
--   @name
--      - column name      -> 1 if at least one default constraint found on the given column.
--      - table name       -> 1 if at least one default constraint found on the given table.
--      - constraint name  -> 1 if a default constraint matching given name is found.
--
-- Examples:
--   select * from $(SchemaName).default_info(N'dbo.Users.Age')
--   select * from $(SchemaName).default_info(N'dbo.Users')
--   select * from $(SchemaName).default_info(N'CK_Users_Age')
--
-- Depends on:
--      $(SchemaName).parse_constraint_name
-- =============================================
create or alter function $(SchemaName).default_info
(
    @name $(SchemaName).object_name
)
returns @result table
(
    constraint_name         sysname         null,
    constraint_object_id    int             null,
    parent_object_id        int             null,
    parent_object           $(SchemaName).object_name   null,

    parent_column_id        int             null,
    parent_column           sysname         null,
    [definition]            nvarchar(max)   null,

    create_date             datetime        null,
    modify_date             datetime        null,
    
    ms_shipped              bit             null,
    published               bit             null,
    schema_published        bit             null,
    system_named            bit             null
)
as
begin
    declare
        @object_id          int,
        @parent_object_id   int,
        @column             sysname;

    select top (1)
        @object_id          = [object_id],
        @parent_object_id   = [parent_object_id],
        @column             = [column]
    from $(SchemaName).parse_constraint_name(@name, 'D')

    if @parent_object_id is null and @object_id is null
        return;

    insert into @result
    (
        constraint_name         ,
        constraint_object_id    ,

        parent_object_id        ,
        parent_object           ,
        parent_column_id        ,
        parent_column           ,

        [definition]            ,

        create_date             ,
        modify_date             ,

        ms_shipped              ,
        published               ,
        schema_published        ,
        system_named 
    )
    select
        dc.name                     as constraint_name      ,
        dc.object_id                as constraint_object_id ,

        dc.parent_object_id                                 ,
        quotename(object_schema_name(dc.parent_object_id))
            + '.' +
        quotename(object_name(dc.parent_object_id))         ,
        dc.parent_column_id                                 ,
        col_name(dc.parent_object_id, dc.parent_column_id) ,
        dc.[definition]                                     ,

        dc.create_date                                      ,
        dc.modify_date                                      ,

        dc.is_ms_shipped           as ms_shipped            ,
        dc.is_published            as published             ,
        dc.is_schema_published     as schema_published      ,
        dc.is_system_named         as system_named
    from            sys.default_constraints dc
    where 1 = 1
        and (dc.object_id = @object_id or dc.parent_object_id = @parent_object_id)
        and (
                @column is null
                or dc.parent_column_id = columnproperty(@parent_object_id, @column, 'columnid')
            )

    return;
end
go

create or alter function $(SchemaName).def_info
(
    @name $(SchemaName).object_name
)
returns table
as
    return (select * from $(SchemaName).default_info(@name));
go