-- =============================================
-- $(SchemaName).primary_key_info
-- =============================================
-- Returns information about the primary key by its name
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
--      $(SchemaName).table_primary_key
--      $(SchemaName).get_table_by_primary_key
-- =============================================
create or alter function $(SchemaName).primary_key_info
(
    @pk_name sysname
)
returns table
as
    return
    (
        select * from
        $(SchemaName).table_primary_key
        (
            isnull
            (
                $(SchemaName).get_table_by_key_constraint(@pk_name, 'PK'),
                (select quoted_table from $(SchemaName).parse_table_name(@pk_name))
            )
        )
    );
go

create or alter function $(SchemaName).pk_info
(
    @pk_name $(SchemaName).object_name
)
returns table
as
    return (select * from $(SchemaName).primary_key_info(@pk_name));
go