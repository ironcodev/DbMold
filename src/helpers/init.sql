create or alter function m.json_array_equals
(
    @JsonArray1 nvarchar(max),
    @JsonArray2 nvarchar(max),
    @case_sensitive bit = 0
)
returns bit
as
begin
    return (0)
end
go
create or alter function m.json_object_equals
(
    @Json1 nvarchar(max),
    @Json2 nvarchar(max),
    @case_sensitive bit = 0
)
returns bit
as
begin
    return (0)
end
go
create or alter function m.json_equals
(
    @Json1 nvarchar(max),
    @Json2 nvarchar(max),
    @case_sensitive bit = 0
)
returns bit
as
begin
    return (0)
end
go
