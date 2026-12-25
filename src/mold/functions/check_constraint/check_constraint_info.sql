-- =============================================
-- $(SchemaName).check_constraint_info
-- =============================================
-- Returns check constraint information as a table
--  if given table has a CHECK CONSTRAINT matching given,
--  column/table/constraint name, otherwise returns nothing (no rows).
--
--  Input
--   name              type                       desc
-- ========== ========================= ============================
--   @name    $(SchemaName).object_name column/table/constraint name
--
-- Notes:
--  - Current database only.
--  - Temp tables not supported.
--  - Check is done against rows in sys.check_constraints.
--  - @name is ...
--      - a column name (together with its table), e.g. Users.Age
--      - a table name
--      - a check-constraint name.
--
-- Filters:
--   @name
--      - column name      -> 1 if at least one check constraint found on the given column.
--      - table name       -> 1 if at least one check constraint found on the given table.
--      - constraint name  -> 1 if a check constraint matching given name is found.
--
-- Examples:
--   select * from $(SchemaName).check_constraint_info(N'dbo.Users.Age')
--   select * from $(SchemaName).check_constraint_info(N'dbo.Users')
--   select * from $(SchemaName).check_constraint_info(N'CK_Users_Age')
--
-- Depends on:
--      $(SchemaName).parse_constraint_name
-- =============================================
create or alter function $(SchemaName).check_constraint_info
(
    @name      $(SchemaName).object_name
)
returns @result table
(
    constraint_name         sysname                     null,
    constraint_object_id    int                         null,
    parent_object_id        int                         null,
    parent_object           $(SchemaName).object_name   null,

    parent_column_id        int                         null,
    parent_column           sysname                     null,
    [definition]            nvarchar(max)               null,

    create_date             datetime                    null,
    modify_date             datetime                    null,
    ms_shipped              bit                         null,
    disabled                bit                         null,
    not_for_replication     bit                         null,
    not_trusted             bit                         null,
    published               bit                         null,
    schema_published        bit                         null,
    system_named            bit                         null,
    uses_database_collation bit                         null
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
    from $(SchemaName).parse_constraint_name(@name, 'C')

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
        disabled                ,
        not_for_replication     ,
        not_trusted             ,
        published               ,
        schema_published        ,
        system_named            ,
        uses_database_collation
    )
    select
        cc.name                     as constraint_name      ,
        cc.object_id                as constraint_object_id ,

        cc.parent_object_id                                 ,
        quotename(object_schema_name(cc.parent_object_id))
            + '.' +
        quotename(object_name(cc.parent_object_id))         ,
        cc.parent_column_id                                 ,
        col_name(cc.parent_object_id, cc.parent_column_id)  ,
        cc.[definition]                                     ,

        cc.create_date                                      ,
        cc.modify_date                                      ,

        cc.is_ms_shipped           as ms_shipped            ,
        cc.is_disabled             as disabled              ,
        cc.is_not_for_replication  as not_for_replication   ,
        cc.is_not_trusted          as not_trusted           ,
        cc.is_published            as published             ,
        cc.is_schema_published     as schema_published      ,
        cc.is_system_named         as system_named          ,
        cc.uses_database_collation
    from            sys.check_constraints   cc
    where 1 = 1
        and (cc.object_id = @object_id or cc.parent_object_id = @parent_object_id)
        and (
                @column is null
                or cc.parent_column_id = columnproperty(@parent_object_id, @column, 'columnid')
                or (cc.parent_column_id = 0
                    and $(SchemaName)._normalize_check_constraint(cc.definition) like N'%' + lower(@column) + N'%')
            )

    return;
end
go

create or alter function $(SchemaName).cc_info
(
    @name $(SchemaName).object_name
)
returns table
as
    return (select * from $(SchemaName).check_constraint_info(@name));
go