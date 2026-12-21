-- =============================================
-- $(SchemaName).index_summary
-- =============================================
-- Returns summary information about an index by its name, or by a
-- table and column list.
--
-- Input formats for @name:
--   Index name:
--     'IX_Products_Code'            -> {db_name()}.dbo.IX_Products_Code
--     'Schema.IX_Products_Code'     -> {db_name()}.Schema.IX_Products_Code
--     'Db.Schema.IX_Products_Code'  -> Db.Schema.IX_Products_Code
--     '[sales].[IX.My.Index]'       -> {db_name()}.sales.[IX.My.Index]
--   Table (all indexes):
--     'Table'                       -> dbo.Table
--     'Schema.Table'                -> Schema.Table
--     'Db.Schema.Table'             -> Db.Schema.Table
--   Table + columns:
--     'Table(Col1, Col2)'           -> indexes whose key columns match
--     'Table(Col1 ASC, [Col2] DESC)'-> indexes whose key columns match
--
-- Returns (one row per index):
--   object_id, index_name, table, columns, include_columns, index_id,
--   type_desc, disabled, fill_factor, options, filegroup, compression
--
-- Notes:
--   - Heaps (index_id = 0) and hypothetical indexes are excluded.
--   - columns is a quotename'd, comma+space separated list ordered by
--     key_ordinal. Descending key columns carry a trailing ' DESC' marker.
--   - include_columns is a quotename'd, comma+space separated list ordered
--     by index_column_id; null when the index has no INCLUDE columns.
--   - options is a JSON object of the catalog-visible index options.
--   - compression is null when the index's partitions disagree, and
--     is the tinyint from sys.partitions otherwise (0 = NONE, 1 = ROW,
--     2 = PAGE).
--   - Catalog metadata is read from the current database only.
--
-- Depends on:
--      $(SchemaName).quote_name
--      $(SchemaName).index_info
-- =============================================
create or alter function $(SchemaName).index_summary
(
    @table nvarchar(4000),
    @name nvarchar(4000)
)
returns table
as
    return
    (
        select
            [object_id]         = u.[object_id],
            [index_name]        = u.[index_name],
            [table]             = $(SchemaName).quote_name(u.[db], u.[schema_name], u.[table_name], null),
            [columns]           = u.[key_columns],
            [include_columns]   = u.[include_columns],
            [index_id]          = u.[index_id],
            [type_desc]         = u.[type_desc],
            [disabled]          = u.[is_disabled],
            [fill_factor]       = u.[fill_factor],
            [options] = N'{ ' +
                 ' "unique":'                      + case when u.[is_unique]                     = 1 then 'true' else 'false' end +
                ', "primary_key":'                 + case when u.[is_primary_key]                = 1 then 'true' else 'false' end +
                ', "unique_constraint":'           + case when u.[is_unique_constraint]          = 1 then 'true' else 'false' end +
                ', "padded":'                      + case when u.[is_padded]                     = 1 then 'true' else 'false' end +
                ', "ignore_dup_key":'              + case when u.[ignore_dup_key]                = 1 then 'true' else 'false' end +
                ', "allow_row_locks":'             + case when u.[allow_row_locks]               = 1 then 'true' else 'false' end +
                ', "allow_page_locks":'            + case when u.[allow_page_locks]              = 1 then 'true' else 'false' end +
                ', "optimize_for_sequential_key":' + case when u.[optimize_for_sequential_key]   = 1 then 'true' else 'false' end +
                ', "no_recompute":'                + case when u.[no_recompute]                  = 1 then 'true' else 'false' end +
                ', "has_filter":'                  + case when u.[has_filter]                    = 1 then 'true' else 'false' end +
                ', "filter_definition":'           + isnull(N'"' + replace(replace(u.[filter_definition], N'\', N'\\'), N'"', N'\"') + N'"', N'null') +
            '}',
            [filegroup]         = u.[data_space_name],
            [compression]       = u.[data_compression]
        from $(SchemaName).index_info(@table, @name) u
    )
go

create or alter function $(SchemaName).ix_summary
(
    @table nvarchar(4000),
    @name nvarchar(4000)
)
returns table
as
    return (select * from $(SchemaName).index_summary(@table, @name));
go