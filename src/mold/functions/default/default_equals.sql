create or alter function $(SchemaName).default_equals
(
    @default_definition_a nvarchar(max),
    @default_definition_b nvarchar(max)
)
returns bit
as
begin
    if @default_definition_a is null or @default_definition_b is null
        return case when @default_definition_a is null and @default_definition_b is null then 1 else 0 end;

    declare @na nvarchar(max) = $(SchemaName)._normalize_default_for_compare(@default_definition_a);
    declare @nb nvarchar(max) = $(SchemaName)._normalize_default_for_compare(@default_definition_b);

    return case when @na = @nb collate Latin1_General_BIN2 then 1 else 0 end;
end
go

create or alter function $(SchemaName).def_equals
(
    @default_definition_a nvarchar(max),
    @default_definition_b nvarchar(max)
)
returns bit
as
begin
    return $(SchemaName).default_equals(@default_definition_a, @default_definition_b);
end
go