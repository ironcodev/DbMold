-- =============================================
-- $(SchemaName).foreign_key_exists
-- =============================================
-- Returns 1 if specified a foreign key relationship exists
-- based on the given @fk_column and @pk_column.
--
-- for composite foreign keys, columns should be enclosed between
-- paranthesis after table name.
--
-- Notes:
--   - does not support temp tables.
--
-- Examples:
--    single column fk:
--       if $(SchemaName).foreign_key_exists('OrderDetails.OrderId', 'Orders.Id')
--           print 'fk exists'
--
--    composite (multiple column) fk:
--       if $(SchemaName).foreign_key_exists('UserRole_History(UserId,RoleId)', 'UserRoles(UserId,RoleId)')
--           print 'fk exists'
--
-- Depends on:
--      $(SchemaName).is_empty
--      $(SchemaName).parse_column_names
-- =============================================
create or alter function $(SchemaName).foreign_key_exists
(
    @fk_column nvarchar(2000),
    @pk_column nvarchar(2000)
)
returns bit
as
begin
    if      $(SchemaName).is_empty(@fk_column) = 1
        or  $(SchemaName).is_empty(@pk_column) = 1
        return 0;

    declare @fk table
    (
        [object_id] int,
        [db]        sysname,
        [schema]    sysname,
        [table]     sysname,
        [column]    sysname,
        [ord]       int
    );

    declare @pk table
    (
        [object_id] int,
        [db]        sysname,
        [schema]    sysname,
        [table]     sysname,
        [column]    sysname,
        [ord]       int
    );

    insert into @fk ([object_id], [db], [schema], [table], [column], ord)
    select [object_id], [db], [schema], [table], [column], [ord]
    from $(SchemaName).parse_column_names(@fk_column);

    insert into @pk ([object_id], [db], [schema], [table], [column], ord)
    select [object_id], [db], [schema], [table], [column], [ord]
    from $(SchemaName).parse_column_names(@pk_column);

    if not exists (select 1 from @fk) or not exists (select 1 from @pk)
        return 0;

    declare @fk_count int = (select count(*) from @fk);
    declare @pk_count int = (select count(*) from @pk);

    if @fk_count <> @pk_count
        return 0;

    declare @fk_table_id int, @fk_db sysname, @fk_schema sysname, @fk_table sysname;
    declare @pk_table_id int, @pk_db sysname, @pk_schema sysname, @pk_table sysname;

    select top (1)
        @fk_table_id = [object_id], @fk_db = [db], @fk_schema = [schema], @fk_table = [table]
    from @fk;

    select top (1)
        @pk_table_id = [object_id], @pk_db = [db], @pk_schema = [schema], @pk_table = [table]
    from @pk;

    declare @current_db sysname = db_name()

    if @fk_db <> @current_db or @pk_db <> @current_db
        return 0;

    if @fk_table_id is null or @pk_table_id is null
        return 0;

    return case
        when exists 
        (
            select 1
            from            sys.foreign_key_columns fkc
                inner join  sys.foreign_keys        fk      on fk.object_id     = fkc.constraint_object_id
                inner join  sys.columns             fk_col  on fk_col.object_id = fkc.parent_object_id      and fk_col.column_id = fkc.parent_column_id
                inner join  sys.columns             pk_col  on pk_col.object_id = fkc.referenced_object_id  and pk_col.column_id = fkc.referenced_column_id
                inner join  @fk                     f       on f.ord            = fkc.constraint_column_id  and f.[column] = fk_col.name
                inner join  @pk                     p       on p.ord            = fkc.constraint_column_id  and p.[column] = pk_col.name
            where fkc.parent_object_id = @fk_table_id and fkc.referenced_object_id = @pk_table_id
            group by fk.object_id
            having count(*) = @fk_count
        ) then 1
        else 0
    end;
end;
go

create or alter function $(SchemaName).fk_exists
(
    @fk_column nvarchar(2000),
    @pk_column nvarchar(2000)
)
returns bit
as
begin
    return $(SchemaName).foreign_key_exists(@fk_column, @pk_column);
end
go