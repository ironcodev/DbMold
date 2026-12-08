create or alter function $(SchemaName)._strip_one_outer_paren(@expr nvarchar(max))
returns nvarchar(max)
as
begin
    -- Removes exactly one balanced outer pair of parens IF (and only if)
    -- the leading '(' matches the trailing ')' and nothing closes earlier.
    -- Skips over '...', N'...', "...", [...] so parens inside literals/
    -- identifiers are not counted.
    declare @s   nvarchar(max) = ltrim(rtrim(@expr));
    declare @len int           = len(@s);
    if @len < 2 or left(@s,1) <> N'(' or right(@s,1) <> N')' return @s;

    declare @i int = 1, @depth int = 0, @c nchar(1), @q nchar(1);

    while @i <= @len
    begin
        set @c = substring(@s, @i, 1);

        if @c in (N'''', N'"', N'[')          -- enter literal / quoted identifier
        begin
            set @q = case when @c = N'[' then N']' else @c end;
            set @i += 1;
            while @i <= @len
            begin
                set @c = substring(@s, @i, 1);
                if @c = @q
                begin
                    -- doubled quote = escaped quote, keep scanning
                    if @q <> N']' and @i < @len
                       and substring(@s, @i + 1, 1) = @q
                        set @i += 2;
                    else
                    begin
                        set @i += 1;
                        break;
                    end
                end
                else set @i += 1;
            end
        end
        else
        begin
            if @c = N'(' set @depth += 1;
            else if @c = N')'
            begin
                set @depth -= 1;
                -- outer paren closes before the end -> not a wrapper
                if @depth = 0 and @i < @len return @s;
            end
            set @i += 1;
        end
    end

    if @depth = 0 return substring(@s, 2, @len - 2);
    return @s;   -- unbalanced; leave untouched
end