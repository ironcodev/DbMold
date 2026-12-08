create or alter function $(SchemaName)._is_simple_value(@expr nvarchar(max))
returns bit
as
begin
    -- 1 = the expression has no top-level binary operator / comma
    --     (i.e. it is a single value worth fully unwrapping)
    -- 0 = it does (so keep any wrapping parens for clarity/safety)
    declare @s nvarchar(max) = ltrim(rtrim(@expr));
    declare @len int = len(@s), @i int = 1, @depth int = 0, @c nchar(1), @q nchar(1);

    while @i <= @len
    begin
        set @c = substring(@s, @i, 1);

        if @c in (N'''', N'"', N'[')
        begin
            set @q = case when @c = N'[' then N']' else @c end;
            set @i += 1;
            while @i <= @len
            begin
                set @c = substring(@s, @i, 1);
                if @c = @q
                begin
                    if @q <> N']' and @i < @len
                       and substring(@s, @i+1, 1) = @q
                        set @i += 2;
                    else begin set @i += 1; break; end
                end
                else set @i += 1;
            end
        end
        else
        begin
            if @c = N'(' set @depth += 1;
            else if @c = N')' set @depth -= 1;
            else if @depth = 0
                 and @c in (N'+', N'-', N'*', N'/', N'%', N'&', N'|', N'^',
                            N'=', N'<', N'>', N',')
                return 0;
            set @i += 1;
        end
    end
    return 1;
end
go