-- =============================================
-- $(SchemaName).sequence_summary
-- =============================================
-- Returns summarized sequence information as a table row
--
--  Input
--   name              type                       desc
-- ========== ========================= ============================
--   @name    $(SchemaName).object_name sequence name
--
-- Notes:
--  - Current database only.
--  - Temp tables not supported.
--
-- Depends on:
--      $(SchemaName).sequence_info
-- =============================================
create or alter function $(SchemaName).sequence_summary
(
    @name $(SchemaName).object_name
)
returns table
as
return
    (
        select
            [sequence_object_id] = [object_id],
            [name]              = [name]            ,
            [type]              = [type]            ,

            [start]             = [start_value]     ,
            [increment]         = [increment]       ,
            [min]               = [minimum_value]   ,
            [max]               = [maximum_value]   ,
            [current]           = [current_value]   ,
            [last_used]         = [last_used_value] ,
            [exhausted]         = [is_exhausted]    ,

            options                 = N'{' +
                 N' "cache_size": '              + isnull(cast([cache_size] as varchar(20)), N'null') +
                N', "cycling": '                 + case when is_cycling = 1              then 'true' else 'false' end +
                N', "cached": '                  + case when is_cached = 1               then 'true' else 'false' end +
                N', "ms_shipped": '              + case when ms_shipped = 1              then 'true' else 'false' end +
                N', "published": '               + case when published = 1               then 'true' else 'false' end +
                N', "schema_published": '        + case when schema_published = 1        then 'true' else 'false' end +
            N' }'
        from $(SchemaName).sequence_info(@name)
    )
go

create or alter function $(SchemaName).seq_summary
(
    @name $(SchemaName).object_name
)
returns table
as
    return (select * from $(SchemaName).sequence_summary(@name));
go