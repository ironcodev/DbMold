-- =============================================
-- $(SchemaName).parse_column_list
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
--          'Table(Col1, Col2)'                  -> {db_name()}.dbo.Table(Col1, Col2)
--          '#Table(Col1, Col2)'                 -> tempdb.dbo.#Table(Col1, Col2)
--          '##Table(Col1, Col2)'                -> tempdb.dbo.##Table(Col1, Col2)
--          'Schema.Table(Col1, Col2)'           -> {db_name()}.Schema.Table(Col1, Col2)
--          'Db.Schema.Table(Col1, Col2)'        -> Db.Schema.Table(Col1, Col2)
--          '[sales].[My.Table].[My(Col1, Col2)]'-> {db_name()}.sales.[My.Table].[My(Col1, Col2)]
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
--      [ord]           int
-- )
--
-- Dependens on:
--      $(SchemaName).trim_right
--      $(SchemaName).parse_table_name
--      $(SchemaName).parse_column_name
-- =============================================
create or alter function $(SchemaName).parse_column_list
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
                ends_with_rparen =
                    case
                        when len(@name) >= 1 and right(@name, 1) = N')' then 1
                        else 0
                    end
        ),
        nums as
        (
            select top (len(@name))
                n = row_number() over (order by (select null))
            from sys.all_objects a cross join sys.all_objects b
        ),
        positions as
        (
            select
                n = nums.n,
                ch = substring(@name, nums.n, 1)
            from nums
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
                and (select ends_with_rparen from parsed) = 1
            order by n DESC
        ),
        parts as
        (
            select
                table_part =
                    case
                        when (select open_pos from matching_open) is not null then
                            $(SchemaName).trim_right(
                                left(@name, (select open_pos from matching_open) - 1),
                                N'.', 0)
                        else @name
                    end,
                column_part =
                    case
                        when (select open_pos from matching_open) is not null then
                            substring(@name,
                                (select open_pos from matching_open) + 1,
                                len(@name) - (select open_pos from matching_open) - 1)
                        else null
                    end
            from parsed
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
        )
    -- Branch 1: multi-column form.
    select
        [object_id]     = t.object_id,
        [db]            = t.[db],
        [schema]        = t.[schema],
        [table]         = t.[table],
        [column]        = ltrim(rtrim(j.[value])),
        [real_table]    = t.[real_table],
        [quoted_table]  = t.[quoted_table],
        [quoted_column] = t.[quoted_column],
        [ord]           = j.[key] + 1
    from tbl t
    cross apply openjson(
        N'[' + isnull(
            N'"' + replace(replace(t.column_part, N'"', N'""'), N',', N'","') + N'"',
            N'null'
        ) + N']'
    ) j
    where t.column_part is not null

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
        [ord]           = 1
    from $(SchemaName).parse_column_name(@name) pc
    where not exists (select 1 from parts where column_part is not null)
        and pc.[column] is not null;
go