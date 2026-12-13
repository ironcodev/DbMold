-- =============================================
-- $(SchemaName)._column_type
-- =============================================
-- Returns complete type name of a column together with its length,
--  precision, scale, or other supplimentary info.
--
-- Input formats:
--   'Table.Column'
--   'Schema.Table.Column'
--   'Db.Schema.Table.Column'
--   '[sales].[My.Table].[My.Column]'
--
-- Notes:
--   - does not support temp tables.
--
-- Example:
--      select $(SchemaName)._column_type('MyTable.MyColumn')
--   results:
--      'varchar(100)'
--      'decimal(10, 2)'
--      'nvarchar(max)'
--      'time(4)'
--      'datetime2(5)'
--
-- Dependens on:
--      $(SchemaName).string_max_length
-- =============================================
create or alter function $(SchemaName)._column_type
(
    @type_name                          sysname     ,
    @max_length                         int         ,
    @precision                          tinyint     ,
    @scale                              tinyint     ,
    @has_user_defined_type              bit         ,
    @type_schema_name                   sysname     ,
    @xml_schema_collection_id           int         ,
    @xml_schema_collection_name         sysname     ,
    @xml_schema_collection_schema_name  sysname     ,
    @is_xml_document                    bit
)
returns nvarchar(517)
as
begin
    declare @type_length nvarchar(35);

    if @type_name is null
        return null;

    if @has_user_defined_type = 1
        return quotename(@type_schema_name) + N'.' + quotename(@type_name);

    if @type_name = N'xml'
    begin
        if @xml_schema_collection_id is null
            return N'xml';

        return
            N'xml('
            + case when @is_xml_document = 1 then N'DOCUMENT ' else N'CONTENT ' end
            + quotename(@xml_schema_collection_schema_name)
            + N'.'
            + quotename(@xml_schema_collection_name)
            + N')';
    end;

    if @type_name in (N'char', N'varchar', N'nchar', N'nvarchar', N'binary', N'varbinary')
    begin
        if @max_length = -1
            set @type_length = N'(max)';
        else
            set @type_length = N'(' + convert(nvarchar(10), @max_length) + N')';

        return @type_name + @type_length;
    end;

    if @type_name in (N'decimal', N'numeric')
        return @type_name
            + N'(' + convert(nvarchar(3), @precision)
            + N',' + convert(nvarchar(3), @scale) + N')';

    if @type_name in (N'time', N'datetime2', N'datetimeoffset', N'float')
        return @type_name
            + N'(' + convert(nvarchar(3),
                case
                    when @type_name = N'float' then @precision
                    else @scale
                end
            ) + N')';

    return @type_name;
end;
go

