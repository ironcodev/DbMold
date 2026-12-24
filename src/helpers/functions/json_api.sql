create or alter function $(SchemaName).json_type_name
(
    @type tinyint
)
returns varchar(20)
as
begin
    return case @type
            when 0 then 'null'
            when 1 then 'string'
            when 2 then 'number'
            when 3 then 'bool'
            when 4 then 'array'
            when 5 then 'object'
        end
end
go

create or alter function $(SchemaName).json_bool
(
    @json nvarchar(max),
    @path nvarchar(4000)
)
returns bit
as
begin
    return case when json_value(@json, @path) is null then null
				when json_value(@json, @path) in ('true', '1') then 1 else 0 end;
end
go

create or alter function $(SchemaName).json_byte
(
    @json nvarchar(max),
    @path nvarchar(4000)
)
returns tinyint
as
begin
    return try_cast(json_value(@json, @path) as tinyint);
end
go

create or alter function $(SchemaName).json_int16
(
    @json nvarchar(max),
    @path nvarchar(4000)
)
returns smallint
as
begin
    return try_cast(json_value(@json, @path) as smallint);
end
go

create or alter function $(SchemaName).json_int32
(
    @json nvarchar(max),
    @path nvarchar(4000)
)
returns int
as
begin
    return try_cast(json_value(@json, @path) as int);
end
go

create or alter function $(SchemaName).json_int
(
    @json nvarchar(max),
    @path nvarchar(4000)
)
returns int
as
begin
    return try_cast(json_value(@json, @path) as int);
end
go

create or alter function $(SchemaName).json_int64
(
    @json   nvarchar(max),
    @path   nvarchar(4000)
)
returns bigint
as
begin
    return try_cast(json_value(@json, @path) as bigint);
end
go

-- =============================================================================
-- json_item
-- -----------------------------------------------------------------------------
-- Returns the element at position @index from a JSON array. If @json is not
-- a JSON array, or @index is out of range, returns NULL.
-- The returned value preserves its JSON type (object/array/scalar).
-- =============================================================================
create or alter function $(SchemaName).json_item
(
    @json  nvarchar(max),
    @index int
)
returns nvarchar(max)
as
begin
    declare @result nvarchar(max);

    if $(SchemaName).is_json_array(@json) = 0
        return null;

    select @result = j.[value]
    from openjson(@json) as j
    where j.[key] = cast(@index as nvarchar(20));

    return @result;
end
go

create or alter function $(SchemaName).json_float
(
    @json nvarchar(max),
    @path nvarchar(4000)
)
returns float
as
begin
    return try_cast(json_value(@json, @path) as float);
end
go

create or alter function $(SchemaName).json_exists
(
    @json nvarchar(max),
    @path nvarchar(4000)
)
returns bit
as
begin
    return case when json_value(@json, @path) is null then 0 else 1 end;
end
go