-- =============================================
-- $(SchemaName).parse_column_names
-- =============================================
-- parses a string assuming it contains a single column name,
-- or a list of column names enclosed by paranthesis,
-- and returns its db, schema, table, column parts as a list of rows.
--
-- Notes:
--	- Supports temp tables as well.
--  - does not check validity of db, schema, table, column.
--  - mainly used in primary key/foreign key references
--
-- Input formats:
--      single column:
--          'Table.Column'                  -> {db_name()}.dbo.Table.Column
--          '#Table.Column'                 -> tempdb.dbo.#Table.Column
--          '##Table.Column'                -> tempdb.dbo.##Table.Column
--          'Schema.Table.Column'           -> {db_name()}.Schema.Table.Column
--          'Db.Schema.Table.Column'        -> Db.Schema.Table.Column
--          '[sales].[My.Table].[My.Column]'-> {db_name()}.sales.[My.Table].[My.Column]
--
--      multiple columns:
--          'Table(Col1, Col2)'
--          'Table([Col1], [Col2])'
--          'Table(Col1, Col2 DESC)'
--          'Table(Col1 ASC, [Col2])'
--          'Table([Col1] ASC, [Col2] DESC)'
--          '#Table(Col1, Col2)'
--          '##Table(Col1, Col2)'
--          'Schema.Table(Col1, Col2)'
--          'Db.Schema.Table(Col1, Col2)'
--          '[sales].[My.Table].[My(Col1, Col2)]'
--
-- Returned table:
-- (
--		[object_id]		int null,
--		[db] 			sysname null,
--		[schema] 		sysname null,
--		[table] 		sysname null,
--		[column] 		sysname null,
--		[real_table]	sysname null,
--		[quoted_table]	$(SchemaName).object_name null,
--		[quoted_column]	$(SchemaName).object_name null,
--      [ord]           int,
--      [sort]          varchar(4) null,
--      [sort_valid]    bit null
-- )
--
-- Dependens on:
--      $(SchemaName).trim_right
--      $(SchemaName).parse_table_name
--      $(SchemaName).parse_column_name
-- =============================================
create or alter function $(SchemaName).parse_column_names
(
    @name nvarchar(2000)
)
returns table
as
return
    with
        parsed as
        (
            select
                name = ltrim(rtrim(@name))
        ),
        trimmed as
        (
            select
                name,
                len(name) as len_name,
                ends_with_rparen =
                    case when len(name) >= 1 and right(name, 1) = N')' then 1 else 0 end
            from parsed
        ),
        nums as
        (
            select top ((select len(name) from trimmed))
                n = row_number() over (order by (select null))
            from sys.all_objects a cross join sys.all_objects b
        ),
        positions as
        (
            select
                n = nums.n,
                ch = substring(t.name, nums.n, 1)
            from nums
            cross join trimmed t
        ),
        depth_calc as
        (
            select
                n, ch,
                depth = SUM(
                    case
                        when ch = N']' then 1
                        when ch = N'[' then -1
                        else 0
                    end
                ) over (order by n rows between unbounded preceding and 1 preceding)
            from positions
        ),
                matching_open as
        (
            select top (1) n as open_pos
            from depth_calc
            where ch = N'('
                and isnull(depth, 0) = 0
                and (select ends_with_rparen from trimmed) = 1
            order by n DESC
        ),
        parts as
        (
            select
                table_part =
                    case
                        when (select open_pos from matching_open) is not null then
                            $(SchemaName).trim_right(
                                left(t.name, (select open_pos from matching_open) - 1),
                                N'.', 0)
                        else t.name
                    end,
                column_part =
                    case
                        when (select open_pos from matching_open) is not null then
                            substring(t.name,
                                (select open_pos from matching_open) + 1,
                                t.len_name - (select open_pos from matching_open) - 1)
                        else null
                    end
            from trimmed t
        ),
        tbl as
        (
            select
                pt.[object_id],
                pt.[db],
                pt.[schema],
                pt.[table],
                pt.[real_table],
                pt.[quoted_table],
                pt.[quoted_column],
                pp.column_part
            from parts pp
            cross apply $(SchemaName).parse_table_name(pp.table_part) pt
        ),
        col_items as
        (
            select
                t.[object_id],
                t.[db],
                t.[schema],
                t.[table],
                t.[real_table],
                t.[quoted_table],
                t.[quoted_column],
                raw = ltrim(rtrim(j.[value])),
                ord = j.[key] + 1
            from tbl t
            cross apply openjson(
                N'[' + isnull(
                    N'"' + replace(replace(t.column_part, N'"', N'""'), N',', N'","') + N'"',
                    N'null'
                ) + N']'
            ) j
            where t.column_part is not null
        ),
        col_split as
        (
            select
                c.*,
                sort =
                    case
                        when charindex(N' ', reverse(c.raw)) > 0
                            then ltrim(rtrim(right(c.raw, charindex(N' ', reverse(c.raw)) - 1)))
                        else N'asc'
                    end,
                [column] =
                    case
                        when charindex(N' ', reverse(c.raw)) > 0
                            then ltrim(rtrim(left(c.raw, len(c.raw) - charindex(N' ', reverse(c.raw)))))
                        else c.raw
                    end
            from col_items c
        ),
        col_final as
        (
            select
                s.[object_id], s.[db], s.[schema], s.[table],
                s.[real_table], s.[quoted_table], s.[quoted_column],
                s.[ord],
                s.[column],
                s.[sort],
                sort_valid =
                    cast(case
                             when lower(s.[sort]) in (N'asc', N'desc') then 1
                             else 0
                         end as bit)
            from col_split s
        )
    -- Branch 1: multi-column form.
    select
        [object_id]     = c.[object_id],
        [db]            = c.[db],
        [schema]        = c.[schema],
        [table]         = c.[table],
        [column]        = c.[column],
        [real_table]    = c.[real_table],
        [quoted_table]  = c.[quoted_table],
        [quoted_column] = c.[quoted_column],
        [ord]           = c.[ord],
        [sort]          = c.[sort],
        [sort_valid]    = c.[sort_valid]
    from col_final c

    union all

    -- Branch 2: single-column form.
    select
        [object_id]     = pc.[object_id],
        [db]            = pc.[db],
        [schema]        = pc.[schema],
        [table]         = pc.[table],
        [column]        = pc.[column],
        [real_table]    = pc.[real_table],
        [quoted_table]  = pc.[quoted_table],
        [quoted_column] = pc.[quoted_column],
        [ord]           = 1,
        [sort]          = s.[sort],
        [sort_valid]    = cast(case
                                   when s.[sort] is null then null
                                   when lower(s.[sort]) in (N'asc', N'desc') then 1
                                   else 0
                               end as bit)
    from
    (
        select
            base =
                case
                    when charindex(N' ', reverse(t.name)) > 0
                        then ltrim(rtrim(left(t.name, len(t.name) - charindex(N' ', reverse(t.name)))))
                    else t.name
                end,
            sort =
                case
                    when charindex(N' ', reverse(t.name)) > 0
                        then ltrim(rtrim(right(t.name, charindex(N' ', reverse(t.name)) - 1)))
                    else null
                end
        from trimmed t
    ) s
    cross apply $(SchemaName).parse_column_name(s.base) pc
    where not exists (select 1 from parts where column_part is not null)
        and pc.[column] is not null
go