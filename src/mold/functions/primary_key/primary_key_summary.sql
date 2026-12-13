-- =============================================
-- $(SchemaName).primary_key_summary
-- =============================================
-- Returns summary information about the primary key by its name
--
-- Input formats:
--   'PK_Products'            -> {db_name()}.dbo.PK_Products
--   'Schema.PK_Products'     -> {db_name()}.Schema.PK_Products
--   'Db.Schema.PK_Products'  -> {db_name()}.Db.Schema.PK_Products
--   '[keys].[PK.Products]'	  -> {db_name()}.keys.[PK.Products]
--
-- Returns (one row per primary key):
--   object_id, constraint_name, table, columns, index_id,
--   type_desc, disabled, fill_factor, options, filegroup, compression
--
-- Notes:
--   - Only sys.key_constraints rows of type 'PK' participate.
--   - columns is a quotename'd, comma+space separated list ordered by
--     key_ordinal. Descending key columns carry a trailing ' DESC' marker.
--   - no_recompute comes from sys.stats (statistics_norecompute) on the
--     primary key's backing index.
--   - compression is null when the index's partitions disagree, and
--     is the tinyint from sys.partitions otherwise (0 = NONE, 1 = ROW,
--     2 = PAGE).
--   - Catalog metadata is read from the current database only.
--
-- Depends on:
--      $(SchemaName).quote_name
--      $(SchemaName).primary_key_info
-- =============================================
create or alter function $(SchemaName).primary_key_summary
(
    @pk_name $(SchemaName).object_name
)
returns table
as
    return
    (
        select
            [object_id]         = u.[constraint_object_id],
            [constraint_name]   = u.[constraint_name],
            [table]				= $(SchemaName).quote_name(u.[db], u.[schema_name], u.[table_name], null),
            [columns]           = u.[key_columns],
            [index_id]          = u.[index_id],
            [type_desc]         = u.[type_desc],
            [disabled]          = u.[is_disabled],
            [fill_factor]       = u.[fill_factor],
            [options] = N'{ ' +
                '"is_padded":'                   + case when u.[is_padded]                      = 1 then 'true' else 'false' end + N', ' +
                '"ignore_dup_key":'              + case when u.[ignore_dup_key]                 = 1 then 'true' else 'false' end + N', ' +
                '"allow_row_locks":'             + case when u.[allow_row_locks]                = 1 then 'true' else 'false' end + N', ' +
                '"allow_page_locks":'            + case when u.[allow_page_locks]               = 1 then 'true' else 'false' end + N', ' +
                '"optimize_for_sequential_key":' + case when u.[optimize_for_sequential_key]    = 1 then 'true' else 'false' end + N', ' +
                '"no_recompute":'                + case when u.[no_recompute]                   = 1 then 'true' else 'false' end + N' ' +
            '}',
            [filegroup]         = u.[data_space_name],
            [compression]       = u.[data_compression]
        from $(SchemaName).primary_key_info(@pk_name) u
    )
go

create or alter function $(SchemaName).pk_summary
(
    @pk_name $(SchemaName).object_name
)
returns table
as
    return (select * from $(SchemaName).primary_key_summary(@pk_name));
go