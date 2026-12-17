-- =============================================
-- Column property functions (scalar)
-- =============================================
-- These are thin wrappers over $(SchemaName).column_info to make it easy
-- to check a single property of a column.
--
-- All take a single argument: a column reference
--   ('Table.Column', 'Schema.Table.Column', 'Db.Schema.Table.Column', ...).
--
-- If the column does not exist, they return null (for most) or 0 (for
-- boolean checks).
-- =============================================
go

create or alter function $(SchemaName).is_nullable(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_nullable from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

create or alter function $(SchemaName).is_identity(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_identity from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

create or alter function $(SchemaName).is_sparse(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_sparse from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

create or alter function $(SchemaName).is_computed(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_computed from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

create or alter function $(SchemaName).is_filestream(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_filestream from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

create or alter function $(SchemaName).is_xml(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_xml from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

create or alter function $(SchemaName).is_persisted(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_persisted from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

create or alter function $(SchemaName).is_rowguidcol(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_rowguidcol from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

-- ---------------------------------------------
-- String / scalar properties
-- ---------------------------------------------
create or alter function $(SchemaName).column_type(@column $(SchemaName).object_name)
returns nvarchar(517)
as
begin
    return (select [type] from $(SchemaName).column_info(@column) where [original_column_name] is not null)
end;
go

create or alter function $(SchemaName).col_type
(
    @column $(SchemaName).object_name
)
returns nvarchar(517)
as
begin
    return $(SchemaName).column_type(@column);
end
go

create or alter function $(SchemaName).column_typename(@column $(SchemaName).object_name)
returns sysname
as
begin
    return (select type_name from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

create or alter function $(SchemaName).col_typename(@column $(SchemaName).object_name)
returns sysname
as
begin
    return $(SchemaName).column_typename(@column);
end;
go

create or alter function $(SchemaName).column_collation(@column $(SchemaName).object_name)
returns sysname
as
begin
    return (select collation_name from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

create or alter function $(SchemaName).col_collation(@column $(SchemaName).object_name)
returns sysname
as
begin
    return $(SchemaName).column_collation(@column);
end;
go

create or alter function $(SchemaName).column_desc(@column $(SchemaName).object_name)
returns nvarchar(max)
as
begin
    return (select column_description from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

create or alter function $(SchemaName).col_desc(@column $(SchemaName).object_name)
returns nvarchar(max)
as
begin
    return $(SchemaName).column_desc(@column);
end;
go

create or alter function $(SchemaName).column_default(@column $(SchemaName).object_name)
returns nvarchar(max)
as
begin
    return (select $(SchemaName)._normalize_default_for_compare([default_value]) from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

create or alter function $(SchemaName).col_def(@column $(SchemaName).object_name)
returns nvarchar(max)
as
begin
    return $(SchemaName).column_default(@column);
end;
go

create or alter function $(SchemaName).column_scale(@column $(SchemaName).object_name)
returns tinyint
as
begin
    return (select scale from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

create or alter function $(SchemaName).col_scale(@column $(SchemaName).object_name)
returns tinyint
as
begin
    return $(SchemaName).column_scale(@column);
end;
go

create or alter function $(SchemaName).column_precision(@column $(SchemaName).object_name)
returns tinyint
as
begin
    return (select [precision] from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

create or alter function $(SchemaName).col_precision(@column $(SchemaName).object_name)
returns tinyint
as
begin
    return $(SchemaName).column_precision(@column);
end;
go

create or alter function $(SchemaName).column_formula(@column $(SchemaName).object_name)
returns nvarchar(max)
as
begin
    return (select $(SchemaName)._normalize_computed_definition_for_compare(computed_definition) from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

create or alter function $(SchemaName).col_formula(@column $(SchemaName).object_name)
returns nvarchar(max)
as
begin
    return $(SchemaName).column_formula(@column);
end;
go

create or alter function $(SchemaName).is_primary_key(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_primary_key from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

create or alter function $(SchemaName).is_pk(@column $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).is_primary_key(@column);
end;
go

create or alter function $(SchemaName).is_foreign_key(@column $(SchemaName).object_name)
returns bit
as
begin
    return case when (select parent_column from $(SchemaName).column_info(@column) where [original_column_name] is not null) is null
    and not exists (select 1 from $(SchemaName).foreign_key_info(@column, 'out'))
    then 0 else 1 end;
end;
go

create or alter function $(SchemaName).is_fk(@column $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).is_foreign_key(@column);
end;
go

create or alter function $(SchemaName).column_parent(@column $(SchemaName).object_name)
returns nvarchar(max)
as
begin
    return isnull((select parent_column from $(SchemaName).column_info(@column) where [original_column_name] is not null),
    (select string_agg(
            quotename(parent_schema) + '.' +
            quotename(parent_table) + '.' +
            quotename(parent_column), ','
        )
    from $(SchemaName).foreign_key_info(@column, 'out')
    ));
end;
go

create or alter function $(SchemaName).col_parent(@column $(SchemaName).object_name)
returns nvarchar(max)
as
begin
    return $(SchemaName).column_parent(@column);
end;
go

create or alter function $(SchemaName).column_default_name(@column $(SchemaName).object_name)
returns sysname
as
begin
    return (
        select [default_name]
        from $(SchemaName).column_info(@column)
        where [original_column_name] is not null
    );
end;
go

create or alter function $(SchemaName).col_def_name(@column $(SchemaName).object_name)
returns sysname
as
begin
    return $(SchemaName).column_default_name(@column);
end;
go

-- =============================================
-- $(SchemaName).column_fk_name
-- =============================================
-- Returns the name of the foreign key constraint on a column, or null
-- when the column is not the child side of any FK.
--
-- If the column participates in more than one FK, the alphabetically
-- first constraint name is returned, so the function is deterministic.
-- Use column_info when you need every constraint name.
-- =============================================
create or alter function $(SchemaName).column_fk_name(@column $(SchemaName).object_name)
returns nvarchar(max)
as
begin
    return
    (
        select string_agg(constraint_name, ',')
        from $(SchemaName).column_foreign_keys(@column, 'out')
        where [original_child_column] is not null
    );
end;
go

create or alter function $(SchemaName).col_fk_name(@column $(SchemaName).object_name)
returns nvarchar(max)
as
begin
    return $(SchemaName).column_fk_name(@column);
end;
go

-- =============================================
-- $(SchemaName).column_pk_name
-- =============================================
-- Returns the name of the primary key constraint on a column, or null
-- when the column is not part of the primary key.
-- =============================================
create or alter function $(SchemaName).column_pk_name(@column $(SchemaName).object_name)
returns sysname
as
begin
    return (
        select primary_key_constraint
        from $(SchemaName).column_info(@column)
        where [original_column_name] is not null
    );
end;
go

create or alter function $(SchemaName).col_pk_name(@column $(SchemaName).object_name)
returns sysname
as
begin
    return $(SchemaName).column_pk_name(@column);
end;
go

-- ---------------------------------------------
-- column_length: mirrors COL_LENGTH (bytes).
-- Returns null if the column does not exist.
create or alter function $(SchemaName).column_max_length(@column $(SchemaName).object_name)
returns int
as
begin
    return (select max_length from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

create or alter function $(SchemaName).col_max_length(@column $(SchemaName).object_name)
returns int
as
begin
    return $(SchemaName).column_max_length(@column);
end;
go

-- ---------------------------------------------
-- column_length: logical length for string columns.
--   varchar  -> max_length
--   nvarchar -> max_length / 2
--   text, ntext -> -1
--   other    -> 0
-- Returns null if the column does not exist.
-- ---------------------------------------------
create or alter function $(SchemaName).column_length
(
    @column $(SchemaName).object_name
)
returns int
as
begin
    return (select [length] from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

create or alter function $(SchemaName).col_length
(
    @column $(SchemaName).object_name
)
returns int
as
begin
    return $(SchemaName).column_length(@column);
end;
go

create or alter function $(SchemaName).has_user_defined_type(@column $(SchemaName).object_name)
returns bit
as
begin
    return case when exists (select 1 from $(SchemaName).column_info(@column) where has_user_defined_type = 1) then 1 else 0 end;
end;
go

create or alter function $(SchemaName).has_udt(@column $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).has_user_defined_type(@column);
end;
go

create or alter function $(SchemaName).col_filter(@name $(SchemaName).object_name, @filter varchar(200))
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
                [is_computed]   bit             N'$.computed'       ,
                [is_sparse]     bit             N'$.sparse'         ,
                [is_xml]        bit             N'$.xml'            ,
                [is_identity]   bit             N'$.identity'       ,
                [is_rowguid]    bit             N'$.rowguid'        ,
                [is_persisted]  bit             N'$.persisted'      ,
                [is_filestream] bit             N'$.is_filestream'  ,
                [type]          nvarchar(517)   N'$.type'
            )
        )
        select u.* from $(SchemaName).column_info(@name) u
            cross join filters f
        where 1 = 1
            and (u.is_computed      = f.is_computed      or f.is_computed     is null)
            and (u.is_sparse        = f.is_sparse        or f.is_sparse       is null)
            and (u.is_xml           = f.is_xml           or f.is_xml          is null)
            and (u.is_identity      = f.is_identity      or f.is_identity     is null)
            and (u.is_rowguidcol    = f.is_rowguid       or f.is_rowguid      is null)
            and (u.is_persisted     = f.is_persisted     or f.is_persisted    is null)
            and (u.is_filestream    = f.is_filestream    or f.is_filestream   is null)
            and (u.[type]           = f.type             or f.type            is null)
    )
go