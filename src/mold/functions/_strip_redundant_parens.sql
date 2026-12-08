create or alter function $(SchemaName)._strip_redundant_parens(@expr nvarchar(max))
returns nvarchar(max)
as
begin
    if @expr is null return null;

    declare @s nvarchar(max) = ltrim(rtrim(@expr));
    declare @len int, @i int = 1, @out nvarchar(max) = N'';
    declare @c nchar(1), @q nchar(1);
    declare @j int, @depth int, @cc nchar(1), @qq nchar(1), @inner nvarchar(max);

    -- Peel one outer wrapper only when it wraps the entire expression.
    set @s = $(SchemaName)._strip_one_outer_paren(@s);
    set @len = len(@s);

    while @i <= @len
    begin
        set @c = substring(@s, @i, 1);

        if @c in (N'''', N'"', N'[')
        begin
            set @q = case when @c = N'[' then N']' else @c end;
            set @out += @c; set @i += 1;
            while @i <= @len
            begin
                set @c = substring(@s, @i, 1);
                set @out += @c;
                if @c = @q
                begin
                    if @q <> N']' and @i < @len
                       and substring(@s, @i + 1, 1) = @q
                    begin set @i += 1; set @out += substring(@s, @i, 1); end
                    else begin set @i += 1; break; end
                end
                set @i += 1;
            end
        end
        else if @c = N'('
        begin
            set @j = @i + 1; set @depth = 1;
            while @j <= @len and @depth > 0
            begin
                set @cc = substring(@s, @j, 1);
                if @cc in (N'''', N'"', N'[')
                begin
                    set @qq = case when @cc = N'[' then N']' else @cc end;
                    set @j += 1;
                    while @j <= @len
                    begin
                        set @cc = substring(@s, @j, 1);
                        if @cc = @qq
                        begin
                            if @qq <> N']' and @j < @len
                               and substring(@s, @j + 1, 1) = @qq
                                set @j += 2;
                            else begin set @j += 1; break; end
                        end
                        else set @j += 1;
                    end
                end
                else
                begin
                    if @cc = N'(' set @depth += 1;
                    else if @cc = N')' set @depth -= 1;
                    set @j += 1;
                end
            end
            set @inner = substring(@s, @i + 1, @j - @i - 2);
            if $(SchemaName)._is_simple_value(@inner) = 1
                set @out += ltrim(rtrim(@inner));
            else
                set @out += substring(@s, @i, @j - @i);
            set @i = @j;
        end
        else
        begin
            set @out += @c; set @i += 1;
        end
    end
    return ltrim(rtrim(@out));
end;