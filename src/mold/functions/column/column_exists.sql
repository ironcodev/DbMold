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
    return
    (
        case when exists
        (
            select 1
            from $(SchemaName).column_info(@column) p
            where 1 = 1
                and [object_id] is not null
                and [original_column_name] is not null -- must be a column request, not a table request
                and [original_column_name] = [column_name]
                and datalength([original_column_name]) = datalength([column_name])  -- prevent [a] = [a ] equality
        ) then 1 else 0 end
    )
end;
go

create or alter function $(SchemaName).col_exists
(
    @column $(SchemaName).object_name
)
returns bit
as
begin
    return $(SchemaName).column_exists(@column);
end
go