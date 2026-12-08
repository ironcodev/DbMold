-- =============================================
-- $(SchemaName).type_exists
-- =============================================
-- Returns 1 if a user-defined TYPE exists in the current database with the
-- resolved schema and name, 0 otherwise.
--
-- A user-defined type is an alias type, a table type, or a CLR user type.
-- System types (for example int) never satisfy this predicate. A table,
-- view, or stored procedure with the same name does not satisfy it either.
--
-- Input formats:
--   'Type'              -> dbo.Type (or the caller's default schema)
--   'Schema.Type'       -> Schema.Type
--   'Db.Schema.Type'    -> Db.Schema.Type
--   '[sales].[My.Type]' -> sales.[My.Type]
--
-- Returns:
--   1  a matching user-defined type exists in the current database
--   0  otherwise
--
-- Notes:
--   - Never raises: an invalid, empty, temp, or other-database name yields 0.
--   - A missing schema yields 0.
--   - Current database only. Types are schema-scoped objects and cannot be
--     temporary, so a name starting with '#' yields 0.
--
-- Depends on:
--      $(SchemaName).parse_table_name
--
-- Examples:
--   select $(SchemaName).type_exists(N'phone_number');        -- 1
--   select $(SchemaName).type_exists(N'sales.money_amount');  -- 1
--   select $(SchemaName).type_exists(N'int');                 -- 0
-- =============================================
create or alter function $(SchemaName).type_exists
(
    @name $(SchemaName).object_name
)
returns bit
as
begin
    if @name is null
        return 0;

    declare
        @db     sysname,
        @schema sysname,
        @type   sysname,
        @column sysname;

    select
        @db     = p.[db],
        @schema = p.[schema],
        @type   = p.[table],
        @column = p.[column]
    from $(SchemaName).parse_table_name(@name) p;

    if @type is null or @schema is null or @column is not null
        return 0;

    if @db is null
        set @db = db_name();

    if @db <> db_name()
       or left(@type, 1) = N'#'
        return 0;

    return case
        when exists
        (
            select 1
            from            sys.types   t
                inner join  sys.schemas s on s.[schema_id] = t.[schema_id]
            where t.[is_user_defined] = 1
              and t.[name] = @type
              and s.[name] = @schema
        )
            then 1
        else 0
    end;
end;
go
