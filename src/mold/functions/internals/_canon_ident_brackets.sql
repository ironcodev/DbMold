create or alter function $(SchemaName)._canon_ident_brackets(@expr nvarchar(max))
returns nvarchar(max)
as
begin
    -- Remove [ ] and " " around simple identifiers so [price] == price.
    -- Brackets/quotes around identifiers containing spaces or special
    -- characters are preserved (removing them would change meaning).
    if @expr is null return null;

    declare @s nvarchar(max) = @expr, @out nvarchar(max) = N'';
    declare @len int = len(@s), @i int = 1, @c nchar(1), @q nchar(1);

    while @i <= @len
    begin
        set @c = substring(@s, @i, 1);

        if @c in (N'[', N'"')
        begin
            set @q = case when @c = N'[' then N']' else N'"' end;
            declare @start int = @i, @j int = @i + 1, @inner nvarchar(max) = N'';
            declare @closed bit = 0;
            while @j <= @len
            begin
                declare @cj nchar(1) = substring(@s, @j, 1);
                if @cj = @q
                begin
                    if @q = N'"' and @j < @len and substring(@s, @j + 1, 1) = N'"'
                    begin
                        set @inner += N'"'; set @j += 2;
                    end
                    else begin set @closed = 1; set @j += 1; break; end
                end
                else begin set @inner += @cj; set @j += 1; end
            end

            if @closed = 1
               and len(@inner) > 0
               and @inner not like N'%[^a-zA-Z0-9_#$@]%'
            begin
                set @out += lower(@inner);        -- simple identifier: drop brackets
                set @i = @j;
            end
            else
            begin
                set @out += substring(@s, @start, @j - @start);
                set @i = @j;
            end
        end
        else
        begin
            set @out += @c;
            set @i += 1;
        end
    end
    return @out;
end
go
