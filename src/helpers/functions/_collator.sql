create or alter function $(SchemaName)._collator(@arg sysname, @collation_short_name sysname)
returns nvarchar(256)
as
begin
    return
    (
        case when @collation_short_name = 'bin-ci'
            then 'upper(' + @arg + ')'
            else @arg
        end
    );
end
go