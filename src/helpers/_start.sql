create or alter function $(SchemaName).json_array_equals
(
    @JsonArray1 nvarchar(max),
    @JsonArray2 nvarchar(max),
    @prop_collation sysname,
    @value_collation sysname
)
returns bit
as
begin
    return (0)
end
go
create or alter function $(SchemaName).json_object_equals
(
    @Json1 nvarchar(max),
    @Json2 nvarchar(max),
    @prop_collation sysname,
    @value_collation sysname
)
returns bit
as
begin
    return (0)
end
go
create or alter function $(SchemaName).json_equals
(
    @Json1 nvarchar(max),
    @Json2 nvarchar(max),
    @prop_collation sysname,
    @value_collation sysname
)
returns bit
as
begin
    return (0)
end
go
