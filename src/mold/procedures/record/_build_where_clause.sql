create or alter proc $(SchemaName)._build_where_clause
    @json nvarchar(max),
    @result nvarchar(max) out
as
begin
    set nocount on;

    set @result = null;

    if @json is null or isjson(@json) <> 1
        throw 50003, 'Invalid JSON condition.', 1;

    declare @root nchar(1) = left($(SchemaName).ltrim_whitespace(@json), 1);

    if @root not in (N'{', N'[')
        throw 50003, 'A condition must be a JSON object or array.', 1;

    exec $(SchemaName)._build_where_node
        @json = @json,
        @depth = 0,
        @result = @result out;
end;
go