create or alter function $(SchemaName).check_constraint_equals
(
    @a nvarchar(max),
    @b nvarchar(max)
)
returns bit
as
begin
    if @a is null or @b is null
        return case when @a is null and @b is null then 1 else 0 end;

    declare @na nvarchar(max) = $(SchemaName)._normalize_check_constraint_for_compare(@a);
    declare @nb nvarchar(max) = $(SchemaName)._normalize_check_constraint_for_compare(@b);

    return case when @na = @nb collate Latin1_General_BIN2 then 1 else 0 end;
end
go

create or alter function $(SchemaName).cc_equals
(
    @a nvarchar(max),
    @b nvarchar(max)
)
returns bit
as
begin
    return $(SchemaName).check_constraint_equals(@a, @b);
end
go