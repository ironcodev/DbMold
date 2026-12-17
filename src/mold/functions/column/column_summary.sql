-- =============================================
-- $(SchemaName).column_summary
-- =============================================
-- Returns summarized information for the given column
--
-- Input formats:
--   'Table.Column'                  -> dbo.Table.Column
--   'Schema.Table.Column'           -> Schema.Table.Column
--   'Db.Schema.Table.Column'        -> Db.Schema.Table.Column
--   '[sales].[My.Table].[My.Column]'-> sales.[My.Table].[My.Column]
--
-- Notes:
--   - does not support temp tables.
--
-- Returned table:
-- (
--      [column_id]     int,
--      [pk]            bit,
--      [fk]            bit,
--      [name]          sysname,
--      [type]          nvarchar(517),  -- e.g. 'varchar(100)', 'decimal(10,2)', etc.
--      [max_length]    int,
--      [length]        int,
--      [nullable]      bit,
--      [identity]      bit,
--      [computed]      bit,
--      [persisted]     bit,
--      [sparse]        bit,
--      [filestream]    bit,
--      [xml]           bit,
--      [default]       bit,
--      [formula]       nvarchar(max),
--      [description]   nvarchar(max),
--      [parent]        nvarchar(max)
-- )
--
-- Dependens on:
--      $(SchemaName).column_info
-- =============================================
create or alter function $(SchemaName).column_summary
(
    @column $(SchemaName).object_name
)
returns table
as
return
(
    select
        [column_id]     = c.column_id,
        [pk]            = c.is_primary_key,
        [fk]            = cast(case when c.[parent_column] is null then 0 else 1 end as bit),
        [name]          = c.column_name,
        [type]          = $(SchemaName).column_type
        (
                     quotename(c.schema_name)
            + N'.' + quotename(c.table_name)
            + N'.' + quotename(c.column_name)
        ),
        [max_length]    = c.[max_length],
        [length]        = c.[length],
        [nullable]      = c.is_nullable,
        [identity]      = c.is_identity,
        [computed]      = c.is_computed,
        [persisted]     = c.is_persisted,
        [sparse]        = c.is_sparse,
        [filestream]    = c.is_filestream,
        [xml]           = c.is_xml,
        [default]       = $(SchemaName)._normalize_default_for_compare(c.default_value),
        [formula]       = $(SchemaName)._normalize_computed_definition_for_compare(c.computed_definition),
        [description]   = c.column_description,
        [parent]        = c.parent_column
    from $(SchemaName).column_info(@column) c
);
go

create or alter function $(SchemaName).col_summary
(
    @column $(SchemaName).object_name
)
returns table
as
    return (select * from $(SchemaName).column_summary(@column));
go
