create or alter function $(SchemaName).index_filter_equals
(
    @a nvarchar(max),
    @b nvarchar(max)
)
returns bit
as
begin
    if @a is null or @b is null
        return case when @a is null and @b is null then 1 else 0 end;

    declare @na nvarchar(max) = $(SchemaName)._normalize_index_filter_for_compare(@a);
    declare @nb nvarchar(max) = $(SchemaName)._normalize_index_filter_for_compare(@b);

    return case when @na = @nb collate Latin1_General_BIN2 then 1 else 0 end;
end
go