-- =============================================
-- $(SchemaName).sequence_exists
-- =============================================
-- Returns 1 if the specified SEQUENCE object exists in the current database,
-- 0 otherwise.
--
-- Input formats:
--   'Sequence'              -> dbo.Sequence (or the caller's default schema)
--   'Schema.Sequence'       -> Schema.Sequence
--   'Db.Schema.Sequence'    -> Db.Schema.Sequence
--   '[sales].[My.Sequence]' -> sales.[My.Sequence]
--
-- Notes:
--   - Never raises: an invalid, empty, temp, or other-database name yields 0.
--   - Only schema-scoped sequence objects are recognized. A table, view, or
--     stored procedure with the same name does not satisfy this predicate.
--   - Current database only. Sequences cannot be temporary objects, so a name
--     starting with '#' yields 0.
--
-- Depends on:
--      $(SchemaName).is_empty
--      $(SchemaName).sequence_info
-- =============================================
create or alter function $(SchemaName).sequence_exists
(
    @name $(SchemaName).object_name
)
returns bit
as
begin
    if $(SchemaName).is_empty(@name) = 1
        return 0;

    return case
        when exists (select 1 from $(SchemaName).sequence_info(@name))
            then 1
        else 0
    end;
end;
go

create or alter function $(SchemaName).seq_exists
(
    @name $(SchemaName).object_name
)
returns bit
as
begin
    return $(SchemaName).sequence_exists(@name);
end
go