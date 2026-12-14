create or alter procedure $(SchemaName).printl
    @InputString nvarchar(max),
    @ChunkSize   int = 4000
as
begin
    set nocount on;

    if @InputString is null
    begin
        print null;
        return;
    end

    if @ChunkSize <= 0 or @ChunkSize > 4000
        set @ChunkSize = 4000;

    declare @Len int = datalength(@InputString) / 2; -- nvarchar: 2 bytes per char
    declare @Pos int = 1;

    while @Pos <= @Len
    begin
        print substring(@InputString, @Pos, @ChunkSize);
        set @Pos += @ChunkSize;
    end
end
go