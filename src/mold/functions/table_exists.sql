-- =============================================
-- $(SchemaName).table_exists
-- =============================================
-- Returns 1 if the specified table exists, 0 otherwise.
--
-- Input formats:
--   'Products'             -> dbo.Products
--   'sales.Products'       -> sales.Products
--   'db.sales.Products'    -> db.sales.Products
--   '#tmp1'                -> tempdb..#tmp1
--   '##tmp2'               -> tempdb..##tmp2
--   '[sales].[My.Table]'   -> sales.[My.Table]
--
-- Unqualified names resolve to dbo (via parse_table_name).
-- Only user tables (type 'U') are recognized.
--
-- Depends on:
--      $(SchemaName).parse_table_name
-- =============================================
create or alter function $(SchemaName).table_exists
(
    @name $(SchemaName).object_name
)
returns bit
as
begin
    if @name is null or ltrim(rtrim(@name)) = ''
        return 0;

    declare @normalized nvarchar(1000) = ltrim(rtrim(@name));

    -- Temp tables: parse_table_name returns schema = null and table = '#...'.
    -- Resolve them in tempdb explicitly.
    if left(@normalized, 1) = N'#'
    begin
        return case
            when object_id(N'tempdb..' + @normalized, N'U') is not null then 1
            else 0
        end;
    end

    -- Regular tables.
    declare @db sysname, @schema sysname, @table sysname;

    select
        @db     = isnull(p.[db], db_name()),
        @schema = p.[schema],
        @table  = p.[table]
    from $(SchemaName).parse_table_name(@normalized) p;

    -- parse_table_name returns schema = null only for temp tables
    -- (handled above). Any other null means an invalid input.
    if @schema is null or @table is null
        return 0;

    declare @full_name nvarchar(1000) =
        quotename(@db) + N'.' + quotename(@schema) + N'.' + quotename(@table);

    return case
        when object_id(@full_name, N'U') is not null then 1
        else 0
    end;
end;
go