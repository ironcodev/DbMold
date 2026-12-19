-- =============================================
-- $(SchemaName).default_exists
-- =============================================
-- Returns 1 if the column has a default constraint (optionally matching
-- a specific value), 0 otherwise.
--
-- Accepts a column reference in these forms:
--   'Products.IsShipped'
--   'sales.Products.IsShipped'
--   'db.sales.Products.IsShipped'
--   '[sales].[My.Table].[IsShipped]'
--
-- If @expected_value is null, only the presence of the default is checked.
-- If @expected_value is provided, the default definition is normalized
-- (via default_equals) and compared to the normalized expected value.
--
-- Notes:
--   - does not support temp tables.
--
-- Depends on:
--      $(SchemaName).column_default
--      $(SchemaName).default_equals
-- =============================================
create or alter function $(SchemaName).default_exists
(
    @column         $(SchemaName).object_name,
    @expected_value nvarchar(max) = null
)
returns bit
as
begin
    declare @existing_default nvarchar(max)

    set @existing_default = $(SchemaName).column_default(@column)

    if @existing_default is null
        return 0;

    -- Presence-only check.
    if @expected_value is null
        return 1;

    return $(SchemaName).default_equals(@existing_default, @expected_value);
end;
go

create or alter function $(SchemaName).def_exists
(
    @column           $(SchemaName).object_name,
    @expected_value nvarchar(max) = null
)
returns bit
as
begin
    return $(SchemaName).default_exists(@column, @expected_value);
end
go