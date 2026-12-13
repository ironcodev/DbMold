-- =============================================
-- $(SchemaName).column_xml_info
-- =============================================
-- Returns a single row with xml information for a column,
-- or an empty result set if the column does not exist.
--
-- Returns table
-- (
--	    [is_xml]                          bit,
--	    [is_xml_document]                 bit,
--	    [xml_schema_collection_id]        int,
--	    [xml_schema_collection_name]      sysname,
--	    [xml_schema_collection_schema_id] int,
--	    [xml_schema_collection_schema_name] sysname,
-- )
--
-- Notes:
--   - does not support temp tables.
--
-- Depends on:
--      $(SchemaName).column_info
-- =============================================
create or alter function $(SchemaName).column_xml_info
(
    @column $(SchemaName).object_name
)
returns table
as
return
(
    select
        [is_xml]                          ,
        [is_xml_document]                 ,
        [xml_schema_collection_id]        ,
        [xml_schema_collection_name]      ,
        [xml_schema_collection_schema_id] ,
        [xml_schema_collection_schema_name]
    from $(SchemaName).column_info(@column)
);
go

create or alter function $(SchemaName).col_xml_info
(
    @column $(SchemaName).object_name
)
returns table
as
    return (select * from $(SchemaName).column_xml_info(@column));
go
