create or alter proc $(SchemaName)._validate_where_expression
    @expression nvarchar(max),
    @result nvarchar(max) out
as
begin
    set nocount on;

    set @result = null;

    if @expression is null or len(ltrim(rtrim(@expression))) = 0
        throw 50001, 'Expression cannot be null or empty.', 1;

    exec $(SchemaName)._validate_where_expression_sql
        @expression = @expression,
        @result = @result out;

    if @result is null
        throw 50001, 'Expression validation failed.', 1;
end;
go