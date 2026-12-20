-- =============================================
-- $(SchemaName).default_exists
-- =============================================
-- Returns 1 if given table has a default constraint matching given value,
-- and/or column/table/constraint name, otherwise returns 0.
--
--  Input
--      name                type                    desc
-- ===================== ========================= ============================
--      @name            $(SchemaName).object_name  column/table/constraint name
--      @expected_value  nvarchar(max)              default constraint definition (optional)
--
-- Notes:
--  - Current database only.
--  - Temp tables not supported.
--  - check is done against rows in sys.default_constraints.
--  - @name is ...
--      - a column name (together with its table), e.g. Users.Age
--      - a table name
--      - a default-constraint name.
--  - A @expected_value that normalizes to the empty string (blank / whitespace only)
--    is treated as "no value filter".
--  - If @expected_value is null, only the presence of the default is checked.
--  - If @expected_value is provided, the default definition is normalized
--    (via default_equals) and compared to the normalized expected value.
--
-- Depends on:
--      $(SchemaName).parse_constraint_name
--      $(SchemaName).default_equals
-- =============================================
create or alter function $(SchemaName).default_exists
(
    @name           $(SchemaName).object_name,
    @expected_value nvarchar(max) = null
)
returns bit
as
begin
    declare
        @object_id          int,
        @parent_object_id   int,
        @column             sysname,
        @has_value          bit,
        @result             bit;

    select top (1)
        @object_id          = [object_id],
        @parent_object_id   = [parent_object_id],
        @column             = [column]
    from $(SchemaName).parse_constraint_name(@name, 'D')

    if @parent_object_id is null and @object_id is null
        return 0;

    set @has_value = case when $(SchemaName).is_empty(@expected_value) = 1 then 0 else 1 end

    set @result = case
        when exists
        (
            select 1
            from            sys.default_constraints   d
                inner join  sys.columns             c on d.parent_object_id = c.object_id and d.parent_column_id = c.column_id
            where 1 = 1
                and (d.object_id = @object_id or d.parent_object_id = @parent_object_id)
                and (c.name = @column or @column is null)
                and
                (
                    @has_value = 0
                    or
                    $(SchemaName).default_equals(d.[definition], @expected_value) = 1
                )
        )
            then 1
        else 0
    end;

    return @result
end;
go

create or alter function $(SchemaName).def_exists
(
    @name           $(SchemaName).object_name,
    @expected_value nvarchar(max) = null
)
returns bit
as
begin
    return $(SchemaName).default_exists(@name, @expected_value);
end
go