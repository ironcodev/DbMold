-- =============================================
-- $(SchemaName).unique_constraint_exists
-- =============================================
-- Returns 1 if the table has a UNIQUE CONSTRAINT matching the given filters,
-- 0 otherwise.
--
-- Signature:
--   create or alter function $(SchemaName).unique_constraint_exists
--   (
--       @table      $(SchemaName).object_name,
--       @definition nvarchar(max) = null,
--       @name       sysname = null
--   )
--   returns bit
--
-- @table accepts the same forms as index_info/table_exists:
--   'Table', 'Schema.Table', 'Db.Schema.Table', '[sales].[My.Table]'.
--
-- @definition (optional) is a JSON array of key columns, e.g. N'["Code"]'.
--   Each entry is a plain name (ascending) or an object
--   {"name":"...","sort":"asc"|"desc"}. Parsed only via _index_column_info.
-- @name (optional) is a unique-constraint name.
--
-- Filters:
--   @definition only  -> 1 if any unique constraint has exactly those key
--                        columns, in that order and direction.
--   @name only        -> 1 if a unique constraint with that name exists.
--   both              -> 1 if a unique constraint matches BOTH filters.
--   neither           -> 1 if the table has at least one unique constraint.
--
--   Input                          Result
--   @table null/empty              0
--   table does not exist           0
--   no unique constraint matches   0
--
-- Examples:
--   $(SchemaName).unique_constraint_exists(N'dbo.Users', null, N'UQ_Users_Email')
--   $(SchemaName).unique_constraint_exists(N'dbo.Users', N'["Email"]', null)
--   $(SchemaName).unique_constraint_exists(N'sales.Products', N'[{"name":"Code","sort":"desc"}]', null)
--   $(SchemaName).unique_constraint_exists(N'dbo.Users', null, null)
--
-- Notes:
--   - Never raises: an unparsable @definition yields 0, and an invalid sort
--     order simply fails the match (sort_order_valid is not checked).
--   - Only constraints with sys.key_constraints.type = 'UQ' are considered;
--     a plain unique INDEX (is_unique_constraint = 0) never satisfies this
--     predicate.
--   - Current database only: a scalar UDF cannot use dynamic SQL to inspect
--     another database, so a specification for another database yields 0.
--     Temp tables (#t) therefore always yield 0.
--   - Composite-key column order is significant; a partial or superset
--     column list is not a match.
--
-- Depends on:
--      $(SchemaName).is_empty
--      $(SchemaName).parse_table_name
--      $(SchemaName)._index_column_info
-- =============================================
create or alter function $(SchemaName).unique_constraint_exists
(
    @table      $(SchemaName).object_name,
    @definition nvarchar(max) = null,
    @name       sysname = null
)
returns bit
as
begin
    if $(SchemaName).is_empty(@table) = 1
        return 0;

    declare
        @object_id     int,
        @db            sysname,
        @schema        sysname,
        @table_name    sysname,
        @column_count  int,
        @result        bit = 0;

    declare @table_info table
    (
        [object_id] int,
        [db]        sysname,
        [schema]    sysname,
        [table]     sysname
    );

    declare @columns table
    (
        [ord]        int,
        [column]     sysname,
        [sort_order] nvarchar(20)
    );

    insert into @table_info
    (
        [object_id],
        [db],
        [schema],
        [table]
    )
    select
        top (1)
        [object_id],
        [db],
        [schema],
        [table]
    from $(SchemaName).parse_table_name(@table);

    select top (1)
        @object_id  = [object_id],
        @db         = [db],
        @schema     = [schema],
        @table_name = [table]
    from @table_info;

    if @db is null or @schema is null or @table_name is null
        return 0;

    -- Scalar UDFs cannot use dynamic SQL to inspect another database.
    if @db <> db_name()
        return 0;

    if @object_id is null
        return 0;

    /*
        Temp-table object ids are allocated in tempdb, so the current database
        catalogs can never match them. (parse_table_name would also have kept
        @db = 'tempdb', but the "@db <> db_name()" gate above returns 0 first.)
    */
    declare @is_temp bit = case when @db = N'tempdb' then 1 else 0 end;

    -- An unparsable @definition yields 0; the empty string is treated as
    -- "no definition filter".
    if @definition is not null and ltrim(rtrim(@definition)) <> N''
    begin
        if isjson(@definition) = 0
            return 0;

        insert into @columns
        (
            [ord],
            [column],
            [sort_order]
        )
        select
            cast(j.[key] as int),
            c.[name],
            c.sort_order
        from openjson(@definition) j
        cross apply $(SchemaName)._index_column_info(j.[value]) c;

        select @column_count = count(*) from @columns;
    end

    -- An empty definition array cannot match any constraint.
    if @definition is not null and ltrim(rtrim(@definition)) <> N'' and isnull(@column_count, 0) = 0
        return 0;

    /*
        Match a unique constraint only when:
          1. Its number of key columns equals the requested column count.
          2. Every requested column matches the key column at the same
             ordinal position and direction.

        The second condition uses a double not exists so that every
        requested column must have a corresponding key column.

        An invalid sort order is compared as a raw value and therefore
        matches nothing instead of raising.
    */
    set @result = case
        when exists
        (
            select 1
            from sys.key_constraints kc
            where kc.parent_object_id = @object_id
              and kc.type = N'UQ'
              and (@name is null or kc.name = @name)
              and @is_temp = 0
              and (@column_count is null
                   or
                   (
                       select count(*)
                       from sys.index_columns ic
                       where ic.object_id = kc.parent_object_id
                         and ic.index_id = kc.unique_index_id
                         and ic.key_ordinal > 0
                   ) = @column_count)
              and (@column_count is null
                   or not exists
                   (
                       select 1
                       from @columns requested
                       where not exists
                       (
                           select 1
                           from sys.index_columns ic
                           inner join sys.columns c
                               on  c.object_id  = ic.object_id
                              and  c.column_id  = ic.column_id
                           where ic.object_id  = kc.parent_object_id
                             and ic.index_id   = kc.unique_index_id
                             and ic.key_ordinal = requested.[ord]
                             and c.name         = requested.[column]
                             and cast(case when ic.is_descending_key = 1 then N'DESC' else N'ASC' end as nvarchar(20)) = requested.[sort_order]
                       )
                   ))
        )
            then 1
        else 0
    end;

    return @result;
end
go
