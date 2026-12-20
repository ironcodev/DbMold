-- =============================================
-- $(SchemaName)._normalize_unique_constraint_for_compare
-- =============================================
-- Normalizes a unique-constraint definition (ordered, comma-separated
-- key-column list, each optionally followed by ASC/DESC) for structural
-- comparison. Quoting/brackets, whitespace and letter case are stripped;
-- an explicit sort direction is always emitted.
--
-- Examples:
--   N'[a], [b]'          ->  N'A ASC,B ASC'
--   N'a DESC, b'         ->  N'A DESC,B ASC'
--   N'Table(a, b desc)'  ->  N'A ASC,B DESC'
-- =============================================
create or alter function $(SchemaName)._normalize_unique_constraint_for_compare
(
    @uc_definition nvarchar(max)
)
returns nvarchar(max)
as
begin
    if @uc_definition is null
        return null;

    declare @s nvarchar(max) = ltrim(rtrim(@uc_definition));

    -- If the input is the 'Table(col1, col2)' form, keep only the list part.
    declare @open_pos int = null;

    select top (1) @open_pos = n
    from
    (
        select n = row_number() over (order by (select null)),
               ch = substring(@s, n, 1)
        from
        (
            select top (len(@s)) n = row_number() over (order by (select null))
            from sys.all_objects a cross join sys.all_objects b
        ) x
    ) p
    where ch = N'('
    order by n desc;

    if @open_pos is not null and right(@s, 1) = N')'
        set @s = substring(@s, @open_pos + 1, len(@s) - @open_pos - 1);

    set @s = upper(@s);
    set @s = replace(@s, N'[', N'');
    set @s = replace(@s, N']', N'');
    set @s = replace(@s, N'"', N'');
    set @s = replace(@s, N'''', N'');
    set @s = replace(@s, N'`', N'');
    set @s = replace(@s, N' ',  N'');
    set @s = replace(@s, Nchar(9),  N'');
    set @s = replace(@s, Nchar(10), N'');
    set @s = replace(@s, Nchar(13), N'');

    declare @result nvarchar(max) = N'';
    declare @i int = 1;
    declare @len int = len(@s);
    declare @token nvarchar(max);
    declare @comma int;

    while @i <= @len
    begin
        set @comma = charindex(N',', @s, @i);
        if @comma = 0
        begin
            set @token = substring(@s, @i, @len - @i + 1);
            set @i = @len + 1;
        end
        else
        begin
            set @token = substring(@s, @i, @comma - @i);
            set @i = @comma + 1;
        end

        if right(@token, 4) = N'DESC'
            set @token = left(@token, len(@token) - 4) + N' DESC';
        else if right(@token, 3) = N'ASC'
            set @token = left(@token, len(@token) - 3) + N' ASC';
        else
            set @token = @token + N' ASC';

        set @result = @result + case when @result = N'' then N'' else N',' end + @token;
    end

    return @result;
end
go