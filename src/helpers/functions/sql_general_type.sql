create or alter function $(SchemaName).sql_general_type(@type sysname)
returns varchar(10)
as
begin
    declare @open_par_index int = charindex('(', @type)
    declare @base_type sysname = case when @open_par_index > 0 then left(@type, @open_par_index - 1) else @type end;

    declare @is_table_type bit

    select
        @is_table_type  = u.is_table_type,
        @base_type      = case when u.is_user_defined = 1 then s.name else u.name end
    from            sys.types u
        left join   sys.types s on u.system_type_id = s.user_type_id
    where u.name = @base_type and u.is_assembly_type = 0; -- Exclude CLR types

    return case
        when @is_table_type = 1
            then 'array'
        -- string
        when @base_type in ('char','varchar','nchar','nvarchar','text','ntext','sysname', 'xml', 'sysname')
            then 'string'
        -- number
        when @base_type in ('int','bigint','smallint','tinyint','decimal','numeric',
                           'float','real','money','smallmoney')
            then 'number'
        -- boolean
        when @base_type = 'bit'
            then 'bool'
        -- date
        when @base_type in ('date','datetime','datetime2','datetimeoffset', 'smalldatetime')
            then 'date'
        -- time
        when @base_type = 'time'
            then 'time'
        -- binary
        when @base_type in ('binary','varbinary','image','timestamp','rowversion')
            then 'byte[]'
        -- other types that can be represented as strings
        when @base_type in ('uniqueidentifier')
            then 'guid'
        -- object
        when @base_type = 'sql_variant'
            then 'object'
        else '?'
    end
end
go
