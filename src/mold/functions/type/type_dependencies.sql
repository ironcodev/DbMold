-- =============================================
-- $(SchemaName).type_dependencies
-- =============================================
-- Returns list of entities that depennd on a given type.
--
-- Returned table:
-- (
--      schema_name     sysname,
--      entity_name     sysname,
--      type            sysname
-- )
--
-- Depends on: nothing
-- =============================================
create or alter function $(SchemaName).type_dependencies
(
	@type nvarchar(150)
)
returns table
as
return
(
    select
        schema_name = object_schema_name(sed.referencing_id),
        entity_name = OBJECT_NAME(sed.referencing_id),
        type = o.type_desc
    from            sys.sql_expression_dependencies sed
        inner join  sys.objects                     o on sed.referencing_id = o.object_id
        inner join  $(SchemaName).parse_type(@type) u on sed.referenced_entity_name = u.type_name and sed.referenced_schema_name = u.type_schema
    where sed.referenced_class_desc = 'TYPE'
);

go

create or alter function $(SchemaName).type_deps
(
	@type nvarchar(150)
)
returns table
as
    return (select * from $(SchemaName).type_dependencies(@type));
go