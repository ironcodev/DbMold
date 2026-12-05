create or alter function $(SchemaName).[is_integer]
(
    @x varchar(30)
)
returns bit
as
begin
    declare @digits varchar(30) =
        case
            when @x like '[+-]%' then substring(@x, 2, 30)
            else @x
        end;

    return
    (
        select isnull(
            (select 0
             where @digits like '%[^0-9]%'
                or @digits = ''
            ), 1)
    )
end
go