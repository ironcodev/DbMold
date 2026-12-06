-- =============================================
-- $(SchemaName).index_info
-- =============================================
-- Returns detailed information for the indexes of a table, one row per index.
--
-- Input formats for @table:
--   'Table'                 -> dbo.Table
--   'Schema.Table'          -> Schema.Table
--   'Db.Schema.Table'       -> Db.Schema.Table
--   '[sales].[My.Table]'    -> sales.[My.Table]
--
-- @columns (optional) is a JSON array of key columns. Each entry is a plain
-- name (ascending) or an object {"name": ..., "sort": "asc"|"desc"}, e.g.
-- N'["Code", {"name":"Price","sort":"desc"}]'. When supplied, only indexes
-- whose key columns match (in order) are returned.
--
-- @index_name (optional) is an index name. When supplied, only that index is
-- returned.
--
-- When both @columns and @index_name are supplied, both filters apply. When
-- neither is supplied, every index of the table is returned.
--
-- Returns (one row per index):
--   object_id, db, schema_name, table_name,
--   index_id, index_name, type, type_desc,
--   is_unique, is_primary_key, is_unique_constraint, is_disabled,
--   has_filter, filter_definition,
--   fill_factor, is_padded, ignore_dup_key,
--   allow_row_locks, allow_page_locks, optimize_for_sequential_key (works in SQL Server 2019+),
--   no_recompute, data_space_name, data_compression,
--   key_columns, include_columns
--
-- Notes:
--   - Heaps (index_id = 0) and hypothetical indexes are excluded.
--   - Constraint-backed indexes (primary key / unique constraint) are also
--     reported; use is_primary_key / is_unique_constraint to tell them apart.
--   - key_columns / include_columns are quotename'd, ordered lists.
--     Key columns carry a trailing ' DESC' marker when descending.
--   - data_compression is null when the index's partitions disagree, and
--     is the tinyint from sys.partitions otherwise (0 = NONE, 1 = ROW,
--     2 = PAGE).
--   - no_recompute comes from sys.stats (statistics_norecompute).
--   - Catalog metadata is read from the current database only.
--
-- Depends on:
--      $(SchemaName).parse_table_name
--      $(SchemaName)._index_column_info
-- =============================================
declare @_index_info_query nvarchar(max)

set @_index_info_query = N'create or alter function $(SchemaName).index_info
(
    @table      $(SchemaName).object_name,
    @columns    nvarchar(max) = null,
    @index_name sysname = null
)
returns table
as
    return
    (
        with
        parsed as
        (
            select
                p.[object_id],
                p.[db],
                p.[schema],
                p.[table]
            from $(SchemaName).parse_table_name(@table) p
            where p.[db] = db_name()
            and p.[table] is not null
        ),
        spec as
        (
            select key_columns = string_agg(
                    quotename(ci.[name]) + case when ci.sort_order = N''DESC'' then N'' DESC'' else N'''' end,
                    N'', '') within group (order by convert(int, k.[key]))
            from openjson(@columns) k
            cross apply $(SchemaName)._index_column_info(k.[value]) ci
        )'
set @_index_info_query = @_index_info_query + N'
        select
            [object_id]                     = p.[object_id],
            [db]                            = p.[db],
            [schema_name]                   = p.[schema],
            [table_name]                    = p.[table],

            [index_id]                      = i.index_id,
            [index_name]                    = i.name,
            [type]                          = i.[type],
            [type_desc]                     = i.type_desc,

            [is_unique]                     = i.is_unique,
            [is_primary_key]                = i.is_primary_key,
            [is_unique_constraint]          = i.is_unique_constraint,
            [is_disabled]                   = i.is_disabled,

            [has_filter]                    = i.has_filter,
            [filter_definition]             = i.filter_definition,

            [fill_factor]                   = i.fill_factor,
            [is_padded]                     = i.is_padded,
            [ignore_dup_key]                = i.ignore_dup_key,
            [allow_row_locks]               = i.allow_row_locks,
            [allow_page_locks]              = i.allow_page_locks,
            [optimize_for_sequential_key]   = ' + (case when $(SchemaName)._is_minimum_supported_server() = 1 then N'i.optimize_for_sequential_key' else '0' end) + N',

            [no_recompute]                  = st.no_recompute,
            [data_space_name]               = ds.name,
            [data_compression]              = cmp.data_compression,

            [key_columns]                   = kc.key_columns,
            [include_columns]               = inc.include_columns'
set @_index_info_query = @_index_info_query + N'
        from            parsed          p
            inner join  sys.indexes     i   on i.object_id = p.[object_id]
            left join   sys.stats       st  on st.object_id = i.object_id
                                                and st.stats_id = i.index_id
            left join   sys.data_spaces ds  on ds.data_space_id = i.data_space_id
            outer apply
            (
                select data_compression = max(pd.data_compression)
                from sys.partitions pd
                where pd.object_id = i.object_id
                and pd.index_id  = i.index_id
                having count(distinct pd.data_compression) = 1
            ) cmp
            outer apply
            (
                select key_columns = string_agg(
                        quotename(c.name)
                        + case when ic.is_descending_key = 1 then N'' DESC'' else N'''' end,
                        N'', '') within group (order by ic.key_ordinal)
                from            sys.index_columns ic
                    inner join  sys.columns      c
                        on c.object_id = ic.object_id
                    and c.column_id = ic.column_id
                where ic.object_id = i.object_id
                and ic.index_id  = i.index_id
                and ic.is_included_column = 0
                and ic.key_ordinal > 0
            ) kc
            outer apply
            (
                select include_columns = string_agg(quotename(c.name), N'', '')
                                            within group (order by ic.index_column_id)
                from            sys.index_columns ic
                    inner join  sys.columns      c
                        on c.object_id = ic.object_id
                    and c.column_id = ic.column_id
                where ic.object_id = i.object_id
                and ic.index_id  = i.index_id
                and ic.is_included_column = 1
            ) inc
            cross join spec
        where i.index_id > 0
        and i.is_hypothetical = 0
        and (@index_name is null or i.name = @index_name)
        and (@columns is null or lower(kc.key_columns) = lower(spec.key_columns))
    );'

exec(@_index_info_query);

go
