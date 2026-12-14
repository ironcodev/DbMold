create or alter function $(SchemaName)._collation_map()
returns table
as
return
(
    select
        p.[left]  as [name],
        p.[right] as [short_name]
    from string_split(
             $(SchemaName).get_config('compare-collations'),
             N','
         ) s
    cross apply $(SchemaName).split_pair(s.[value], N':') p
    where len(trim(isnull(p.[left] + p.[right], N''))) > 0
);
go