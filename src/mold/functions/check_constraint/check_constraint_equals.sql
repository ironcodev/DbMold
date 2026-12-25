/*=============================================
  $(SchemaName).check_constraint_equals
  =============================================

  Returns 1 if the two given check constraint definitions are equal,
  0 otherwise.

  Input:
    @cc_definition_a  nvarchar(max)  definition 1
    @cc_definition_b  nvarchar(max)  definition 2

  Result: bit (1 = equal, 0 = not equal).

  Notes:
    - Both definitions are normalized via
      $(SchemaName)._normalize_check_constraint_for_compare before comparison.
    - Comparison is case-sensitive (Latin1_General_BIN2).
    - Two NULL definitions are equal (returns 1); one NULL and one non-NULL
      returns 0.

  Raises:
    None.

  Examples:
    $(SchemaName).check_constraint_equals(N'Price > 0', '[Price] > (0)') ==> returns 1
    $(SchemaName).check_constraint_equals(N'Price > 0', 'Price >= 0') ==> returns 0

  Depends on:
    $(SchemaName)._normalize_check_constraint_for_compare
============================================= */
create or alter function $(SchemaName).check_constraint_equals
(
    @cc_definition_a nvarchar(max),
    @cc_definition_b nvarchar(max)
)
returns bit
as
begin
    if @cc_definition_a is null or @cc_definition_b is null
        return case when @cc_definition_a is null and @cc_definition_b is null then 1 else 0 end;

    declare @na nvarchar(max) = $(SchemaName)._normalize_check_constraint_for_compare(@cc_definition_a);
    declare @nb nvarchar(max) = $(SchemaName)._normalize_check_constraint_for_compare(@cc_definition_b);

    return case when @na = @nb collate Latin1_General_BIN2 then 1 else 0 end;
end
go

/*=============================================
  $(SchemaName).cc_equals
  =============================================

  Thin wrapper; all behavior and errors are those of
  $(SchemaName).check_constraint_equals.

  Example:
    $(SchemaName).cc_equals(N'Price > 0', '[Price] > (0)') ==> returns 1
============================================= */
create or alter function $(SchemaName).cc_equals
(
    @cc_definition_a nvarchar(max),
    @cc_definition_b nvarchar(max)
)
returns bit
as
begin
    return $(SchemaName).check_constraint_equals(@cc_definition_a, @cc_definition_b);
end
go