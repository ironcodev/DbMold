-- =============================================
-- $(SchemaName).index_exists
-- =============================================
-- Returns 1 if the table has an index matching the given filters, 0
-- otherwise.
--
-- @table accepts the same forms as index_info/table_exists:
--   'Table', 'Schema.Table', 'Db.Schema.Table', '[sales].[My.Table]'.
--
-- @columns (optional) is a JSON array of key columns, e.g. N'["Code"]'.
-- @index_name (optional) is an index name.
--
--   - @columns only   -> 1 if any index has those key columns.
--   - @index_name only-> 1 if an index with that name exists.
--   - both            -> 1 if an index matches BOTH filters.
--   - neither         -> 1 if the table has at least one index.
--
-- Constraint-backed indexes (primary key / unique constraint) are also
-- reported; query index_info directly to distinguish them.
--
-- Depends on:
--      $(SchemaName).is_empty
--      $(SchemaName).index_info
-- =============================================
create or alter function $(SchemaName).index_exists
(
    @table      $(SchemaName).object_name,
    @columns    nvarchar(max) = null,
    @index_name sysname = null
)
returns bit
as
begin
    if $(SchemaName).is_empty(@table) = 1
        return 0;

    return case
        when exists (select 1 from $(SchemaName).index_info(@table, @columns, @index_name))
            then 1
        else 0
    end;
end;
go
