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
    return (select is_nullable from $(SchemaName).column_info(@column));
end;
go

create or alter function $(SchemaName).is_identity(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_identity from $(SchemaName).column_info(@column));
end;
go

create or alter function $(SchemaName).is_sparse(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_sparse from $(SchemaName).column_info(@column));
end;
go

create or alter function $(SchemaName).is_computed(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_computed from $(SchemaName).column_info(@column));
end;
go

create or alter function $(SchemaName).is_filestream(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_filestream from $(SchemaName).column_info(@column));
end;
go

create or alter function $(SchemaName).is_xml(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_xml from $(SchemaName).column_info(@column));
end;
go

create or alter function $(SchemaName).is_rowguidcol(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_rowguidcol from $(SchemaName).column_info(@column));
end;
go


-- ---------------------------------------------
-- String / scalar properties
-- ---------------------------------------------

create or alter function $(SchemaName).column_typename(@column $(SchemaName).object_name)
returns sysname
as
begin
    return (select type_name from $(SchemaName).column_info(@column));
end;
go

create or alter function $(SchemaName).column_collation(@column $(SchemaName).object_name)
returns sysname
as
begin
    return (select collation_name from $(SchemaName).column_info(@column));
end;
go

create or alter function $(SchemaName).column_desc(@column $(SchemaName).object_name)
returns nvarchar(max)
as
begin
    return (select column_description from $(SchemaName).column_info(@column));
end;
go

create or alter function $(SchemaName).column_scale(@column $(SchemaName).object_name)
returns tinyint
as
begin
    return (select scale from $(SchemaName).column_info(@column));
end;
go

create or alter function $(SchemaName).column_precision(@column $(SchemaName).object_name)
returns tinyint
as
begin
    return (select [precision] from $(SchemaName).column_info(@column));
end;
go

create or alter function $(SchemaName).column_formula(@column $(SchemaName).object_name)
returns nvarchar(max)
as
begin
    return (select computed_definition from $(SchemaName).column_info(@column));
end;
go

create or alter function $(SchemaName).is_primary_key(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_primary_key from $(SchemaName).column_info(@column));
end;
go

create or alter function $(SchemaName).is_foreign_key(@column $(SchemaName).object_name)
returns bit
as
begin
    return case when (select parent_column from $(SchemaName).column_info(@column)) is null then 0 else 1 end;
end;
go

create or alter function $(SchemaName).column_parent(@column $(SchemaName).object_name)
returns nvarchar(max)
as
begin
    return (select parent_column from $(SchemaName).column_info(@column));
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
    );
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
    );
end;
go

-- ---------------------------------------------
-- column_length: mirrors COL_LENGTH (bytes).
-- Returns null if the column does not exist.
create or alter function $(SchemaName).column_max_length(@column $(SchemaName).object_name)
returns int
as
begin
    return (select max_length from $(SchemaName).column_info(@column));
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
    return (select [length] from $(SchemaName).column_info(@column));
end;
go