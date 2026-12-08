create or alter function $(SchemaName)._lower_outside_literals(@expr nvarchar(max))
returns nvarchar(max)
as
begin
    -- Lowercases only text that is NOT inside '...', "...", or [...].
    -- Quoted identifiers and literals keep their original case so that
    -- [Price] vs [PRICE] and 'ABC' vs 'abc' are NOT considered equal.
    if @expr is null return null;

    declare @s nvarchar(max) = @expr, @out nvarchar(max) = N'';
    declare @len int = len(@s), @i int = 1, @c nchar(1), @q nchar(1);

    while @i <= @len
    begin
        set @c = substring(@s, @i, 1);

        if @c in (N'''', N'"', N'[')                 -- copy literal / ident verbatim
        begin
            set @q = case when @c = N'[' then N']' else @c end;
            set @out += @c;
            set @i += 1;
            while @i <= @len
            begin
                set @c = substring(@s, @i, 1);
                set @out += @c;
                if @c = @q
                begin
                    if @q <> N']' and @i < @len
                       and substring(@s, @i + 1, 1) = @q
                    begin
                        set @i += 1;
                        set @out += substring(@s, @i, 1);   -- escaped quote
                    end
                    else begin set @i += 1; break; end
                end
                set @i += 1;
            end
        end
        else
        begin
            set @out += lower(@c);
            set @i += 1;
        end
    end
    return @out;
end
go