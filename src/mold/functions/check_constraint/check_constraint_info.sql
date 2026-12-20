-- =============================================
-- $(SchemaName).check_constraint_info
-- =============================================
-- Returns check constraint information as a table
--  if given table has a CHECK CONSTRAINT matching given definition,
--  and/or column/table/constraint name, otherwise returns 0.
--
--  Input
--      name                type                    desc
-- ===================== ========================= ============================
--      @name          $(SchemaName).object_name   column/table/constraint name
--      @definition     nvarchar(max)              check constraint definition (optional)
--
-- Notes:
--  - Current database only.
--  - Temp tables not supported.
--  - Check is done against rows in sys.check_constraints.
--  - @name is ...
--      - a column name (together with its table), e.g. Users.Age
--      - a table name
--      - a check-constraint name.
--  - @definition is a CHECK expression string, e.g. 'Age >= 0'. It is
--    compared with check_constraint_equals(cc.definition, @definition).
--  - A @definition that normalizes to the empty string (blank / whitespace only)
--    is treated as "no definition filter".
--  - if @definition is provided a check constraint must exists matching given definiton.
--  - The comparison is structural, not semantic: expressions that differ
--     only in whitespace, identifier quoting, parentheses or letter case
--     compare equal, and grouping parentheses are collapsed
--     (e.g. 'a and (b or c)' vs '(a and b) or c').
--
-- Filters:
--   @name only
--      - column name      -> 1 if at least one check constraint found on the given column.
--      - table name       -> 1 if at least one check constraint found on the given table.
--      - constraint name  -> 1 if a check constraint matching given name is found.
--   @name and @definition -> 1 if a check constraint matching given name and definition is found.
--
-- Examples:
--   select * from $(SchemaName).check_constraint_info(N'dbo.Users.Age', null)
--   select * from $(SchemaName).check_constraint_info(N'dbo.Users.Age', N'Age >= 0')
--   select * from $(SchemaName).check_constraint_info(N'dbo.Users', null)
--   select * from $(SchemaName).check_constraint_info(N'dbo.Users', N'Age >= 0')
--   select * from $(SchemaName).check_constraint_info(N'CK_Users_Age', null)
--   select * from $(SchemaName).check_constraint_info(N'CK_Users_Age', N'Age >= 0')
--
-- Depends on:
--      $(SchemaName).is_empty
--      $(SchemaName).parse_constraint_name
--      $(SchemaName).check_constraint_equals
-- =============================================
create or alter function $(SchemaName).check_constraint_info
(
    @name      $(SchemaName).object_name,
    @definition nvarchar(max) = null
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
        @column             sysname,
        @has_definition     bit;

    select top (1)
        @object_id          = [object_id],
        @parent_object_id   = [parent_object_id],
        @column             = [column]
    from $(SchemaName).parse_constraint_name(@name, 'C')

    if @parent_object_id is null and @object_id is null
        return;

    set @has_definition = case when $(SchemaName).is_empty(@definition) = 1 then 0 else 1 end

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
        cc.name as constraint_name ,
        cc.object_id as constraint_object_id,

        cc.parent_object_id        ,
        quotename(object_schema_name(cc.parent_object_id))
            + '.' +
        quotename(object_name(cc.parent_object_id)),
        cc.parent_column_id        ,
        c.name                     ,
        cc.[definition]            ,

        cc.create_date             ,
        cc.modify_date             ,
        cc.is_ms_shipped           ,
        cc.is_disabled             ,
        cc.is_not_for_replication  ,
        cc.is_not_trusted          ,
        cc.is_published            ,
        cc.is_schema_published     ,
        cc.is_system_named         ,
        cc.uses_database_collation
    from            sys.check_constraints   cc
        inner join  sys.columns             c   on cc.parent_column_id = c.column_id and cc.parent_object_id = c.object_id
    where 1 = 1
        and (cc.object_id = @object_id or cc.parent_object_id = @parent_object_id)
        and (c.name = @column or @column is null)
        and
        (
            @has_definition = 0
            or
            $(SchemaName).check_constraint_equals(cc.definition, @definition) = 1
        )

    return;
end
go

create or alter function $(SchemaName).cc_info
(
    @name      $(SchemaName).object_name,
    @definition nvarchar(max) = null
)
returns table
as
    return (select * from $(SchemaName).check_constraint_info(@name, @definition));
go