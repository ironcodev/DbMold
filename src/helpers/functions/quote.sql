create or alter function $(SchemaName).quote(@value nvarchar(max))
returns nvarchar(max)
as
begin
    return (case
        when @value is null then N'null'
        when left(@value, 1) = N'''' and right(@value, 1) = N'''' then @value
        else N'''' + @value + N''''
    end);
end
go