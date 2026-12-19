-- =============================================
-- $(SchemaName).column_dependencies
-- =============================================
-- Returns every dependency on a column: indexes, statistics, foreign keys
-- (on either side), computed columns, views, and other referencing modules.
--
-- Input formats:
--   'Table.Column'                  -> dbo.Table.Column
--   'Schema.Table.Column'           -> Schema.Table.Column
--   'Db.Schema.Table.Column'        -> Db.Schema.Table.Column
--   '[sales].[My.Table].[My.Column]'-> sales.[My.Table].[My.Column]
--
-- Returns table:
-- (
--   object_id   int,
--   dependency  nvarchar(1000), -- object name (may be schema-qualified)
--   type        nvarchar(64)    -- 'index' | 'statistics' | 'foreign key' |
-- )                                'computed column' | 'view' | 'module'
--
-- Notes:
--   - Primary key and unique constraints are reported as 'index' (the
--     underlying index is what blocks alter COLUMN).
--   - A column that participates in an FK is reported once per constraint,
--     with the constraint name, not the table name.
--   - `sys.sql_expression_dependencies` is the source for view and module
--     dependencies; it is authoritative for schema-bound objects and
--     best-effort for non-schema-bound ones.
--
-- Notes:
--   - does not support temp tables.
--
-- Dependens on:
--      $(SchemaName).column_info
-- =============================================
create or alter function $(SchemaName).column_dependencies
(
    @column $(SchemaName).object_name
)
returns table
as
return
(
    with
    parsed as
    (
        select
            [object_id],
            [db],
            [schema_name],
            [table_name],
            [column_name],
            [column_id]
        from $(SchemaName).column_info(@column)
        where [db] = db_name() and [column_name] is not null
    ),
    -- Indexes and statistics that reference the column. PK/unique constraints
    -- are reported as 'index' because that is what blocks alter COLUMN.
    idx as
    (
        select
            object_id  = i.object_id,
            dependency = quotename(i.name),
            type       = N'index'
        from            parsed              p
            inner join  sys.index_columns   ic   on ic.object_id = p.object_id and ic.column_id = p.column_id
            inner join  sys.indexes         i    on i.object_id = ic.object_id and i.index_id = ic.index_id
        where i.type <> 0                          -- skip heaps
          and i.is_hypothetical = 0
    ),
    stats as
    (
        select
            object_id  = s.object_id,
            dependency = quotename(object_schema_name(s.object_id))
                       + N'.' + quotename(object_name(s.object_id))
                       + N'.' + quotename(s.name),
            type       = N'statistics'
        from            parsed              p
            inner join  sys.stats_columns   sc   on sc.object_id = p.object_id and sc.column_id = p.column_id
            inner join  sys.stats           s    on s.object_id = sc.object_id and s.stats_id = sc.stats_id
        -- user-created stats only; auto-created stats are not a dependency
        -- the user can act on and should not block alter COLUMN
        where s.auto_created = 0
          and s.user_created = 1
    ),
    fks as
    (
        select
            object_id  = fk.object_id,
            dependency = quotename(fk.name),
            type       = N'foreign key'
        from            parsed              p
            inner join  sys.foreign_key_columns fkc  on
                (fkc.parent_object_id = p.object_id and fkc.parent_column_id = p.column_id)
                or
                (fkc.referenced_object_id = p.object_id and fkc.referenced_column_id = p.column_id)
            inner join  sys.foreign_keys        fk   on fk.object_id = fkc.constraint_object_id
    ),
    -- Computed columns in the same table that reference this column
    computed as
    (
        select
            object_id  = c.object_id,
            dependency = quotename(object_schema_name(c.object_id))
                       + N'.' + quotename(object_name(c.object_id))
                       + N'.' + quotename(c.name),
            type       = N'computed column'
        from            parsed              p
            inner join  sys.sql_expression_dependencies d
                on d.referenced_id = p.object_id and d.referenced_minor_id = p.column_id
            inner join  sys.columns                     c
                on c.object_id = d.referencing_id and c.column_id = d.referencing_minor_id
        where c.is_computed = 1
    ),
    -- Views and other modules (procs, functions, triggers) that reference
    -- the column. sys.sql_expression_dependencies covers schema-bound
    -- objects and is best-effort for non-schema-bound ones.
    modules as
    (
        select
            object_id  = d.referencing_id,
            dependency = quotename(object_schema_name(d.referencing_id))
                       + N'.' + quotename(object_name(d.referencing_id)),
            type       = case o.type
                             when N'V'  then N'view'
                             when N'P'  then N'module'
                             when N'FN' then N'module'
                             when N'if' then N'module'
                             when N'TF' then N'module'
                             when N'TR' then N'module'
                             else N'module'
                         end
        from            parsed              p
            inner join  sys.sql_expression_dependencies d
                on d.referenced_id = p.object_id and d.referenced_minor_id = p.column_id
            inner join  sys.objects                     o
                on o.object_id = d.referencing_id
        where o.type in (N'V', N'P', N'FN', N'if', N'TF', N'TR')
    ),
    all_deps as
    (
        select object_id, dependency, type from idx
        union all
        select object_id, dependency, type from stats
        union all
        select object_id, dependency, type from fks
        union all
        select object_id, dependency, type from computed
        union all
        select object_id, dependency, type from modules
    )
    select
        object_id,
        dependency,
        type
    from all_deps
    where dependency is not null
);
go

create or alter function $(SchemaName).col_deps
(
    @column $(SchemaName).object_name
)
returns table
as
    return (select * from $(SchemaName).column_dependencies(@column));
go

