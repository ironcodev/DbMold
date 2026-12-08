create or alter function $(SchemaName)._collapse_ws_outside_literals(@expr nvarchar(max))
returns nvarchar(max)
as
begin
    if @expr is null return null;

    declare @s nvarchar(max) = @expr, @out nvarchar(max) = N'';
    declare @len int = len(@s), @i int = 1, @c nchar(1), @q nchar(1);
    declare @inWs bit = 0;

    while @i <= @len
    begin
        set @c = substring(@s, @i, 1);

        if @c in (N'''', N'"', N'[')                 -- copy literal / ident verbatim
        begin
            set @q = case when @c = N'[' then N']' else @c end;
            set @out += @c; set @i += 1; set @inWs = 0;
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
                        set @out += substring(@s, @i, 1);
                    end
                    else begin set @i += 1; break; end
                end
                set @i += 1;
            end
        end
        else if @c in (N' ', Nchar(9), Nchar(10), Nchar(13))
        begin
            -- Drop the space entirely if it is adjacent to an operator/paren/comma.
            declare @prev nchar(1) = case when len(@out) > 0 then right(@out, 1) else N'' end;
            declare @next nchar(1) = case when @i < @len then substring(@s, @i + 1, 1) else N'' end;
            if @prev not in (N'>', N'<', N'=', N'!', N'+', N'-', N'*', N'/', N'%',
                             N'(', N')', N',', N'')
               and @next not in (N'>', N'<', N'=', N'!', N'+', N'-', N'*', N'/', N'%',
                                 N'(', N')', N',')
               and @inWs = 0
            begin
                set @out += N' '; set @inWs = 1;
            end
            set @i += 1;
        end
        else
        begin
            set @out += @c; set @i += 1; set @inWs = 0;
        end
    end
    return ltrim(rtrim(@out));
end
go