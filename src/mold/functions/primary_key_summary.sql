-- =============================================
-- $(SchemaName).primary_key_summary
-- =============================================
-- Returns information about the primary key of a table, one row per primary
-- key (0 or 1 row).
--
-- Input formats for @table:
--   'Table'                 -> dbo.Table
--   'Schema.Table'          -> Schema.Table
--   'Db.Schema.Table'       -> Db.Schema.Table
--   '[sales].[My.Table]'    -> sales.[My.Table]
--
-- Returns (one row per primary key):
--   object_id, db, schema_name, table_name,
--   constraint_name, index_id, type, type_desc,
--   is_clustered, is_system_named, is_disabled,
--   key_columns,
--   fill_factor, is_padded, ignore_dup_key,
--   allow_row_locks, allow_page_locks,
--   optimize_for_sequential_key (works in SQL Server 2019+; 0 in SQL Server 2017),
--   no_recompute, data_space_name, data_compression
--
-- Notes:
--   - Only sys.key_constraints rows of type 'PK' participate.
--   - Returns 0 rows when the table is absent, has no primary key, or the
--     table spec is invalid.
--   - key_columns is a quotename'd, comma+space separated list ordered by
--     key_ordinal. Descending key columns carry a trailing ' DESC' marker.
--   - no_recompute comes from sys.stats (statistics_norecompute) on the
--     primary key's backing index.
--   - data_compression is null when the index's partitions disagree, and
--     is the tinyint from sys.partitions otherwise (0 = NONE, 1 = ROW,
--     2 = PAGE).
--   - Catalog metadata is read from the current database only.
--
-- Depends on:
--      $(SchemaName).parse_table_name
--      $(SchemaName)._is_minimum_supported_server
-- =============================================
create or alter function $(SchemaName).primary_key_summary
(
    @table $(SchemaName).object_name
)
returns table
as
    return
    (
        select
            [object_id]         = u.[object_id],
            [constraint_name]   = u.[constraint_name],
            [table]				= $(SchemaName).quote_name(u.[db], u.[schema_name], u.[table_name], null),
            [columns]           = u.[key_columns],
            [index_id]          = u.[index_id],
            [type_desc]         = u.[type_desc],
            [disabled]          = u.[is_disabled],
            [fill_factor]       = u.[fill_factor],
            [options] = N'{
    "is_padded":' + case when u.[is_padded] = 1 then 'true' else 'false' end + N',
    "ignore_dup_key":' + case when u.[ignore_dup_key] = 1 then 'true' else 'false' end + N',
    "allow_row_locks":' + case when u.[allow_row_locks] = 1 then 'true' else 'false' end + N',
    "allow_page_locks":' + case when u.[allow_page_locks] = 1 then 'true' else 'false' end + N',
    "optimize_for_sequential_key":' + case when u.[optimize_for_sequential_key] = 1 then 'true' else 'false' end + N',
    "no_recompute":' + case when u.[no_recompute] = 1 then 'true' else 'false' end + N'
}',
            [filegroup]         = u.[data_space_name],
            [compression]       = u.[data_compression]
        from $(SchemaName).primary_key_info(@table) u
    )
go
