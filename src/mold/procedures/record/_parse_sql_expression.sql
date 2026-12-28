create or alter proc $(SchemaName)._parse_sql_expression
    @expression nvarchar(max),
    @table nvarchar(max),
    @result nvarchar(max) out
as
begin
    set nocount on;

    set @result = null;

    if @expression is null or len(ltrim(rtrim(@expression))) = 0
        throw 50010, 'Expression cannot be null or empty.', 1;

    -- Reject statement separators and comment markers — this catches
    -- "1; drop table ..." style payloads that describe_first_result_set
    -- can't see because it only describes the first result set.
    if @expression like N'%;%'
       or @expression like N'%--%'
       or @expression like N'%/*%'
       or @expression like N'%*/%'
        throw 50010, 'Invalid expression.', 1;

    declare @parse_sql nvarchar(max);
    if @table is null or len(ltrim(rtrim(@table))) = 0
        set @parse_sql = N'select ' + @expression + N' as [value];';
    else
        set @parse_sql = N'select ' + @expression + N' as [value] from ' + @table + N' where 1 = 0;';

    begin try
        declare @col_count int;
        declare @parse_error int;

        select @parse_error = min(error_number)
        from sys.dm_exec_describe_first_result_set(@parse_sql, null, 0)
        where error_number is not null;

        select @col_count = count(*)
        from sys.dm_exec_describe_first_result_set(@parse_sql, null, 0);

        if @parse_error is not null or isnull(@col_count, 0) <> 1
            throw 50010, 'Invalid expression.', 1;
    end try
    begin catch
        throw 50010, 'Invalid expression.', 1;
    end catch;

    set @result = @expression;
end;
go