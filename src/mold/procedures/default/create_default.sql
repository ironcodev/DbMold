-- =============================================
-- $(SchemaName).create_default
-- =============================================
-- Creates or syncs a DEFAULT constraint on a column.
--
-- Behavior:
--   - If the column already has a default with the same (normalized)
--     value, this is a no-op.
--   - If the column has a default with a different value, the old
--     constraint is dropped and a new one is created.
--   - If the column has no default, a new constraint is created.
--   - If the table or column does not exist, an error is raised.
--
-- Parameters:
--   @column  Column reference: 'Table.Column', 'Schema.Table.Column',
--            'Db.Schema.Table.Column', '[sales].[My.Table].[Col]', etc.
--   @value   SQL expression for the default (e.g. '0', N''hello'',
--            'getdate()', '' for empty string). It is inserted verbatim
--            into the alter statement; the caller is responsible for
--            quoting strings.
--   @name    Optional constraint name. If null, the default name is
--            DF_<table>_<column>.
--
-- Raises:
--   raiserror 16: @column is required, @value is required, invalid column
--   reference, table does not exist, column does not exist
--
/*
   Examples:
     exec m.create_default @column = N'sales.Products.Price',
                            @value  = N'0';

     exec m.create_default @column = N'sales.Products.Code',
                            @value  = N'''x''',
                            @name   = N'DF_Products_Code';
*/
-- Depends on:
--      $(SchemaName).is_empty
--      $(SchemaName).parse_column_name
--      $(SchemaName).default_equals
-- =============================================
create or alter procedure $(SchemaName).create_default
(
    @column $(SchemaName).object_name,
    @value  nvarchar(max),
    @name   sysname = null
)
as
begin
    set nocount on;

    -- ---------------------------------------------------------
    -- 1. Validate inputs.
    -- ---------------------------------------------------------
    if $(SchemaName).is_empty(@column) = 1
    begin
        raiserror('create_default: @column is required.', 16, 1);
        return;
    end

    if @value is null
    begin
        raiserror('create_default: @value is required.', 16, 1);
        return;
    end

    -- ---------------------------------------------------------
    -- 2. Parse the column reference.
    -- ---------------------------------------------------------
    declare @db         sysname,
            @schema     sysname,
            @table      sysname,
            @col        sysname,
            @object_id  int,
            @full_name $(SchemaName).object_name;

    select
        @object_id  = [object_id]   ,
        @db         = p.[db]        ,
        @schema     = p.[schema]    ,
        @table      = p.[table]     ,
        @col        = p.[column]    ,
        @full_name  = p.[quoted_table]
    from $(SchemaName).parse_column_name(@column) p;

    if @object_id is null or @col is null
    begin
        raiserror('create_default: invalid column reference "%s".', 16, 1, @column);
        return;
    end

    -- ---------------------------------------------------------
    -- 3. Verify the table and column exist.
    -- ---------------------------------------------------------
    if @object_id is null
    begin
        raiserror('create_default: table "%s" does not exist.', 16, 1, @full_name);
        return;
    end

    if not exists (
        select 1 from sys.columns
        where object_id = @object_id and name = @col
    )
    begin
        raiserror('create_default: column "%s" does not exist on "%s".', 16, 1, @col, @full_name);
        return;
    end

    -- ---------------------------------------------------------
    -- 4. Look up the existing default (name + definition) in one go.
    -- ---------------------------------------------------------
    declare @existing_constraint sysname;
    declare @existing_definition nvarchar(max);

    select
        @existing_constraint = dc.name,
        @existing_definition = dc.definition
    from sys.default_constraints dc
    join sys.columns c
      on c.object_id = dc.parent_object_id
     and c.column_id = dc.parent_column_id
    where dc.parent_object_id = @object_id
      and c.name = @col;

    if @existing_constraint is not null
    begin
        -- 4a. Same value: no-op.
        if $(SchemaName).default_equals(@existing_definition, @value) = 1
        begin
            print 'create_default: default already exists; nothing to do.';
            return;
        end

        -- 4b. Different value: drop the old constraint.
        declare @drop_sql nvarchar(max) =
            N'alter table ' + @full_name
          + N' drop constraint ' + quotename(@existing_constraint) + N';';
        exec sp_executesql @drop_sql;
        print 'create_default: dropped existing constraint "' + @existing_constraint + '".';
    end

    -- ---------------------------------------------------------
    -- 5. Determine the constraint name.
    -- ---------------------------------------------------------
    declare @constraint_name sysname =
        isnull(@name, N'DF_' + @table + N'_' + @col);

    -- ---------------------------------------------------------
    -- 6. Create the new default constraint.
    -- ---------------------------------------------------------
    declare @add_sql nvarchar(max) =
        N'alter table ' + @full_name
      + N' ADD constraint ' + quotename(@constraint_name)
      + N' DEFAULT ' + @value
      + N' FOR ' + quotename(@col) + N';';
    exec sp_executesql @add_sql;

    print 'create_default: created constraint "' + @constraint_name + '" on '
        + @full_name + N'.' + quotename(@col) + '.';
end;
go

/* =============================================
   $(SchemaName).create_def
   =============================================
   Thin wrapper; all behavior and errors are those of $(SchemaName).create_default.

   Example:
     exec m.create_def @column = N'sales.Products.Price',
                        @value  = N'0';
   ============================================= */
create or alter procedure $(SchemaName).create_def
(
    @column $(SchemaName).object_name,
    @value  nvarchar(max),
    @name   sysname = null
)
as
begin
    set nocount on;

    exec $(SchemaName).create_default @column, @value, @name
end
go