-- =============================================
-- $(SchemaName).column_default
-- =============================================
-- Returns the default-constraint definition for a column, or null if
-- the column has no default constraint (or the table/column does not
-- exist).
--
-- The returned value is the normalized default value, i.e., is not
-- enclosed in paranthesis, compared to the definition from sys.default_constraints
-- that is enclosed in paranthesis (e.g. '((0))', '(getdate())', 'N''hello''').
--
-- Input formats:
--   'Products.IsShipped'
--   'sales.Products.IsShipped'
--   'db.sales.Products.IsShipped'
--   '[sales].[My.Table].[IsShipped]'
--
-- Notes:
--   - does not support temp tables.
--
-- Dependens on:
--      $(SchemaName).column_info
-- =============================================
create or alter function $(SchemaName).column_default
(
    @column $(SchemaName).object_name
)
returns nvarchar(max)
as
begin
    declare @object_id  int
    declare @default_value nvarchar(max)

    select
        @object_id = [object_id],
        @default_value = [default_value]
    from $(SchemaName).column_info(@column);

    if @object_id is null
        return null;

    return @default_value;
end;
go