create or alter function $(SchemaName)._is_simple_value(@expr nvarchar(max))
returns bit
as
begin
    if @expr is null return 1;

    declare @s nvarchar(max) = ltrim(rtrim(@expr));
    -- strip leading N prefix so N'x' and 'x' behave identically
    if len(@s) >= 2 and (left(@s,1) = N'N' or left(@s,1) = N'n')
       and substring(@s,2,1) = N'''' set @s = substring(@s,2,len(@s)-1);

    declare @len int = len(@s), @i int = 1, @depth int = 0;
    declare @c nchar(1), @q nchar(1);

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
            else if @depth = 0
                 and substring(@s, @i, 6) collate Latin1_General_CI_AS = N'select'
                 and (@i = 1 or substring(@s, @i-1, 1) not like N'[a-zA-Z0-9_]')
                 and (@i + 6 > @len or substring(@s, @i+6, 1) not like N'[a-zA-Z0-9_]')
                return 0;
            else if @depth = 0
                 and substring(@s, @i, 2) collate Latin1_General_CI_AS = N'in'
                 and (@i = 1 or substring(@s, @i-1, 1) not like N'[a-zA-Z0-9_]')
                 and (@i + 2 > @len or substring(@s, @i+2, 1) not like N'[a-zA-Z0-9_]')
                return 0;
            set @i += 1;
        end
    end
    return 1;
end;