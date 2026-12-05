
create or alter function $(SchemaName).trim_invisible_characters
(
    @value nvarchar(max)
)
returns nvarchar(max)
as
begin
    if @value is null
        return null;

    declare @length int = datalength(@value) / 2;
    declare @codepoint int;

    -- Trim from the beginning.
    while @length > 0
    begin
        set @codepoint = unicode(left(@value, 1));

        if not
        (
            @codepoint in (173, 847, 1564, 6158, 65279)
            or @codepoint between 8203 and 8207
            or @codepoint between 8234 and 8238
            or @codepoint between 8288 and 8303
        )
            break;

        set @value = substring(@value, 2, @length - 1);
        set @length = @length - 1;
    end;

    -- Trim from the end.
    while @length > 0
    begin
        set @codepoint = unicode(right(@value, 1));

        if not
        (
            @codepoint in (173, 847, 1564, 6158, 65279)
            or @codepoint between 8203 and 8207
            or @codepoint between 8234 and 8238
            or @codepoint between 8288 and 8303
        )
            break;

        set @value = substring(@value, 1, @length - 1);
        set @length = @length - 1;
    end;

    return @value;
end;
go
