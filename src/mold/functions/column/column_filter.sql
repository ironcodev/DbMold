-- =============================================
-- $(SchemaName).column_filter
-- =============================================
-- Filters colums of a table based on given json criteria.
--
-- Input:
--  @name: table name
--  @filter json filter
--
-- Returns table (the same columns as $(SchemaName).column_info)
--
-- Json filter format
-- {
--      "computed": bool | null,
--      "sparse": bool | null,
--      "xml": bool | null,
--      "identity": bool | null,
--      "rowguid": bool | null,
--      "persisted": bool | null,
--      "filestream": bool | null,
--      "type": string | null,
-- }
--
-- Notes:
--  - does not support temp tables.
--  - filters are combined using AND operator.
--
-- Dependens on:
--      $(SchemaName).is_empty
--      $(SchemaName).column_info
--
-- Examples:
--  select * from $(SchemaName).column_filter('products', '{"sparse" true }')
--  select * from $(SchemaName).column_filter('products', '{"xml" true }')
--  select * from $(SchemaName).column_filter('products', '{"type" "decimal(10,3)" }')
--
-- =============================================
create or alter function $(SchemaName).column_filter(@name $(SchemaName).object_name, @filter varchar(200))
returns table
as
    return
    (
        with filters as
        (
            select
                [is_computed]   ,
                [is_sparse]     ,
                [is_xml]        ,
                [is_identity]   ,
                [is_rowguid]    ,
                [is_persisted]  ,
                [is_filestream],
                [type]
            from openjson(case when $(SchemaName).is_empty(@filter) = 1 then N'{ "a": null }' else @filter end)
            with
            (
                [is_computed]   bit             N'$.computed'  ,
                [is_sparse]     bit             N'$.sparse'    ,
                [is_xml]        bit             N'$.xml'       ,
                [is_identity]   bit             N'$.identity'  ,
                [is_rowguid]    bit             N'$.rowguid'   ,
                [is_persisted]  bit             N'$.persisted' ,
                [is_filestream] bit             N'$.filestream',
                [type]          nvarchar(517)   N'$.type'
            )
        )
        select u.* from $(SchemaName).column_info(@name) u
            cross join filters f
        where 1 = 1
            and (u.is_computed      = f.is_computed        or f.is_computed     is null)
            and (u.is_sparse        = f.is_sparse          or f.is_sparse       is null)
            and (u.is_xml           = f.is_xml             or f.is_xml          is null)
            and (u.is_identity      = f.is_identity        or f.is_identity     is null)
            and (u.is_rowguidcol    = f.is_rowguid         or f.is_rowguid      is null)
            and (u.is_persisted     = f.is_persisted       or f.is_persisted    is null)
            and (u.is_filestream    = f.is_filestream      or f.is_filestream   is null)
            and (u.[type] = f.type or u.[type] like '%' + f.type + '%' or f.type            is null)
    )
go

create or alter function $(SchemaName).col_filter(@name $(SchemaName).object_name, @filter varchar(200))
returns table
as
    return (select * from $(SchemaName).column_filter(@name, @filter))
go
