-- =============================================
-- $(SchemaName).sequence_info
-- =============================================
-- Returns information about a SEQUENCE object in the current database, one
-- row per sequence (0 or 1 row).
--
-- Input formats for @name:
--   'Sequence'              -> dbo.Sequence (or the caller's default schema)
--   'Schema.Sequence'       -> Schema.Sequence
--   'Db.Schema.Sequence'    -> Db.Schema.Sequence
--   '[sales].[My.Sequence]' -> sales.[My.Sequence]
--
-- Returns (one row per sequence):
--   object_id, db, schema_name, sequence_name,
--   type_name, type_schema_name, system_type_id, user_type_id,
--   precision, scale,
--   start_value, increment, minimum_value, maximum_value, current_value,
--   is_cycling, is_cached, cache_size, is_exhausted,
--   create_date, modify_date
--
-- Notes:
--   - Every numeric sequence value (start_value, increment, minimum_value,
--     maximum_value, current_value) is returned as decimal(38, 0), which can
--     represent the full range of every SQL Server sequence data type.
--   - current_value is the last value obligated by the sequence: the value
--     returned by the most recent NEXT VALUE FOR call, or start_value when the
--     sequence has never been used. It is not necessarily the value the next
--     NEXT VALUE FOR call will return. For a cached sequence it can move in
--     cache-sized steps.
--   - start_value is the value the sequence is configured to start/restart
--     with.
--   - cache_size is null when the sequence uses the engine-default cache size
--     (that is, it was created/altered with CACHE and no explicit size).
--   - Returns 0 rows when the sequence is absent, the schema is absent, the
--     name is invalid, or the specification targets another database.
--   - Catalog metadata is read from the current database only. Sequences are
--     schema-scoped objects; temp sequences are not supported.
--
-- Depends on:
--      $(SchemaName).parse_object_name
-- =============================================
create or alter function $(SchemaName).sequence_info
(
    @name $(SchemaName).object_name
)
returns table
as
return
(
    with
    parsed as
    (
        select
            [object_id] = p.[object_id] ,
            [db]        = p.[db]        ,
            [schema]    = p.[schema]    ,
            [sequence]  = p.[name]
        from $(SchemaName).parse_object_name(@name, 'SO') p
        where p.[db] = db_name()
          and p.[schema] is not null
          and p.[name] is not null
    )
    select
        [object_id]         = s.[object_id]                             ,
        [schema_id]         = s.[schema_id]                             ,
        [schema]            = sch.[name]                                ,
        [name]              = s.[name]                                  ,

        [type]              = type_name(s.[user_type_id])               ,
        [system_type_id]    = s.[system_type_id]                        ,
        [user_type_id]      = s.[user_type_id]                          ,

        [precision]         = s.[precision]                             ,
        [scale]             = s.[scale]                                 ,

        [start_value]       = convert(decimal(38, 0), s.[start_value])  ,
        [increment]         = convert(decimal(38, 0), s.[increment])    ,
        [minimum_value]     = convert(decimal(38, 0), s.[minimum_value]),
        [maximum_value]     = convert(decimal(38, 0), s.[maximum_value]),
        [current_value]     = convert(decimal(38, 0), s.[current_value]),

        [is_cycling]        = s.[is_cycling]                            ,
        [is_cached]         = s.[is_cached]                             ,
        [cache_size]        = s.[cache_size]                            ,
        [is_exhausted]      = s.[is_exhausted]                          ,
        [last_used_value]   = convert(decimal(38, 0), s.[last_used_value]),

        [create_date]       = s.[create_date]                           ,
        [modify_date]       = s.[modify_date]                           ,

        [ms_shipped]        = s.[is_ms_shipped]                         ,
        [published]         = s.[is_published]                          ,
        [schema_published]  = s.[is_schema_published]
    from            parsed          p
        inner join  sys.sequences   s   on  s.[object_id] = p.[object_id]
        inner join  sys.schemas     sch on  sch.[schema_id] = s.[schema_id] and sch.[name] = p.[schema]
);
go

create or alter function $(SchemaName).seq_info
(
    @name $(SchemaName).object_name
)
returns table
as
    return (select * from $(SchemaName).sequence_info(@name));
go
