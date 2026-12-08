-- =============================================
-- $(SchemaName)._index_column_info
-- =============================================
-- Parses a single index key-column element into a name and sort order.
--
-- @column accepts one of:
--   'Code'                           -> name = 'Code',  sort = ASC
--   '[Code]'                         -> name = 'Code',  sort = ASC
--   '{"name":"Price","sort":"desc"}' -> name = 'Price', sort = DESC
--   '{"name":"Price"}'               -> name = 'Price', sort = ASC (default)
--   '{"name":"Price","sort":"foo"}'  -> name = 'Price', sort = FOO, valid = 0
--
-- A plain string is always treated as the column name with ascending sort;
-- there is no trailing " ASC"/" DESC" suffix. Sort order is expressed with
-- the object form only.
--
-- Returns a single row:
--   name              sysname      -- bracket-stripped, trimmed column name
--   sort_order        nvarchar(20) -- 'ASC' | 'DESC' | raw (uppercased) sort
--   sort_order_valid  bit          -- 0 when sort is neither ASC nor DESC
--
-- The function never raises. Callers decide how to handle sort_order_valid = 0
-- (procedures can throw; table-valued functions stay lenient).
-- =============================================
create or alter function $(SchemaName)._index_column_info
(
    @column nvarchar(max)
)
returns table
as
return
(
    select
        [name]           = cast(ltrim(rtrim(replace(replace(p.raw_name, N'[', N''), N']', N''))) as sysname),
        sort_order       = cast(isnull(sn.sort_norm, N'ASC') as nvarchar(20)),
        sort_order_valid = case
                               when sn.sort_norm is null or sn.sort_norm in (N'ASC', N'DESC')
                                   then cast(1 as bit)
                               else cast(0 as bit)
                           end
    from (select raw = @column) r
    cross apply (select is_object = case when left(ltrim(r.raw), 1) = N'{' then 1 else 0 end) o
    cross apply
    (
        select
            raw_name = case when o.is_object = 1 then json_value(r.raw, N'$.name') else r.raw end,
            raw_sort = case when o.is_object = 1 then json_value(r.raw, N'$.sort') else null end
    ) p
    cross apply (select sort_norm = upper(ltrim(rtrim(p.raw_sort)))) sn
);
go
