-- =============================================
-- $(SchemaName).check_constraint_exists
-- =============================================
-- Returns 1 if given table has a CHECK CONSTRAINT matching given definition,
-- and/or column/table/constraint name, otherwise returns 0.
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
--   select $(SchemaName).check_constraint_exists(N'dbo.Users.Age', null)
--   select $(SchemaName).check_constraint_exists(N'dbo.Users.Age', N'Age >= 0')
--   select $(SchemaName).check_constraint_exists(N'dbo.Users', null)
--   select $(SchemaName).check_constraint_exists(N'dbo.Users', N'Age >= 0')
--   select $(SchemaName).check_constraint_exists(N'CK_Users_Age', null)
--   select $(SchemaName).check_constraint_exists(N'CK_Users_Age', N'Age >= 0')
--
-- Depends on:
--      $(SchemaName).is_empty
--      $(SchemaName).parse_constraint_name
--      $(SchemaName).check_constraint_equals
-- =============================================
create or alter function $(SchemaName).check_constraint_exists
(
    @name      $(SchemaName).object_name,
    @definition nvarchar(max) = null
)
returns bit
as
begin
    declare
        @object_id          int,
        @parent_object_id   int,
        @column             sysname,
        @has_definition     bit,
        @result             bit;

    select top (1)
        @object_id          = [object_id],
        @parent_object_id   = [parent_object_id],
        @column             = [column]
    from $(SchemaName).parse_constraint_name(@name, 'C')

    if @parent_object_id is null and @object_id is null
        return 0;

    set @has_definition = case when $(SchemaName).is_empty(@definition) = 1 then 0 else 1 end

    set @result = case
        when exists
        (
            select 1
            from            sys.check_constraints   cc
                inner join  sys.columns             c on cc.parent_object_id = c.object_id and cc.parent_column_id = c.column_id
            where 1 = 1
                and (cc.object_id = @object_id or cc.parent_object_id = @parent_object_id)
                and (c.name = @column or @column is null)
                and
                (
                    @has_definition = 0
                    or
                    $(SchemaName).check_constraint_equals(cc.definition, @definition) = 1
                )
        )
            then 1
        else 0
    end;

    return @result;
end
go

create or alter function $(SchemaName).cc_exists
(
    @name      $(SchemaName).object_name,
    @definition nvarchar(max) = null
)
returns bit
as
begin
    return $(SchemaName).check_constraint_exists(@name, @definition);
end
go