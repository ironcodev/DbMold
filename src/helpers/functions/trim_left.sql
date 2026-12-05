-- =============================================
-- $(SchemaName).trim_left
-- =============================================
-- Removes every leading character in @chars from @s.
-- Portable replacement for the SQL Server 2022 LEADING form of trim.
--
-- Examples:
--   trim_left(N'000124',   N'0', 1)  -> N'124'
--   trim_left(N'   hello', N' ', 1)  -> N'hello'
--   trim_left(N'xxabc',    N'x', 1)  -> N'abc'
--   trim_left(N'XXabc',    N'x', 0)  -> N'XXabc'
--   trim_left(null,        N'0', 1)  -> null
-- =============================================
create or alter function $(SchemaName).trim_left
(
    @s                nvarchar(max),
    @chars            nvarchar(100),
    @case_insensitive bit
)
returns nvarchar(max)
as
begin
    if @s is null or @chars is null or datalength(@chars) = 0
        return @s;

    declare @i int = 1;
    declare @n int = datalength(@s) / 2;

    while @i <= @n
    begin
        if isnull(@case_insensitive, 0) = 1
        begin
            if charindex(substring(@s, @i, 1), @chars) = 0
                break;
        end
        else
        begin
            if charindex(
                substring(@s, @i, 1) collate Latin1_General_100_BIN2,
                @chars collate Latin1_General_100_BIN2
            ) = 0
                break;
        end;

        set @i += 1;
    end;

    return substring(@s, @i, @n - @i + 1);
end;
go