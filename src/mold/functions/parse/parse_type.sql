-- =============================================
-- $(SchemaName).parse_type
-- =============================================
-- Parses a T-SQL type declaration string and returns a single row of
-- normalized metadata describing the type. Intended as the single
-- source of truth for type resolution inside create_column (and any
-- other helper that needs to reason about a column's declared type).
--
-- Accepts (whitespace- and bracket-tolerant):
--   'int'
--   'varchar(100)'
--   'nvarchar(max)'
--   'decimal(18,2)'
--   'datetime2(7)'
--   'uniqueidentifier'
--   '[dbo].[MyUdt]'
--   'varchar(100)?'   -- is_nullable
--
-- Returns one row with:
--   base_type_name, type_schema, type_name, normalized_type,
--   args, arg1, arg2,
--   system_type_id, user_type_id, type_schema_id,
--   is_user_defined, is_table_type, is_assembly_type, collation_name,
--   is_max, char_length, byte_length, precision, scale, fractional_scale,
--   is_valid, validation_error, is_nullable
--
-- Notes:
--   - char_length is in CHARACTERS for nchar/nvarchar and BYTES otherwise.
--   - byte_length matches what sys.columns.max_length would store
--     (-1 for max); use it when comparing against column_info.max_length.
--   - is_valid = 0 when the base type is unknown, arguments are malformed,
--     or the type is a user-defined table type. Callers should throw
--     using validation_error verbatim.
--
-- Depends on: nothing
-- =============================================
create or alter function $(SchemaName).parse_type
(
    @type nvarchar(4000)
)
returns table
as
return
(
    with
    trimmed as
    (
        select value = trim(@type)
    ),
    src as
    (
        select
            cleaned = case
                        when right(t.value, 1) = '?' then
                            left(t.value, len(t.value) - 1)
                        else t.value
                    end,
            is_nullable = case when right(t.value, 1) = '?' then 1 else 0 end
        from trimmed as t
    ),
    split as
    (
        select
            base_name = ltrim(rtrim(
                            case when charindex(N'(', s.cleaned) > 0
                                 then left(s.cleaned, charindex(N'(', s.cleaned) - 1)
                                 else s.cleaned end)),
            args      = case
                            when charindex(N'(', s.cleaned) > 0
                                 and right(s.cleaned, 1) = N')'
                                then substring(s.cleaned,
                                               charindex(N'(', s.cleaned) + 1,
                                               len(s.cleaned) - charindex(N'(', s.cleaned) - 1)
                            else null
                        end
        from src as s
    ),
    norm as
    (
        select
            base_clean  = ltrim(rtrim(
                              case
                                  when PARSENAME(replace(replace(split.base_name, N'[', N''), N']', N''), 2) is not null
                                      then PARSENAME(replace(replace(split.base_name, N'[', N''), N']', N''), 1)
                                  else replace(replace(split.base_name, N'[', N''), N']', N'')
                              end)),
            schema_part = case
                              when PARSENAME(replace(replace(split.base_name, N'[', N''), N']', N''), 2) is not null
                                  then PARSENAME(replace(replace(split.base_name, N'[', N''), N']', N''), 2)
                              else null
                          end,
            args = split.args
        from split
    ),
    argsplit as
    (
        select
            n.base_clean,
            n.schema_part,
            n.args,
            p1 = case
                     when n.args is null then null
                     when charindex(N',', n.args) > 0
                         then ltrim(rtrim(left(n.args, charindex(N',', n.args) - 1)))
                     else ltrim(rtrim(n.args))
                 end,
            p2 = case
                     when n.args is null then null
                     when charindex(N',', n.args) > 0
                         then ltrim(rtrim(substring(n.args, charindex(N',', n.args) + 1, 4000)))
                     else null
                 end
        from norm as n
    ),
    resolved as
    (
        select
            a.base_clean,
            a.schema_part,
            a.args,
            a.p1,
            a.p2,
            t.system_type_id,
            t.user_type_id,
            t.name        as type_name,
            t.base_type,
            t.schema_id   as type_schema_id,
            t.is_user_defined,
            t.is_table_type,
            t.is_assembly_type,
            t.max_length,
            t.precision,
            t.scale,
            t.collation_name
        from argsplit as a
        outer apply
        (
            select top (1) t.*, s.name as base_type
            from sys.types as t
                left join sys.types s on t.system_type_id = s.user_type_id
            where t.name = a.base_clean
              and (a.schema_part is null or t.schema_id = schema_id(a.schema_part))
            order by
                t.is_user_defined ASC,
                case when a.schema_part is not null and t.schema_id = schema_id(a.schema_part) then 0 else 1 end,
                case when t.schema_id = schema_id(N'dbo') then 0 else 1 end
        ) as t
    ),
    interpreted as
    (
        select
            r.base_clean,
            r.schema_part,
            r.args,
            r.p1,
            r.p2,
            r.system_type_id,
            r.user_type_id,
            r.type_name,
            r.base_type,
            r.type_schema_id,
            r.is_user_defined,
            r.is_table_type,
            r.is_assembly_type,
            r.collation_name,

            is_max = case when lower(isnull(r.p1, N'')) = N'max' then 1 else 0 end,

            char_length =
                case
                    when r.type_name in (N'char', N'varchar', N'binary', N'varbinary') then
                        case
                            when lower(isnull(r.p1, N'')) = N'max' then -1
                            when r.p1 is not null then try_cast(r.p1 as int)
                            else 1                                  -- default length is 1
                        end
                    when r.type_name in (N'nchar', N'nvarchar') then
                        case
                            when lower(isnull(r.p1, N'')) = N'max' then -1
                            when r.p1 is not null then try_cast(r.p1 as int)
                            else 1                                  -- default length is 1 char
                        end
                    else null
                end,

            num_precision =
                case
                    when r.type_name in (N'decimal', N'numeric') then
                        case when r.p1 is not null then try_cast(r.p1 as int)
                             else r.precision end
                    when r.type_name in (N'tinyint', N'smallint', N'int', N'bigint',
                                         N'money', N'smallmoney', N'float', N'real',
                                         N'datetime', N'datetime2', N'datetimeoffset',
                                         N'time', N'bit')
                        then r.precision
                    else null
                end,

            num_scale =
                case
                    when r.type_name in (N'decimal', N'numeric') then
                        case when r.p2 is not null then try_cast(r.p2 as int)
                             when r.p1 is not null then 0
                             else r.scale end
                    when r.type_name in (N'datetime2', N'datetimeoffset', N'time') then
                        case when r.p1 is not null then try_cast(r.p1 as int)
                             else r.scale end
                    when r.type_name in (N'money', N'smallmoney') then r.scale
                    else null
                end,

            frac_scale =
                case
                    when r.type_name in (N'datetime2', N'datetimeoffset', N'time') then
                        case when r.p1 is not null then try_cast(r.p1 as int)
                             else r.scale end
                    else null
                end,

            byte_length =
                case
                    when r.type_name in (N'nchar', N'nvarchar') then
                        case
                            when lower(isnull(r.p1, N'')) = N'max' then -1
                            when r.p1 is not null then try_cast(r.p1 as int) * 2
                            else 2                                  -- 1 char = 2 bytes
                        end
                    when r.type_name in (N'char', N'varchar', N'binary', N'varbinary') then
                        case
                            when lower(isnull(r.p1, N'')) = N'max' then -1
                            when r.p1 is not null then try_cast(r.p1 as int)
                            else 1                                  -- default length is 1 byte
                        end
                    else r.max_length
                end,

            has_unknown_base_type =
                case when r.type_name is null then 1 else 0 end,

            has_bad_arg =
                case
                    when r.args is null then 0
                    when r.type_name in (N'char', N'varchar', N'nchar', N'nvarchar',
                                         N'binary', N'varbinary')
                         and not (lower(r.p1) = N'max'
                                  or (try_cast(r.p1 as int) is not null and try_cast(r.p1 as int) > 0))
                        then 1
                    when r.type_name in (N'decimal', N'numeric')
                         and (try_cast(r.p1 as int) is null
                              or try_cast(r.p1 as int) not between 1 and 38
                              or (r.p2 is not null and (try_cast(r.p2 as int) is null or try_cast(r.p2 as int) < 0))
                              or (r.p2 is not null and try_cast(r.p2 as int) > try_cast(r.p1 as int)))
                        then 1
                    when r.type_name in (N'datetime2', N'datetimeoffset', N'time')
                         and (try_cast(r.p1 as int) is null or try_cast(r.p1 as int) not between 0 and 7)
                        then 1
                    when r.type_name not in (N'char', N'varchar', N'nchar', N'nvarchar',
                                             N'binary', N'varbinary',
                                             N'decimal', N'numeric',
                                             N'datetime2', N'datetimeoffset', N'time')
                         and r.p1 is not null
                        then 1
                    else 0
                end,

            normalized_type =
                case
                    when r.type_name is null then null

                        when r.type_name in (N'char', N'varchar', N'binary', N'varbinary') then
                            r.type_name + N'('
                            + (case
                                when lower(isnull(r.p1, N'')) = N'max' then N'max'
                                when r.p1 is not null then r.p1
                                else N'1'
                            end)
                            + N')'

                    when r.type_name in (N'nchar', N'nvarchar') then
                        r.type_name + N'('
                        + (case
                               when lower(isnull(r.p1, N'')) = N'max' then N'max'
                               when r.p1 is not null then r.p1
                               else N'1'
                           end)
                        + N')'

                    when r.type_name in (N'decimal', N'numeric') then
                        r.type_name + N'('
                        + cast(isnull(try_cast(r.p1 as int), r.precision) as nvarchar(20))
                        + N','
                        + cast(isnull(try_cast(r.p2 as int), 0) as nvarchar(20))
                        + N')'

                    when r.type_name in (N'datetime2', N'datetimeoffset', N'time') then
                        r.type_name + N'('
                        + cast(isnull(try_cast(r.p1 as int), r.scale) as nvarchar(20))
                        + N')'

                    when r.is_user_defined = 1 and r.schema_part is not null then
                        quotename(r.schema_part) + N'.' + quotename(r.type_name)

                    else r.type_name
                end
        from resolved as r
    )
    select
        base_type_clean    = i.base_clean,
        type_schema        = i.schema_part,
        base_type_name     = i.base_type,
        type_name          = i.type_name,
        normalized_type    = i.normalized_type,
        args               = i.args,
        arg1               = i.p1,
        arg2               = i.p2,

        system_type_id     = i.system_type_id,
        user_type_id       = i.user_type_id,
        type_schema_id     = i.type_schema_id,
        is_user_defined    = i.is_user_defined,
        is_table_type      = i.is_table_type,
        is_assembly_type   = i.is_assembly_type,
        collation_name     = i.collation_name,

        is_max             = i.is_max,
        char_length        = i.char_length,
        byte_length        = i.byte_length,
        precision          = i.num_precision,
        scale              = i.num_scale,
        fractional_scale   = i.frac_scale,

        is_valid           = case
                                 when i.has_unknown_base_type = 1 then 0
                                 when i.has_bad_arg = 1 then 0
                                 when i.is_table_type = 1 then 0
                                 else 1
                             end,
        validation_error   =
            case
                when i.has_unknown_base_type = 1
                    then N'Unknown type name: ' + isnull(i.base_clean, N'(null)')
                when i.is_table_type = 1
                    then N'User-defined table types cannot be used as column types: ' + i.base_clean
                when i.has_bad_arg = 1
                    then N'Invalid argument(s) for type ' + i.base_clean + N': (' + isnull(i.args, N'') + N')'
                else null
            end,
        s.is_nullable
    from interpreted i, src s
);
go