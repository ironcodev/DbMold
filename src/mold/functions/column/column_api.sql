/*=============================================
  Column property functions (scalar)
  =============================================

  Thin wrappers over $(SchemaName).column_info to make it easy to check a
  single property of a column.

  All functions take a single argument: a column reference
    ('Table.Column', 'Schema.Table.Column', 'Db.Schema.Table.Column', ...).

  Input:
    @column  $(SchemaName).object_name  column reference

  Result: bit or scalar value. If the column does not exist, most functions
  return null; boolean checks return 0 (or null, depending on the function).

  Notes:
    - Each property function has an alias with a shorter name (e.g.
      column_type -> col_type).
    - column_default returns the normalized default expression.
    - column_formula returns the normalized computed definition.
    - column_parent returns the fully qualified parent column(s) for outgoing
      FKs, or null.
    - column_fk_name returns the FK constraint name(s) on the child side.
    - column_pk_name returns the PK constraint name.
    - is_foreign_key returns 1 when the column participates in an outgoing FK
      or exists in foreign_key_info(@column, 'out').

  Raises:
    None.

  Examples:
    select $(SchemaName).is_nullable(N'dbo.Users.Age');
    select $(SchemaName).column_type(N'dbo.Users.Age');
    select $(SchemaName).column_parent(N'dbo.Orders.UserId');

  Depends on:
    $(SchemaName).column_info
    $(SchemaName).foreign_key_info
    $(SchemaName).column_foreign_keys
    $(SchemaName)._normalize_default_for_compare
    $(SchemaName)._normalize_computed_definition_for_compare
============================================= */
go

