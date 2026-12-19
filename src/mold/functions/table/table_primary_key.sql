-- =============================================
-- $(SchemaName).table_primary_key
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
--   constraint_object_id, constraint_name, index_id, type, type_desc,
--   is_clustered, is_system_named, is_disabled,
--   key_columns,
--   fill_factor, is_padded, ignore_dup_key,
--   allow_row_locks, allow_page_locks,
--   optimize_for_sequential_key (works in SQL Server 2019+; 0 in SQL Server 2017),
--   no_recompute, data_space_name, data_compression
--
-- Notes:
--   - Only sys.key_constraints rows of type 'PK' participate.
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
declare @_table_primary_key_query nvarchar(max)

set @_table_primary_key_query = N'create or alter function $(SchemaName).table_primary_key
(
    @table $(SchemaName).object_name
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
            where p.[db] = db_name() and p.[table] is not null
        )'
set @_table_primary_key_query = @_table_primary_key_query + N'
        select
            [object_id]                     = p.[object_id],
            [db]                            = p.[db],
            [schema_name]                   = p.[schema],
            [table_name]                    = p.[table],

            [constraint_object_id]          = kc.object_id,
            [constraint_name]               = kc.name,
            [index_id]                      = i.index_id,
            [type]                          = i.[type],
            [type_desc]                     = i.type_desc,

            [is_clustered]                  = cast(case when i.[type] = 1 then 1 else 0 end as bit),
            [is_system_named]               = kc.is_system_named,
            [is_disabled]                   = i.is_disabled,

            [key_columns]                   = kc_cols.key_columns,

            [fill_factor]                   = i.fill_factor,
            [is_padded]                     = i.is_padded,
            [ignore_dup_key]                = i.ignore_dup_key,
            [allow_row_locks]               = i.allow_row_locks,
            [allow_page_locks]              = i.allow_page_locks,
            [optimize_for_sequential_key]   = ' + (case when $(SchemaName)._is_minimum_supported_server() = 1 then N'i.optimize_for_sequential_key' else 'convert(bit, 0)' end) + N',

            [no_recompute]                  = st.no_recompute,
            [data_space_name]               = ds.name,
            [data_compression]              = cmp.data_compression'
set @_table_primary_key_query = @_table_primary_key_query + N'
        from            parsed              p
            inner join  sys.key_constraints kc   on kc.parent_object_id = p.[object_id] and kc.[type] = ''PK''
            inner join  sys.indexes         i    on i.object_id = kc.parent_object_id and i.index_id = kc.unique_index_id
            left join   sys.stats           st   on st.object_id = i.object_id and st.stats_id = i.index_id
            left join   sys.data_spaces     ds   on ds.data_space_id = i.data_space_id
            outer apply
            (
                select
                    data_compression = max(pd.data_compression)
                from sys.partitions pd
                where pd.object_id = i.object_id and pd.index_id  = i.index_id
                having count(distinct pd.data_compression) = 1
            ) cmp
            outer apply
            (
                select key_columns = string_agg(
                        cast(quotename(c.name)
                        + case when ic.is_descending_key = 1 then N'' DESC'' else N'''' end as nvarchar(max)),
                        N'', '') within group (order by ic.key_ordinal)
                from            sys.index_columns   ic
                    inner join  sys.columns         c on c.object_id = ic.object_id and c.column_id = ic.column_id
                where   ic.object_id = i.object_id
                    and ic.index_id  = i.index_id
                    and ic.is_included_column = 0
                    and ic.key_ordinal > 0
            ) kc_cols
    );'

exec(@_table_primary_key_query);

go

create or alter function $(SchemaName).table_pk
(
    @table $(SchemaName).object_name
)
returns table
as
    return (select * from $(SchemaName).table_primary_key(@table));
go

create or alter function $(SchemaName).table_pk_summary
(
    @table $(SchemaName).object_name
)
returns table
as
    return
    (
        select
            [object_id]         = u.[constraint_object_id],
            [constraint_name]   = u.[constraint_name],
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
        from $(SchemaName).table_primary_key(@table) u
    )
go