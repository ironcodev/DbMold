-- =============================================
-- $(SchemaName).column_type_info
-- =============================================
-- Returns a single row with type information for a column,
-- or an empty result set if the column does not exist.
--
-- Returns table
-- (
--        [type_name]               sysname,
--        [type_schema_id]          int,
--        [type_schema_name]        sysname,
--        [user_type_id]            int,
--        [system_type_id]          int,
--        [has_user_defined_type]   bit,
--        [has_assembly_type]       bit
-- )
--
-- Notes:
--   - does not support temp tables.
--
-- Depends on:
--      $(SchemaName).column_info
-- =============================================
create or alter function $(SchemaName).column_type_info
(
    @column $(SchemaName).object_name
)
returns table
as
return
(
    select
        [type],
        [type_name],
        [type_schema_id],
        [type_schema_name],
        [user_type_id],
        [system_type_id],
        [has_user_defined_type],
        [has_assembly_type]
    from $(SchemaName).column_info(@column)
);
go

create or alter function $(SchemaName).col_type_info
(
    @column $(SchemaName).object_name
)
returns table
as
    return (select * from $(SchemaName).column_type_info(@column));
go
