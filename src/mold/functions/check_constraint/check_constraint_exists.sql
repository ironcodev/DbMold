/*=============================================
  $(SchemaName).check_constraint_exists
  =============================================

  Returns 1 if the given table has a CHECK CONSTRAINT matching the given
  definition and/or name, otherwise returns 0.

  Input:
    @name        $(SchemaName).object_name   table/column/constraint name
    @definition  nvarchar(max)               check constraint definition (optional)

  Result: bit (1 = exists, 0 = not found).

  Notes:
    - Current database only; temp tables not supported.
    - Check is done against rows in sys.check_constraints.
    - @name may be a column name (with its table), a table name, or a
      check-constraint name.
    - @definition is a CHECK expression string, e.g. 'Age >= 0'. It is
      compared with check_constraint_equals(cc.definition, @definition).
    - A @definition that normalizes to the empty string (blank / whitespace
      only) is treated as "no definition filter".
    - If @definition is provided, a check constraint matching the given
      definition must exist.
    - The comparison is structural, not semantic: expressions that differ
      only in whitespace, identifier quoting, parentheses or letter case
      compare equal, and grouping parentheses are collapsed
      (e.g. 'a and (b or c)' vs '(a and b) or c').

  Filters:
    @name only
      - column name      -> 1 if at least one check constraint found on the column.
      - table name       -> 1 if at least one check constraint found on the table.
      - constraint name  -> 1 if a check constraint matching the name is found.
    @name and @definition -> 1 if a check constraint matching name and definition is found.

  Raises:
    None.

  Examples:
    select $(SchemaName).check_constraint_exists(N'dbo.Users.Age', null)
    select $(SchemaName).check_constraint_exists(N'dbo.Users.Age', N'Age >= 0')
    select $(SchemaName).check_constraint_exists(N'dbo.Users', null)
    select $(SchemaName).check_constraint_exists(N'dbo.Users', N'Age >= 0')
    select $(SchemaName).check_constraint_exists(N'CK_Users_Age', null)
    select $(SchemaName).check_constraint_exists(N'CK_Users_Age', N'Age >= 0')

  Depends on:
    $(SchemaName).is_empty
    $(SchemaName).parse_constraint_name
    $(SchemaName).check_constraint_equals
============================================= */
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

/*=============================================
  $(SchemaName).cc_exists
  =============================================

  Thin wrapper; all behavior and errors are those of
  $(SchemaName).check_constraint_exists.

  Example:
    select $(SchemaName).cc_exists(N'dbo.Users', N'Age >= 0');
============================================= */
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