-- =============================================
-- $(SchemaName).column_default
-- =============================================
-- Returns the default-constraint definition for a column, or NULL if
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
-- Temp tables are NOT supported.
--
-- Dependens on:
--      $(SchemaName).column_info
-- =============================================
CREATE OR ALTER FUNCTION $(SchemaName).column_default
(
    @column $(SchemaName).object_name
)
RETURNS nvarchar(max)
AS
BEGIN
    DECLARE @object_id  int
    DECLARE @default_value nvarchar(max)

    SELECT
        @object_id = [object_id],
        @default_value = [default_value]
    FROM $(SchemaName).column_info(@column);

    IF @object_id IS NULL
        RETURN NULL;

    RETURN @default_value;
END;
GO