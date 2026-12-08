-- =============================================
-- $(SchemaName).column_exists
-- =============================================
-- Returns 1 if the specified column exists on a user table, 0 otherwise.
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
-- Dependens on:
--      $(SchemaName).column_info
-- =============================================
create or alter function $(SchemaName).column_exists
(
    @column $(SchemaName).object_name
)
returns bit
as
begin
    declare @object_id              int,
            @column_id              int,
            @db                     sysname,
            @table                  sysname,
            @column_name            sysname,
            @original_column_name   sysname;

    select top(1)
        @object_id              = p.[object_id],
        @db                     = p.[db],
        @table                  = p.[table_name],
        @column_id              = p.[column_id],
        @column_name            = p.[column_name],
        @original_column_name   = p.[original_column_name]
    from $(SchemaName).column_info(@column) p;

    -- Current database only
    if @db <> db_name()
        return 0;

    -- Object and column must exist
    if @object_id is null
        or @original_column_name is null
        or @column_name is null
        or @column_name <> @original_column_name
        or datalength(@column_name) <> datalength(@original_column_name)
        or @column_id is null
        return 0;

    -- For temp tables, parse_column_name returns schema = null and
    -- table = '#...'. Reject them (UDFs cannot access temp tables).
    if left(@table, 1) = N'#'   -- we can't support temp tables in a UDF, so reject them
        return 0;

    return 1;
end;
go