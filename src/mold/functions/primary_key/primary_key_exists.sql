-- =============================================
-- $(SchemaName).primary_key_exists
-- =============================================
--    Description:
--        Determines whether the specified table has a primary key whose
--        complete column list matches the supplied columns in the same order.
--
--    Input:
--        @name - A table-and-column specification accepted by parse_column_names.
--                Examples:
--                    N'dbo.Users.Id'
--                    N'dbo.UserRoles(UserId,RoleId)'
--
--    Returns:
--        bit
--            1 - The table's primary key contains exactly the supplied columns,
--                in the supplied order.
--            0 - The table does not exist, has no primary key, the supplied
--                columns do not exactly match its primary key, the input is
--                invalid, or the specification refers to another database.
--
--    Notes:
--        - Uses parse_column_names to parse the input.
--        - Checks metadata in the current database only. A scalar UDF cannot
--          use dynamic SQL to inspect an arbitrary database.
--        - Composite-key column order is significant.
--        - A partial or superset column list is not considered a match.
--
-- Depends on:
--      $(SchemaName).is_empty
--      $(SchemaName).parse_column_names
-- =============================================
create or alter function $(SchemaName).primary_key_exists
(
    @name nvarchar(1000)
)
returns bit
as
begin
    if $(SchemaName).is_empty(@name) = 1
        return 0;

    declare
        @db             sysname,
        @schema         sysname,
        @table          sysname,
        @object_id      int,
        @column_count   int;

    declare @columns table
    (
        [object_id] int,
        [db]        sysname,
        [schema]    sysname,
        [table]     sysname,
        [column]    sysname,
        [ord]       int
    );

    insert into @columns
    (
        [object_id],
        [db],
        [schema],
        [table],
        [column],
        [ord]
    )
    select
        [object_id],
        [db],
        [schema],
        [table],
        [column],
        [ord]
    from $(SchemaName).parse_column_names(@name);

    select top (1)
        @object_id  = [object_id],
        @db         = [db],
        @schema     = [schema],
        @table      = [table]
    from @columns;

    select @column_count = count(*) from @columns;

    -- A valid specification must identify a database, schema, table,
    -- and at least one column.
    if @column_count = 0 or @db is null or @schema is null or @table is null
        return 0;

    -- Scalar UDFs cannot use dynamic SQL to inspect another database.
    if @db <> db_name()
        return 0;

    if @object_id is null
        return 0;

    /*
        Match a primary-key constraint only when:
          1. Its number of key columns equals the requested column count.
          2. Every requested column matches the key column at the same
             ordinal position.

        The second condition uses a double not exists so that every
        requested column must have a corresponding key column.
    */
    if exists
    (
        select 1
        from sys.key_constraints kc
        where kc.parent_object_id = @object_id
          and kc.type = N'PK'
          and
          (
              select count(*)
              from sys.index_columns ic
              where ic.object_id = kc.parent_object_id
                and ic.index_id = kc.unique_index_id
                and ic.key_ordinal > 0
          ) = @column_count
          and not exists
          (
              select 1
              from @columns requested
              where not exists
              (
                  select 1
                  from sys.index_columns ic
                  inner join sys.columns c
                      on c.object_id = ic.object_id
                     and c.column_id = ic.column_id
                  where ic.object_id = kc.parent_object_id
                    and ic.index_id = kc.unique_index_id
                    and ic.key_ordinal = requested.[ord]
                    and c.name = requested.[column]
              )
          )
    )
        return 1;

    return 0;
end
go

create or alter function $(SchemaName).pk_exists
(
    @name nvarchar(1000)
)
returns bit
as
begin
    return $(SchemaName).primary_key_exists(@name);
end
go