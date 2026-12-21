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
    @name  nvarchar(4000)
)
returns table
as
    return
    (
        with
        -- @name parsed as an object name (may carry db / schema segments).
        name_obj as
        (
            select
                pon.[object_id],
                pon.[db],
                pon.[schema],
                pon.[name]
            from $(SchemaName).parse_object_name(@name, null) pon
            where $(SchemaName).is_empty(@name) = 0
        ),
        -- @table parsed either as table(+columns) or as a bare table name.
        table_cols as
        (
            select
                pcl.[object_id],
                pcl.[db],
                pcl.[schema],
                pcl.[table],
                pcl.[column],
                pcl.[ord],
                pcl.[sort],
                pcl.[sort_valid]
            from $(SchemaName).parse_column_names(@table) pcl
            where pcl.[object_id] is not null
        ),
        table_obj as
        (
            select top (1)
                t.[object_id],
                t.[db],
                t.[schema],
                t.[table]
            from
            (
                select
                    tc.[object_id], tc.[db], tc.[schema], tc.[table]
                from table_cols tc
                group by tc.[object_id], tc.[db], tc.[schema], tc.[table]
                union all
                select
                    pt.[object_id], pt.[db], pt.[schema], pt.[table]
                from $(SchemaName).parse_table_name(@table) pt
                where pt.[object_id] is not null
                  and not exists (select 1 from table_cols)
            ) t
        ),
        -- Column spec from @table, only meaningful when columns were actually supplied.
                -- Column spec from @table, only meaningful when columns were actually supplied.
        table_spec as
        (
            select
                key_columns = string_agg(
                    quotename(
                        case
                            when len(tc.[column]) >= 2
                             and left(tc.[column], 1) = N''[''
                             and right(tc.[column], 1) = N'']''
                                then substring(tc.[column], 2, len(tc.[column]) - 2)
                            else tc.[column]
                        end
                    )
                    + case
                        when tc.sort_valid = 1 and lower(tc.[sort]) = N''desc'' then N'' DESC''
                        else N''''
                      end,
                    N'', '') within group (order by tc.[ord])
            from table_cols tc
            where tc.[object_id] = (select [object_id] from table_obj)
              and tc.[column] is not null
        ),
        -- Candidate index objects.
        cand as
        (
            select
                i.[object_id],
                i.index_id,
                i.name,
                o.schema_id,
                s.name as schema_name
            from sys.indexes i
            inner join sys.objects o on o.[object_id] = i.[object_id] and o.type = N''U''
            inner join sys.schemas s on s.schema_id = o.schema_id
            where i.index_id > 0
              and i.is_hypothetical = 0
        ),
        -- Apply @table constraint.
        after_table as
        (
            select c.*
            from cand c
            where $(SchemaName).is_empty(@table) = 1
               or exists (
                    select 1
                    from table_obj tob
                    where tob.[object_id] = c.[object_id]
               )
        ),
        -- Apply @name constraint (object-level when parse_object_name resolved it,
        -- otherwise by name; db/schema segments narrow further when present).
        after_name as
        (
            select c.*
            from after_table c
            where $(SchemaName).is_empty(@name) = 1
               or exists (
                    select 1
                    from name_obj n
                    where (
                            -- name match (always required)
                            c.name = n.[name]
                            -- if object_id resolved (e.g. an index), require it
                            and (n.[object_id] is null or n.[object_id] = c.[object_id])
                            -- schema segment, when provided
                            and (n.[schema] is null or n.[schema] = c.schema_name)
                            -- db segment, when provided
                            and (n.[db] is null or n.[db] = db_name())
                          )
               )
        ),
        -- Apply column-spec constraint (only when columns were actually supplied).
        after_cols as
        (
            select c.*
            from after_name c
            where not exists (select 1 from table_spec where key_columns is not null)
               or exists (
                    select 1
                    from
                    (
                        select key_columns = string_agg(
                                quotename(col.name)
                                + case when ic.is_descending_key = 1 then N'' DESC'' else N'''' end,
                                N'', '') within group (order by ic.key_ordinal)
                        from sys.index_columns ic
                        inner join sys.columns col
                            on col.[object_id] = ic.[object_id]
                           and col.column_id   = ic.column_id
                        where ic.[object_id] = c.[object_id]
                          and ic.index_id    = c.index_id
                          and ic.is_included_column = 0
                          and ic.key_ordinal > 0
                    ) kc
                    where lower(kc.key_columns) = lower((select key_columns from table_spec))
               )
        ),
        target as
        (
            select [object_id], index_id from after_cols
        )'
set @_index_info_query = @_index_info_query + N'
        select
            [object_id]                     = i.[object_id],
            [db]                            = db_name(),
            [schema_name]                   = s.name,
            [table_name]                    = o.name,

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
            [include_columns]               = inc.include_columns
        from            target          t
            inner join  sys.indexes     i      on i.[object_id] = t.[object_id]
                                              and i.index_id = t.index_id
            inner join  sys.objects     o      on o.[object_id] = i.[object_id]
                                              and o.type = N''U''
            inner join  sys.schemas     s      on s.schema_id = o.schema_id
            left join   sys.stats       st     on st.[object_id] = i.[object_id]
                                              and st.stats_id = i.index_id
            left join   sys.data_spaces ds     on ds.data_space_id = i.data_space_id
            outer apply
            (
                select data_compression = max(pd.data_compression)
                from sys.partitions pd
                where pd.[object_id] = i.[object_id]
                  and pd.index_id   = i.index_id
                having count(distinct pd.data_compression) = 1
            ) cmp
            outer apply
            (
                select key_columns = string_agg(
                        quotename(col.name)
                        + case when ic.is_descending_key = 1 then N'' DESC'' else N'''' end,
                        N'', '') within group (order by ic.key_ordinal)
                from            sys.index_columns ic
                    inner join  sys.columns      col
                        on col.[object_id] = ic.[object_id]
                       and col.column_id   = ic.column_id
                where ic.[object_id] = i.[object_id]
                  and ic.index_id    = i.index_id
                  and ic.is_included_column = 0
                  and ic.key_ordinal > 0
            ) kc
            outer apply
            (
                select include_columns = string_agg(quotename(col.name), N'', '')
                                            within group (order by ic.index_column_id)
                from            sys.index_columns ic
                    inner join  sys.columns      col
                        on col.[object_id] = ic.[object_id]
                       and col.column_id   = ic.column_id
                where ic.[object_id] = i.[object_id]
                  and ic.index_id    = i.index_id
                  and ic.is_included_column = 1
            ) inc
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