-- =============================================
-- $(SchemaName).default_info
-- =============================================
-- Returns table
--
--  Input
--      name                type                    desc
-- ===================== ========================= ============================
--      @column          $(SchemaName).object_name   column name
--
-- Notes:
--
-- Filters:
--   @definition only  -> if any check constraint on the table has a definition
--                        equal to the given definition.
--   @name only        -> if a check constraint with that name exists.
--   both              -> if a single check constraint matches BOTH definition and name.
--   neither           -> returns empty row.
--
-- Examples:
--   select * from $(SchemaName).check_constraint_info(N'dbo.Users', null, N'CK_Users_Age')
--   select * from $(SchemaName).check_constraint_info(N'dbo.Users', N'Age >= 0', null)
--   select * from $(SchemaName).check_constraint_info(N'sales.Products', N'Price > 0', N'CK_Products_Price')
--   select * from $(SchemaName).check_constraint_info(N'dbo.Users', null, null)
--
-- Notes:
--  - Current database only.
--  - Temp tables (#t) not supported.
--  - The comparison is structural, not semantic: expressions that differ
--     only in whitespace, identifier quoting, parentheses or letter case
--     compare equal, and grouping parentheses are collapsed (e.g.
--     'a and (b or c)' vs '(a and b) or c'). See
--   - Check is done against rows in sys.check_constraints.
--
-- Depends on:
--      $(SchemaName).is_empty
--      $(SchemaName).parse_table_name
--      $(SchemaName).check_constraint_equals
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

    parent_column_id        int             null,
    parent_column           sysname         null,
    [definition]            nvarchar(max)   null,

    create_date             datetime        null,
    modify_date             datetime        null,
    ms_shipped              bit             null,
    disabled                bit             null,
    not_for_replication     bit             null,
    not_trusted             bit             null,
    published               bit             null,
    schema_published        bit             null,
    system_named            bit             null,
    uses_database_collation bit             null
)
as
begin
    declare @constraint_object_id int
    declare @table $(SchemaName).object_name

    select @constraint_object_id = object_id from $(SchemaName).parse_object_name(@name, 'D')

    if @constraint_object_id is not null
        select
            @table = quotename(schema_name(o.schema_id)) + '.' + quotename(o.name)
        from			sys.default_constraints d
            inner join	sys.objects				o	on d.parent_object_id = o.object_id
        where d.object_id = @constraint_object_id
    else
        set @table = @name

    insert into @result
    (
        constraint_name         ,
        constraint_object_id    ,

        parent_object_id        ,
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
        constraint_name         ,
        constraint_object_id    ,

        parent_object_id        ,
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
    from $(SchemaName).column_constraints(@table, 'D')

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