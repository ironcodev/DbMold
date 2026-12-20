-- =============================================
-- $(SchemaName).unique_constraint_equals
-- =============================================
-- Returns 1 if the two given unique constraint definitions are equal,
-- 0 otherwise. A definition is an ordered, comma-separated list of
-- key columns, each optionally followed by ASC/DESC.
--
--   Input
--      name                type            desc
-- ===================== =============== ==================
--      @uc_definition_a  nvarchar(max)  definition 1
--      @uc_definition_b  nvarchar(max)  definition 2
--
--  Output: bit
--
-- Examples:
--   $(SchemaName).unique_constraint_equals(N'a, b', '[a] ASC, [b]') ==> returns 1
--   $(SchemaName).unique_constraint_equals(N'a, b', 'b, a')         ==> returns 0
--   $(SchemaName).unique_constraint_equals(N'a DESC', 'a desc')     ==> returns 1
--
-- Depends on:
--      $(SchemaName)._normalize_unique_constraint_for_compare
--
-- Alternate name: $(SchemaName).uc_equals
-- =============================================
create or alter function $(SchemaName).unique_constraint_equals
(
    @uc_definition_a nvarchar(max),
    @uc_definition_b nvarchar(max)
)
returns bit
as
begin
    if @uc_definition_a is null or @uc_definition_b is null
        return case when @uc_definition_a is null and @uc_definition_b is null then 1 else 0 end;

    declare @na nvarchar(max) = $(SchemaName)._normalize_unique_constraint_for_compare(@uc_definition_a);
    declare @nb nvarchar(max) = $(SchemaName)._normalize_unique_constraint_for_compare(@uc_definition_b);

    return case when @na = @nb collate Latin1_General_BIN2 then 1 else 0 end;
end
go

create or alter function $(SchemaName).uc_equals
(
    @uc_definition_a nvarchar(max),
    @uc_definition_b nvarchar(max)
)
returns bit
as
begin
    return $(SchemaName).unique_constraint_equals(@uc_definition_a, @uc_definition_b);
end
go