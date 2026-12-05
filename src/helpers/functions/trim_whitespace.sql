create or alter function $(SchemaName).ltrim_whitespace
(
    @value nvarchar(max)
)
returns nvarchar(max)
as
begin
    if @value is null
        return null;

    declare @codepoint int;

    while datalength(@value) > 0
    begin
        set @codepoint = unicode(left(@value, 1));

        if not
        (
            @codepoint between 9 and 13
            or @codepoint in
            (
                32,       -- U+0020 SPACE
                133,      -- U+0085 next LINE
                160,      -- U+00A0 NO-break SPACE
                5760,     -- U+1680 OGHAM SPACE MARK
                8232,     -- U+2028 LINE SEPARATOR
                8233,     -- U+2029 PARAGRAPH SEPARATOR
                8239,     -- U+202F NARROW NO-break SPACE
                8287,     -- U+205F MEDIUM MATHEMATICAL SPACE
                12288     -- U+3000 IDEOGRAPHIC SPACE
            )
            or @codepoint between 8192 and 8202
        )
            break;

        set @value = substring(
            @value,
            2,
            datalength(@value) / 2
        );
    end;

    return @value;
end;
go

create or alter function $(SchemaName).rtrim_whitespace
(
    @value nvarchar(max)
)
returns nvarchar(max)
as
begin
    return REVERSE(
        $(SchemaName).ltrim_whitespace(
            REVERSE(@value)
        )
    );
end;
go

create or alter function $(SchemaName).trim_whitespace
(
    @value nvarchar(max)
)
returns nvarchar(max)
as
begin
    return $(SchemaName).ltrim_whitespace(
        $(SchemaName).rtrim_whitespace(@value)
    );
end;
go