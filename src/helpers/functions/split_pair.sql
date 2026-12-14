create or alter function $(SchemaName).split_pair(@value nvarchar(4000), @separator nvarchar(1))
returns table
as
    return
    (
        with parsed as
        (
            select charindex(@separator, @value) as colon_index
        )
        select
            case when colon_index > 0
                then rtrim(ltrim(left(@value, colon_index - 1)))
                else @value
            end as [left],
            case when colon_index > 0
                then rtrim(ltrim(right(@value, len(@value) - colon_index)))
                else null
            end as [right]
        from parsed
    );
go