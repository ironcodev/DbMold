-- =============================================
-- $(SchemaName).index_exists
-- =============================================
-- Returns 1 if an index matching the given argument exists, 0 otherwise.
--
-- @name accepts the same forms as index_info:
--   Index name (e.g. 'IX_MyIndex', 'Schema.IX_MyIndex', 'Db.Schema.IX_MyIndex')
--   Table name (e.g. 'Table', 'Schema.Table', 'Db.Schema.Table', '[sales].[My.Table]')
--   Table + column list (e.g. 'Table(Code)', 'Table(Price DESC)',
--                        'Schema.Table(Col1 ASC, [Col2] DESC)')
--
--   - Index name          -> 1 if that index exists.
--   - Table name only     -> 1 if the table has at least one index.
--   - Table + columns     -> 1 if any index has those key columns.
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
    @table nvarchar(4000),
    @name nvarchar(4000)
)
returns bit
as
begin
    if $(SchemaName).is_empty(@table) = 1 and $(SchemaName).is_empty(@name) = 1
        return 0;

    return case
        when exists (select 1 from $(SchemaName).index_info(@table, @name))
            then 1
        else 0
    end;
end;
go

create or alter function $(SchemaName).ix_exists
(
    @table nvarchar(4000),
    @name nvarchar(4000)
)
returns bit
as
begin
    return $(SchemaName).index_exists(@table, @name);
end
go