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
-- Depends on:
--      $(SchemaName).column_info
-- =============================================
CREATE OR ALTER FUNCTION $(SchemaName).column_xml_info
(
    @column $(SchemaName).object_name
)
RETURNS TABLE
AS
RETURN
(
    SELECT
        [is_xml]                          ,
        [is_xml_document]                 ,
        [xml_schema_collection_id]        ,
        [xml_schema_collection_name]      ,
        [xml_schema_collection_schema_id] ,
        [xml_schema_collection_schema_name]
    FROM $(SchemaName).column_info(@column)
);
GO