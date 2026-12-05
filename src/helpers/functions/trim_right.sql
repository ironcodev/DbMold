-- =============================================
-- $(SchemaName).trim_right
-- =============================================
-- Removes every trailing character in @chars from @s.
-- Portable replacement for the SQL Server 2022 TRAILING form of trim.
--
-- Examples:
--   trim_right(N'124.23000', N'0', 0)  -> N'124.23'
--   trim_right(N'hello   ',  N' ', 0)  -> N'hello'
--   trim_right(N'abcxx',     N'x', 1)  -> N'abc'
--   trim_right(N'abcXX',     N'x', 0)  -> N'abcXX'
--   trim_right(null,         N'0', 0)  -> null
-- =============================================
create or alter function $(SchemaName).trim_right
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

    declare @i int = datalength(@s) / 2;

    while @i > 0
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

        set @i -= 1;
    end;

    return left(@s, @i);
end;
go