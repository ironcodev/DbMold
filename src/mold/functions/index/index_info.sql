-- =============================================
-- $(SchemaName).index_info
-- =============================================
-- Returns detailed information for the indexes of a table, one row per index.
--
-- Input format for @name (single parameter):
--   The argument is first interpreted as an index name via
--   $(SchemaName).parse_object_name. If that resolves to an index object,
--   information for that index is returned.
--
--   Otherwise, the argument is interpreted as a table (or table + column list)
--   via $(SchemaName).parse_column_names:
--     'Table'                          -> dbo.Table, all indexes
--     'Schema.Table'                   -> Schema.Table, all indexes
--     'Db.Schema.Table'                -> Db.Schema.Table, all indexes
--     '[sales].[My.Table]'             -> sales.[My.Table], all indexes
--     'Table(Col1, Col2)'              -> indexes whose key columns match
--     'Table(Col1 ASC, [Col2] DESC)'   -> indexes whose key columns match
--     'Schema.Table(Col1, Col2)'       -> indexes whose key columns match
--     'Db.Schema.Table(Col1, Col2)'    -> indexes whose key columns match
--
--   When a column list is supplied, only indexes whose key columns match
--   (in order) are returned.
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
--   - optimize_for_sequential_key is only emitted when the server is
--     SQL Server 2019+; otherwise 0 is returned. This requires the function
--     body to be built via dynamic SQL (dynamic SQL is not allowed inside a
--     UDF body, hence the exec wrapper).
--
-- Depends on:
--      $(SchemaName).parse_column_names
--      $(SchemaName)._is_minimum_supported_server
-- =============================================
declare @_index_info_query nvarchar(max)

set @_index_info_query = N'create or alter function $(SchemaName).index_info
(
    @table nvarchar(4000),
    @name nvarchar(4000)
)
returns table
as
    return
    (
        with
        as_index as
        (
            select
                [object_id]     = i.object_id,
                [db]            = db_name(),
                [schema]        = s.name,
                [index_name]    = i.name
            from sys.indexes i
            inner join sys.objects o on o.object_id = i.object_id and o.type = N''U''
            inner join sys.schemas s on s.schema_id = o.schema_id
            where $(SchemaName).is_empty(@name) = 0
              and i.name = @name
              and i.index_id > 0
              and i.is_hypothetical = 0
        ),
        as_table as
        (
            select
                p.[object_id],
                p.[db],
                p.[schema],
                p.[table],
                spec.key_columns
            from
            (
                select top (1)
                    pcl.[object_id],
                    pcl.[db],
                    pcl.[schema],
                    pcl.[table]
                from $(SchemaName).parse_column_names(@table) pcl
                where pcl.[object_id] is not null
                union all
                select
                    pt.[object_id],
                    pt.[db],
                    pt.[schema],
                    pt.[table]
                from $(SchemaName).parse_table_name(@table) pt
                where pt.[object_id] is not null
                  and not exists (select 1 from $(SchemaName).parse_column_names(@table) pcl
                                  where pcl.[object_id] is not null)
            ) p
            outer apply
            (
                select key_columns = string_agg(
                        quotename(pcl.[column])
                        + case when pcl.sort_valid = 1 and lower(pcl.[sort]) = N''desc'' then N'' DESC'' else N'''' end,
                        N'', '') within group (order by pcl.[ord])
                from $(SchemaName).parse_column_names(@table) pcl
                where pcl.[object_id] = p.[object_id]
            ) spec
            where not exists (select 1 from as_index)
        ),
        target as
        (
            select
                t.[object_id],
                t.[db],
                t.[schema],
                t.[table],
                t.[index_name],
                t.[key_columns]
            from
            (
                select
                    [object_id]     = a.[object_id],
                    [db]            = a.[db],
                    [schema]        = a.[schema],
                    [table]         = null,
                    [index_name]    = a.[index_name],
                    [key_columns]   = null
                from as_index a
                union all
                select
                    [object_id]     = b.[object_id],
                    [db]            = b.[db],
                    [schema]        = b.[schema],
                    [table]         = b.[table],
                    [index_name]    = null,
                    [key_columns]   = b.[key_columns]
                from as_table b
            ) t
        )'
set @_index_info_query = @_index_info_query + N'
        select
            [object_id]                     = t.[object_id],
            [db]                            = t.[db],
            [schema_name]                   = t.[schema],
            [table_name]                    = isnull(t.[table], i_tbl.name),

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
        from            target          t
            inner join  sys.indexes     i   on i.object_id = t.[object_id]
            inner join  sys.objects     i_tbl on i_tbl.object_id = t.[object_id]
                                                and i_tbl.type = N''U''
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
        where i.index_id > 0
        and i.is_hypothetical = 0
        and (t.[index_name] is null or i.name = t.[index_name])
        and (t.[key_columns] is null or lower(kc.key_columns) = lower(t.[key_columns]))
    );'

exec(@_index_info_query);

go

create or alter function $(SchemaName).ix_info
(
    @table nvarchar(4000),
    @name nvarchar(4000)
)
returns table
as
    return (select * from $(SchemaName).index_info(@table, @name));
go