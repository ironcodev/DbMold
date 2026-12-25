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
--      $(SchemaName)._is_sql_server_2019_up
-- =============================================
declare @_index_info_query nvarchar(max)

set @_index_info_query = N'create or alter function $(SchemaName).index_info
(
    @table nvarchar(4000),
    @name  nvarchar(4000)
)
returns @result table
(
    [object_id]                     int,
    [db]                            sysname,
    [schema_name]                   sysname,
    [table_name]                    sysname,
    [index_id]                      int,
    [index_name]                    sysname,
    [type]                          tinyint,
    [type_desc]                     nvarchar(60),
    [is_unique]                     bit,
    [is_primary_key]                bit,
    [is_unique_constraint]          bit,
    [is_disabled]                   bit,
    [has_filter]                    bit,
    [filter_definition]             nvarchar(max),
    [fill_factor]                   tinyint,
    [is_padded]                     bit,
    [ignore_dup_key]                bit,
    [allow_row_locks]               bit,
    [allow_page_locks]              bit,
    [optimize_for_sequential_key]   bit,
    [no_recompute]                  bit,
    [data_space_name]               sysname,
    [data_compression]              tinyint,
    [key_columns]                   nvarchar(max),
    [include_columns]               nvarchar(max)
)
as
begin
    -- Materialize @table parse ONCE.
    declare @table_cols table
    (
        [object_id] int,
        [db]        sysname,
        [schema]    sysname,
        [table]     sysname,
        [column]    sysname,
        [ord]       int,
        [sort]      varchar(4),
        [sort_valid] bit
    );

    insert @table_cols
    select pcl.[object_id], pcl.[db], pcl.[schema], pcl.[table],
           pcl.[column], pcl.[ord], pcl.[sort], pcl.[sort_valid]
    from $(SchemaName).parse_column_names(@table) pcl
    where pcl.[object_id] is not null;

    -- Resolve the table object: prefer column-derived rows, else parse_table_name ONCE.
    declare @table_obj_id int;
    declare @table_obj_db sysname;
    declare @table_obj_schema sysname;
    declare @table_obj_table sysname;

    select top (1)
        @table_obj_id     = [object_id],
        @table_obj_db     = [db],
        @table_obj_schema = [schema],
        @table_obj_table  = [table]
    from @table_cols;

    if @table_obj_id is null and $(SchemaName).is_empty(@table) = 0
    begin
        select top (1)
            @table_obj_id     = pt.[object_id],
            @table_obj_db     = pt.[db],
            @table_obj_schema = pt.[schema],
            @table_obj_table  = pt.[table]
        from $(SchemaName).parse_table_name(@table) pt
        where pt.[object_id] is not null;
    end

    -- Column spec from @table, computed ONCE.
    declare @table_spec nvarchar(max);
    select @table_spec = string_agg(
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
    from @table_cols tc
    where tc.[object_id] = @table_obj_id
      and tc.[column] is not null;

    -- Materialize @name parse ONCE (only when non-empty).
    declare @name_obj table
    (
        [object_id] int,
        [db]        sysname,
        [schema]    sysname,
        [name]      sysname
    );

    if $(SchemaName).is_empty(@name) = 0
    begin
        insert @name_obj
        select pon.[object_id], pon.[db], pon.[schema], pon.[name]
        from $(SchemaName).parse_object_name(@name, null) pon;
    end

    -- Candidate index objects, pre-filtered by @table.
    declare @cand table
    (
        [object_id]   int,
        index_id      int,
        name          sysname,
        schema_name   sysname
    );

    insert @cand
    select i.[object_id], i.index_id, i.name, s.name
    from sys.indexes i
    inner join sys.objects o on o.[object_id] = i.[object_id] and o.type = N''U''
    inner join sys.schemas s on s.schema_id = o.schema_id
    where i.index_id > 0
      and i.is_hypothetical = 0
      and (
            $(SchemaName).is_empty(@table) = 1
            or i.[object_id] = @table_obj_id
          );

    -- Apply @name constraint.
    declare @after_name table
    (
        [object_id]   int,
        index_id      int,
        name          sysname,
        schema_name   sysname
    );

    insert @after_name
    select c.[object_id], c.index_id, c.name, c.schema_name
    from @cand c
    left join @name_obj n
        on c.name = n.[name]
       and (n.[object_id] is null or n.[object_id] = c.[object_id])
       and (n.[schema] is null or n.[schema] = c.schema_name)
       and (n.[db] is null or n.[db] = db_name())
    where $(SchemaName).is_empty(@name) = 1
       or n.[name] is not null;

    -- Key columns + include columns per candidate index (single pass each).
    declare @idx_key_cols table
    (
        [object_id] int,
        index_id    int,
        key_columns nvarchar(max)
    );

    insert @idx_key_cols
    select
        ic.[object_id],
        ic.index_id,
        string_agg(
            quotename(col.name)
            + case when ic.is_descending_key = 1 then N'' DESC'' else N'''' end,
            N'', '') within group (order by ic.key_ordinal)
    from sys.index_columns ic
    inner join sys.columns col
        on col.[object_id] = ic.[object_id]
       and col.column_id   = ic.column_id
    where ic.is_included_column = 0
      and ic.key_ordinal > 0
      and ic.[object_id] in (select [object_id] from @after_name)
    group by ic.[object_id], ic.index_id;

    declare @idx_inc_cols table
    (
        [object_id] int,
        index_id    int,
        include_columns nvarchar(max)
    );

    insert @idx_inc_cols
    select
        ic.[object_id],
        ic.index_id,
        string_agg(
            quotename(col.name),
            N'', '') within group (order by ic.index_column_id)
    from sys.index_columns ic
    inner join sys.columns col
        on col.[object_id] = ic.[object_id]
       and col.column_id   = ic.column_id
    where ic.is_included_column = 1
      and ic.[object_id] in (select [object_id] from @after_name)
    group by ic.[object_id], ic.index_id;

    -- Apply column-spec constraint and emit.
    insert @result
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
        [optimize_for_sequential_key]   = ' + (case when $(SchemaName)._is_sql_server_2019_up() = 1 then N'i.optimize_for_sequential_key' else '0' end) + N',

        [no_recompute]                  = st.no_recompute,
        [data_space_name]               = ds.name,
        [data_compression]              = cmp.data_compression,

        [key_columns]                   = kc.key_columns,
        [include_columns]               = inc.include_columns
    from @after_name t
    inner join sys.indexes i
        on i.[object_id] = t.[object_id]
       and i.index_id    = t.index_id
    inner join sys.objects o
        on o.[object_id] = i.[object_id]
       and o.type = N''U''
    inner join sys.schemas s
        on s.schema_id = o.schema_id
    left join sys.stats st
        on st.[object_id] = i.[object_id]
       and st.stats_id    = i.index_id
    left join sys.data_spaces ds
        on ds.data_space_id = i.data_space_id
    left join @idx_key_cols kc
        on kc.[object_id] = i.[object_id]
       and kc.index_id    = i.index_id
    left join @idx_inc_cols inc
        on inc.[object_id] = i.[object_id]
       and inc.index_id    = i.index_id
    outer apply
    (
        select data_compression = max(pd.data_compression)
        from sys.partitions pd
        where pd.[object_id] = i.[object_id]
          and pd.index_id   = i.index_id
        having count(distinct pd.data_compression) = 1
    ) cmp
    where @table_spec is null
       or lower(kc.key_columns) = lower(@table_spec);

    return;
end'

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