create or alter function $(SchemaName)._json_split_path
(
    @path nvarchar(4000)
)
returns table
as
return
(
    select
        segment        = seg.s,
        is_array_index = case when left(seg.s, 1) = N'[' then 1 else 0 end,
        array_index    = case when left(seg.s, 1) = N'[' then try_cast(substring(seg.s, 2, len(seg.s) - 2) as int) else null end,
        rest           = case when dot.pos is null then null else substring(p.norm, dot.pos + 1, len(p.norm) - dot.pos) end
    from
        (select norm = case when @path like N'$.%' then substring(@path, 3, len(@path) - 2) else @path end) as p
    cross apply
        (select pos = charindex(N'.', p.norm)) as dot
    cross apply
        (select pos = charindex(N'[', p.norm)) as brk
    cross apply
        (select first_delim = case
            when dot.pos = 0 then brk.pos
            when brk.pos = 0 then dot.pos
            else case when dot.pos < brk.pos then dot.pos else brk.pos end
        end) as fd
    cross apply
        (select s = case when fd.first_delim = 0 then p.norm
                         else substring(p.norm, 1, fd.first_delim - 1) end) as seg
);
go

create or alter function $(SchemaName)._json_normalize_path
(
    @path nvarchar(4000)
)
returns nvarchar(4000)
as
begin
    declare @p nvarchar(4000) = case when @path like N'$.%' then substring(@path, 3, len(@path) - 2) else @path end;
    declare @pos int = charindex(N'[', @p);

    while @pos > 0
    begin
        if @pos > 1 and substring(@p, @pos - 1, 1) <> N'.'
        begin
            set @p = stuff(@p, @pos, 0, N'.');
            set @pos = @pos + 1;
        end
        set @pos = charindex(N'[', @p, @pos + 1);
    end

    -- collapse leading dot if the path started with '['
    if left(@p, 1) = N'.'
        set @p = substring(@p, 2, len(@p) - 1);

    return @p;
end
go

create or alter function $(SchemaName)._json_split_path
(
    @norm nvarchar(4000)
)
returns table
as
return
(
    select
        segment        = seg.s,
        is_array_index = case when left(seg.s, 1) = N'[' then 1 else 0 end,
        array_index    = case when left(seg.s, 1) = N'['
                              then try_cast(substring(seg.s, 2, len(seg.s) - 2) as int)
                              else null end,
        rest           = case when dot.pos = 0 then null
                              else substring(@norm, dot.pos + 1, len(@norm) - dot.pos) end
    from
        (select pos = charindex(N'.', @norm)) as dot
    cross apply
        (select s = case when dot.pos = 0 then @norm
                         else substring(@norm, 1, dot.pos - 1) end) as seg
);
go

-- =============================================================================
-- json_string
-- -----------------------------------------------------------------------------
-- Extracts a scalar string value from a JSON document at the given path,
-- returning nvarchar(max) so values exceeding 4000 characters are preserved.
--
-- Supported path syntax:
--   - Top-level property:       $.name
--   - Nested object properties: $.address.city.zip
--   - Array indices:            $.items[0].name, $.matrix[1][2]
--   - Leading "$." is optional; "name" and "$.name" are equivalent.
-- =============================================================================
create or alter function $(SchemaName).json_string_legacy
(
    @json nvarchar(max),
    @path nvarchar(4000)
)
returns nvarchar(max)
as
begin
    declare @result       nvarchar(max);
    declare @norm         nvarchar(max);
    declare @segment      nvarchar(max);
    declare @rest         nvarchar(max);
    declare @is_array_index bit;
    declare @array_index  int;
    declare @current      nvarchar(max) = @json;
    declare @current_type int = null;  -- OPENJSON type of @current

    set @norm = $(SchemaName)._json_normalize_path(@path);

    while 1 = 1
    begin
        select
            @segment        = s.segment,
            @is_array_index = s.is_array_index,
            @array_index    = s.array_index,
            @rest           = s.rest
        from $(SchemaName)._json_split_path(@norm) as s;

        -- cannot descend into a scalar
        if @current_type in (0, 1, 2, 3)
            return null;

        if @is_array_index = 1
        begin
            declare @elem nvarchar(max);
            declare @elem_type int;
            select @elem = j.[value], @elem_type = j.[type]
            from openjson(@current) as j
            where j.[key] = cast(@array_index as nvarchar(20));

            set @current = @elem;
            set @current_type = @elem_type;
        end
        else
        begin
            declare @next nvarchar(max);
            declare @next_type int;
            select @next = j.[value], @next_type = j.[type]
            from openjson(@current) as j
            where j.[key] = @segment;

            set @current = @next;
            set @current_type = @next_type;
        end

        if @current is null
            return null;

        if @rest is null
        begin
            if @current_type in (4, 5)  -- array, object
                return null;

            if @current_type = 0
                return null;

            return @current;
        end

        set @norm = @rest;
    end

    return @result;
end
go

declare @is_sql_server_2025_up bit =
    case when $(SchemaName)._minimum_supported_server() >= 2025 then 1 else 0 end

declare @_json_string_query nvarchar(max) = N'
-- =============================================================================
-- json_string
-- -----------------------------------------------------------------------------
-- Extracts a scalar string value from a JSON document at the given path,
-- returning nvarchar(max) so values exceeding 4000 characters are preserved.
--
-- Supported path syntax:
--   - Top-level property:       $.name
--   - Nested object properties: $.address.city.zip
--   - Array indices:            $.items[0].name, $.matrix[1][2]
--   - Leading "$." is optional; "name" and "$.name" are equivalent.
--
-- Limitations:
--   - Only scalar values are returned. If the path resolves to an object or
--     array, the function returns NULL.
--   - Property names containing a literal ''.'' or ''['' cannot be addressed,
--     because the path is split on those characters.
--   - Negative or non-numeric array indices are treated as no-match (NULL).
--   - Returns NULL if the path does not exist, or if the path attempts to
--     descend past a scalar value.
--   - Recursive scalar UDF: not inlineable. Each recursion level performs a
--     full OPENJSON scan of the current sub-document. Avoid in high-frequency
--     queries over large JSON documents.
--
-- Version behavior:
--   - On SQL Server 2025+, dispatches to json_value(@json, @path RETURNING
--     nvarchar(max)).
--   - On older versions, dispatches to json_string_legacy, which walks the
--     JSON object graph segment by segment using OPENJSON.
-- =============================================================================
create or alter function $(SchemaName).json_string
(
    @json nvarchar(max),
    @path nvarchar(4000)
)
returns nvarchar(max)
as
begin' +
    case when @is_sql_server_2025_up = 1 then N'
    return json_value(@json, @path returning nvarchar(max));'
    else N'
    return $(SchemaName).json_string_legacy(@json, @path);' end + N'
end'

exec(@_json_string_query)
go