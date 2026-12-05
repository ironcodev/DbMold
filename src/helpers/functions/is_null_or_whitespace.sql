create or alter function $(SchemaName).is_null_or_whitespace
(
    @value nvarchar(max)
)
returns bit
as
begin
    return case
        when @value is null
          or datalength($(SchemaName).trim_whitespace(@value)) = 0
        then 1
        else 0
    end;
end;
go