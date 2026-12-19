-- =============================================
-- $(SchemaName).check_constraint_info
-- =============================================
-- Returns table
--
--  Input
--      name                type                    desc
-- ===================== ========================= ============================
--      @table          $(SchemaName).object_name   table name
--      @definition     nvarchar(max)               check constraint definition
--      @name           sysname                     constraint name (optional)
--
-- Notes:
--  - @definition is a CHECK expression string, e.g.
--   N'Age >= 0' or N'StartDate <= EndDate'. It is compared with
--   check_constraint_equals(cc.definition, @definition). A @definition that normalizes
--   to the empty string (blank / whitespace only) is treated as
--   "no definition filter".
--  - @name is a check-constraint name. if provided, check constraint must also
--   match @name.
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
create or alter function $(SchemaName).check_constraint_info
(
    @table      $(SchemaName).object_name,
    @definition nvarchar(max) = null,
    @name       sysname = null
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
    if $(SchemaName).is_empty(@table) = 1
        return;

    declare
        @object_id             int,
        @db                    sysname,
        @schema                sysname,
        @table_name            sysname,
        @has_definition        bit = 0;

    declare @table_info table
    (
        [object_id] int,
        [db]        sysname,
        [schema]    sysname,
        [table]     sysname
    );

    insert into @table_info
    (
        [object_id],
        [db],
        [schema],
        [table]
    )
    select
        top (1)
        [object_id],
        [db],
        [schema],
        [table]
    from $(SchemaName).parse_table_name(@table);

    select top (1)
        @object_id  = [object_id],
        @db         = [db],
        @schema     = [schema],
        @table_name = [table]
    from @table_info;

    if @db is null or @schema is null or @table_name is null
        return;

    -- Scalar UDFs cannot use dynamic SQL to inspect another database.
    if @db <> db_name()
        return;

    if @object_id is null
        return;

    -- Blank / whitespace-only input normalizes to the empty string and is
    -- treated as "no definition filter".
    if @definition is not null
    begin
        if isnull(@definition, N'') <> N''
            set @has_definition = 1;
    end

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
        cc.name as constraint_name ,
        cc.object_id as constraint_object_id,
        cc.parent_object_id        ,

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
    where cc.parent_object_id = @object_id
        and (@name is null or cc.name = @name)
        and (@has_definition = 0
            or $(SchemaName).check_constraint_equals(cc.definition, @definition) = 1)

    return;
end
go

create or alter function $(SchemaName).cc_info
(
    @table      $(SchemaName).object_name,
    @definition nvarchar(max) = null,
    @name       sysname = null
)
returns table
as
    return (select * from $(SchemaName).check_constraint_info(@table, @definition, @name));
go