/*=============================================
  $(SchemaName).is_nullable
  =============================================

  Returns 1 if the column is nullable, 0 otherwise. Returns null if the column
  does not exist.

  Example:
    select $(SchemaName).is_nullable(N'dbo.Users.Age');
============================================= */
create or alter function $(SchemaName).is_nullable(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_nullable from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

/*=============================================
  $(SchemaName).is_identity
  =============================================

  Returns 1 if the column is an identity column, 0 otherwise. Returns null if
  the column does not exist.

  Example:
    select $(SchemaName).is_identity(N'dbo.Users.Id');
============================================= */
create or alter function $(SchemaName).is_identity(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_identity from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

/*=============================================
  $(SchemaName).is_sparse
  =============================================

  Returns 1 if the column is sparse, 0 otherwise. Returns null if the column
  does not exist.

  Example:
    select $(SchemaName).is_sparse(N'dbo.Users.Age');
============================================= */
create or alter function $(SchemaName).is_sparse(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_sparse from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

/*=============================================
  $(SchemaName).is_computed
  =============================================

  Returns 1 if the column is computed, 0 otherwise. Returns null if the column
  does not exist.

  Example:
    select $(SchemaName).is_computed(N'dbo.Users.FullName');
============================================= */
create or alter function $(SchemaName).is_computed(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_computed from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

/*=============================================
  $(SchemaName).is_filestream
  =============================================

  Returns 1 if the column has the FILESTREAM attribute, 0 otherwise. Returns
  null if the column does not exist.

  Example:
    select $(SchemaName).is_filestream(N'dbo.Users.Avatar');
============================================= */
create or alter function $(SchemaName).is_filestream(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_filestream from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

/*=============================================
  $(SchemaName).is_xml
  =============================================

  Returns 1 if the column is of the xml system type, 0 otherwise. Returns null
  if the column does not exist.

  Example:
    select $(SchemaName).is_xml(N'dbo.Users.Profile');
============================================= */
create or alter function $(SchemaName).is_xml(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_xml from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

/*=============================================
  $(SchemaName).is_persisted
  =============================================

  Returns 1 if the column is a persisted computed column, 0 otherwise. Returns
  null if the column does not exist.

  Example:
    select $(SchemaName).is_persisted(N'dbo.Users.FullName');
============================================= */
create or alter function $(SchemaName).is_persisted(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_persisted from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

/*=============================================
  $(SchemaName).is_rowguidcol
  =============================================

  Returns 1 if the column is the rowguidcol, 0 otherwise. Returns null if the
  column does not exist.

  Example:
    select $(SchemaName).is_rowguidcol(N'dbo.Users.RowGuid');
============================================= */
create or alter function $(SchemaName).is_rowguidcol(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_rowguidcol from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

/*=============================================
  $(SchemaName).column_type
  =============================================

  Returns the formatted T-SQL type declaration of the column, or null if the
  column does not exist.

  Example:
    select $(SchemaName).column_type(N'dbo.Users.Age');
============================================= */
create or alter function $(SchemaName).column_type(@column $(SchemaName).object_name)
returns nvarchar(517)
as
begin
    return (select [type] from $(SchemaName).column_info(@column) where [original_column_name] is not null)
end;
go

/*=============================================
  $(SchemaName).col_type
  =============================================

  Thin wrapper; all behavior and errors are those of $(SchemaName).column_type.

  Example:
    select $(SchemaName).col_type(N'dbo.Users.Age');
============================================= */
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

/*=============================================
  $(SchemaName).column_typename
  =============================================

  Returns the system or user-defined type name of the column, or null if the
  column does not exist.

  Example:
    select $(SchemaName).column_typename(N'dbo.Users.Age');
============================================= */
create or alter function $(SchemaName).column_typename(@column $(SchemaName).object_name)
returns sysname
as
begin
    return (select type_name from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

/*=============================================
  $(SchemaName).col_typename
  =============================================

  Thin wrapper; all behavior and errors are those of $(SchemaName).column_typename.

  Example:
    select $(SchemaName).col_typename(N'dbo.Users.Age');
============================================= */
create or alter function $(SchemaName).col_typename(@column $(SchemaName).object_name)
returns sysname
as
begin
    return $(SchemaName).column_typename(@column);
end;
go

/*=============================================
  $(SchemaName).column_collation
  =============================================

  Returns the collation name of the column, or null if the column does not
  exist.

  Example:
    select $(SchemaName).column_collation(N'dbo.Users.Name');
============================================= */
create or alter function $(SchemaName).column_collation(@column $(SchemaName).object_name)
returns sysname
as
begin
    return (select collation_name from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

/*=============================================
  $(SchemaName).col_collation
  =============================================

  Thin wrapper; all behavior and errors are those of $(SchemaName).column_collation.

  Example:
    select $(SchemaName).col_collation(N'dbo.Users.Age');
============================================= */
create or alter function $(SchemaName).col_collation(@column $(SchemaName).object_name)
returns sysname
as
begin
    return $(SchemaName).column_collation(@column);
end;
go

/*=============================================
  $(SchemaName).column_desc
  =============================================

  Returns the MS_Description extended property value of the column, or null if
  the column does not exist.

  Example:
    select $(SchemaName).column_desc(N'dbo.Users.Age');
============================================= */
create or alter function $(SchemaName).column_desc(@column $(SchemaName).object_name)
returns nvarchar(max)
as
begin
    return (select column_description from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

/*=============================================
  $(SchemaName).col_desc
  =============================================

  Thin wrapper; all behavior and errors are those of $(SchemaName).column_desc.

  Example:
    select $(SchemaName).col_desc(N'dbo.Users.Age');
============================================= */
create or alter function $(SchemaName).col_desc(@column $(SchemaName).object_name)
returns nvarchar(max)
as
begin
    return $(SchemaName).column_desc(@column);
end;
go

/*=============================================
  $(SchemaName).column_default
  =============================================

  Returns the normalized default expression of the column, or null if the
  column does not exist.

  Example:
    select $(SchemaName).column_default(N'dbo.Users.CreatedAt');
============================================= */
create or alter function $(SchemaName).column_default(@column $(SchemaName).object_name)
returns nvarchar(max)
as
begin
    return (select $(SchemaName)._normalize_default_for_compare([default_value]) from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

/*=============================================
  $(SchemaName).col_def
  =============================================

  Thin wrapper; all behavior and errors are those of $(SchemaName).column_default.

  Example:
    select $(SchemaName).col_def(N'dbo.Users.Age');
============================================= */
create or alter function $(SchemaName).col_def(@column $(SchemaName).object_name)
returns nvarchar(max)
as
begin
    return $(SchemaName).column_default(@column);
end;
go

/*=============================================
  $(SchemaName).column_scale
  =============================================

  Returns the numeric scale of the column, or null if the column does not
  exist.

  Example:
    select $(SchemaName).column_scale(N'dbo.Products.Price');
============================================= */
create or alter function $(SchemaName).column_scale(@column $(SchemaName).object_name)
returns tinyint
as
begin
    return (select scale from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

/*=============================================
  $(SchemaName).col_scale
  =============================================

  Thin wrapper; all behavior and errors are those of $(SchemaName).column_scale.

  Example:
    select $(SchemaName).col_scale(N'dbo.Users.Age');
============================================= */
create or alter function $(SchemaName).col_scale(@column $(SchemaName).object_name)
returns tinyint
as
begin
    return $(SchemaName).column_scale(@column);
end;
go

/*=============================================
  $(SchemaName).column_precision
  =============================================

  Returns the numeric precision of the column, or null if the column does not
  exist.

  Example:
    select $(SchemaName).column_precision(N'dbo.Products.Price');
============================================= */
create or alter function $(SchemaName).column_precision(@column $(SchemaName).object_name)
returns tinyint
as
begin
    return (select [precision] from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

/*=============================================
  $(SchemaName).col_precision
  =============================================

  Thin wrapper; all behavior and errors are those of $(SchemaName).column_precision.

  Example:
    select $(SchemaName).col_precision(N'dbo.Users.Age');
============================================= */
create or alter function $(SchemaName).col_precision(@column $(SchemaName).object_name)
returns tinyint
as
begin
    return $(SchemaName).column_precision(@column);
end;
go

/*=============================================
  $(SchemaName).column_formula
  =============================================

  Returns the normalized computed column definition, or null if the column is
  not computed or does not exist.

  Example:
    select $(SchemaName).column_formula(N'dbo.Users.FullName');
============================================= */
create or alter function $(SchemaName).column_formula(@column $(SchemaName).object_name)
returns nvarchar(max)
as
begin
    return (select $(SchemaName)._normalize_computed_definition_for_compare(computed_definition) from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

/*=============================================
  $(SchemaName).col_formula
  =============================================

  Thin wrapper; all behavior and errors are those of $(SchemaName).column_formula.

  Example:
    select $(SchemaName).col_formula(N'dbo.Users.FullName');
============================================= */
create or alter function $(SchemaName).col_formula(@column $(SchemaName).object_name)
returns nvarchar(max)
as
begin
    return $(SchemaName).column_formula(@column);
end;
go

/*=============================================
  $(SchemaName).is_primary_key
  =============================================

  Returns 1 if the column participates in the primary key, 0 otherwise. Returns
  null if the column does not exist.

  Example:
    select $(SchemaName).is_primary_key(N'dbo.Users.Id');
============================================= */
create or alter function $(SchemaName).is_primary_key(@column $(SchemaName).object_name)
returns bit
as
begin
    return (select is_primary_key from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

/*=============================================
  $(SchemaName).is_pk
  =============================================

  Thin wrapper; all behavior and errors are those of $(SchemaName).is_primary_key.

  Example:
    select $(SchemaName).is_pk(N'dbo.Users.Id');
============================================= */
create or alter function $(SchemaName).is_pk(@column $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).is_primary_key(@column);
end;
go

/*=============================================
  $(SchemaName).is_foreign_key
  =============================================

  Returns 1 if the column participates in an outgoing foreign key, 0 otherwise.
  Returns null if the column does not exist.

  Example:
    select $(SchemaName).is_foreign_key(N'dbo.Orders.UserId');
============================================= */
create or alter function $(SchemaName).is_foreign_key(@column $(SchemaName).object_name)
returns bit
as
begin
    return case when (select parent_column from $(SchemaName).column_info(@column) where [original_column_name] is not null) is null
    and not exists (select 1 from $(SchemaName).foreign_key_info(@column, 'out'))
    then 0 else 1 end;
end;
go

/*=============================================
  $(SchemaName).is_fk
  =============================================

  Thin wrapper; all behavior and errors are those of $(SchemaName).is_foreign_key.

  Example:
    select $(SchemaName).is_fk(N'dbo.Orders.UserId');
============================================= */
create or alter function $(SchemaName).is_fk(@column $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).is_foreign_key(@column);
end;
go

/*=============================================
  $(SchemaName).column_parent
  =============================================

  Returns the fully qualified parent column(s) for outgoing foreign keys, or
  null if the column is not the child side of any FK.

  Example:
    select $(SchemaName).column_parent(N'dbo.Orders.UserId');
============================================= */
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

/*=============================================
  $(SchemaName).col_parent
  =============================================

  Thin wrapper; all behavior and errors are those of $(SchemaName).column_parent.

  Example:
    select $(SchemaName).col_parent(N'dbo.Orders.UserId');
============================================= */
create or alter function $(SchemaName).col_parent(@column $(SchemaName).object_name)
returns nvarchar(max)
as
begin
    return $(SchemaName).column_parent(@column);
end;
go

/*=============================================
  $(SchemaName).column_default_name
  =============================================

  Returns the default constraint name of the column, or null if the column has
  no default or does not exist.

  Example:
    select $(SchemaName).column_default_name(N'dbo.Users.CreatedAt');
============================================= */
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

/*=============================================
  $(SchemaName).col_def_name
  =============================================

  Thin wrapper; all behavior and errors are those of $(SchemaName).column_default_name.

  Example:
    select $(SchemaName).col_def_name(N'dbo.Users.Age');
============================================= */
create or alter function $(SchemaName).col_def_name(@column $(SchemaName).object_name)
returns sysname
as
begin
    return $(SchemaName).column_default_name(@column);
end;
go

/*=============================================
  $(SchemaName).column_fk_name
  =============================================

  Returns the foreign key constraint name(s) on the child side of an FK, or
  null when the column is not the child side of any FK.

  Notes:
    - If the column participates in more than one FK, the constraint names are
      returned as a comma-separated list, in alphabetical order.
    - Use column_info when you need every constraint name.

  Example:
    select $(SchemaName).column_fk_name(N'dbo.Orders.UserId');
============================================= */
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

/*=============================================
  $(SchemaName).col_fk_name
  =============================================

  Thin wrapper; all behavior and errors are those of $(SchemaName).column_fk_name.

  Example:
    select $(SchemaName).col_fk_name(N'dbo.Orders.UserId');
============================================= */
create or alter function $(SchemaName).col_fk_name(@column $(SchemaName).object_name)
returns nvarchar(max)
as
begin
    return $(SchemaName).column_fk_name(@column);
end;
go

/*=============================================
  $(SchemaName).column_pk_name
  =============================================

  Returns the primary key constraint name on the column, or null when the
  column is not part of the primary key.

  Example:
    select $(SchemaName).column_pk_name(N'dbo.Users.Id');
============================================= */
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

/*=============================================
  $(SchemaName).col_pk_name
  =============================================

  Thin wrapper; all behavior and errors are those of $(SchemaName).column_pk_name.

  Example:
    select $(SchemaName).col_pk_name(N'dbo.Users.Id');
============================================= */
create or alter function $(SchemaName).col_pk_name(@column $(SchemaName).object_name)
returns sysname
as
begin
    return $(SchemaName).column_pk_name(@column);
end;
go

/*=============================================
  $(SchemaName).column_max_length
  =============================================

  Returns the raw sys.columns.max_length value in bytes, or null if the column
  does not exist. -1 means (max).

  Example:
    select $(SchemaName).column_max_length(N'dbo.Users.Name');
============================================= */
create or alter function $(SchemaName).column_max_length(@column $(SchemaName).object_name)
returns int
as
begin
    return (select max_length from $(SchemaName).column_info(@column) where [original_column_name] is not null);
end;
go

/*=============================================
  $(SchemaName).col_max_length
  =============================================

  Thin wrapper; all behavior and errors are those of $(SchemaName).column_max_length.

  Example:
    select $(SchemaName).col_max_length(N'dbo.Users.Name');
============================================= */
create or alter function $(SchemaName).col_max_length(@column $(SchemaName).object_name)
returns int
as
begin
    return $(SchemaName).column_max_length(@column);
end;
go

/*=============================================
  $(SchemaName).column_length
  =============================================

  Returns the logical length of the column.
    varchar  -> max_length
    nvarchar -> max_length / 2
    text, ntext -> -1
    other    -> 0
    null if the column does not exist.

  Example:
    select $(SchemaName).column_length(N'dbo.Users.Name');
============================================= */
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

/*=============================================
  $(SchemaName).col_length
  =============================================

  Thin wrapper; all behavior and errors are those of $(SchemaName).column_length.

  Example:
    select $(SchemaName).col_length(N'dbo.Users.Name');
============================================= */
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

/*=============================================
  $(SchemaName).is_user_defined_type
  =============================================

  Returns 1 if the column uses a user-defined type, 0 otherwise. Returns null
  if the column does not exist.

  Example:
    select $(SchemaName).is_user_defined_type(N'dbo.Users.Age');
============================================= */
create or alter function $(SchemaName).is_user_defined_type(@column $(SchemaName).object_name)
returns bit
as
begin
    return case when exists
    (
        select 1 from $(SchemaName).column_info(@column)
        where has_user_defined_type = 1 and [original_column_name] is not null
    ) then 1 else 0 end;
end;
go

/*=============================================
  $(SchemaName).is_udt
  =============================================

  Thin wrapper; all behavior and errors are those of $(SchemaName).is_user_defined_type.

  Example:
    select $(SchemaName).is_udt(N'dbo.Users.Age');
============================================= */
create or alter function $(SchemaName).is_udt(@column $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).is_user_defined_type(@column);
end;
go
