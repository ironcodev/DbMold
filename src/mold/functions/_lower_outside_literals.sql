create or alter function $(SchemaName)._lower_outside_literals(@expr nvarchar(max))
returns nvarchar(max)
as
begin
    if @expr is null return null;

    declare @s nvarchar(max) = @expr, @out nvarchar(max) = N'';
    declare @len int = len(@s), @i int = 1, @c nchar(1), @q nchar(1);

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
                       and substring(@s, @i+1, 1) = @q
                    begin set @i += 1; set @out += substring(@s, @i, 1); end
                    else begin set @i += 1; break; end
                end
                set @i += 1;
            end
        end
        else
        begin
            set @out += case when unicode(@c) between 65 and 90
                             then lower(@c) else @c end;
            set @i += 1;
        end
    end
    return @out;
end;