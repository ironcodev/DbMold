create or alter proc $(SchemaName)._build_collation_based_query(@fn_query_builder sysname, @query nvarchar(max) out)
as
begin
    if @fn_query_builder is null or @fn_query_builder = N'' or len(@fn_query_builder) = 0
        return;

    if object_id(@fn_query_builder) is not null
    begin
        declare @query_builder nvarchar(max)
        declare @collations nvarchar(1000)

        set @collations = $(SchemaName).get_config('compare-collations')

        if len(trim(isnull(@collations, ''))) > 0
        begin
            set @query_builder = (
                select string_agg(N'set @query = isnull(@query, N'''') + ' + @fn_query_builder + N'(''' + trim([value]) + ''');', char(10))
                from string_split(@collations, N',')
            )

            if len(trim(isnull(@query_builder, ''))) > 0
                exec sp_executesql @query_builder, N'@query nvarchar(max) out', @query out
        end
    end
end
go