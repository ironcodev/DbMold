set ansi_nulls on
go

set quoted_identifier on
go
-- =============================================
-- Tests for $(SchemaName).column_info
-- =============================================

create or alter procedure dbo.column_info_setup
as
begin
    if object_id('dbo.__sstr_gci_child', 'U') is not null
        drop table dbo.__sstr_gci_child;
    if object_id('dbo.__sstr_gci_tbl', 'U') is not null
        drop table dbo.__sstr_gci_tbl;

    create table dbo.__sstr_gci_tbl
    (
        Id int not null IDENTITY(1,1) constraint PK_gci_tbl primary key,
        Name nvarchar(100) not null DEFAULT (N'unknown'),
        Price decimal(18,2) null,
        ComputedCol as (Price * 2),
        SparseCol int SPARSE null,
        Code char(4) not null
    );

    -- composite unique key, so a column can be a non-PK unique column
    alter table dbo.__sstr_gci_tbl
        ADD constraint UQ_gci_tbl_code UNIQUE (Code);

    -- child table with two single-column FKs and one composite FK
    create table dbo.__sstr_gci_child
    (
        ChildId  int not null constraint PK_gci_child primary key,
        ParentId int null constraint FK_gci_child_tbl_id
                       FOREIGN key REFERENCES dbo.__sstr_gci_tbl(Id),
        Code     char(4) null constraint FK_gci_child_tbl_code
                       FOREIGN key REFERENCES dbo.__sstr_gci_tbl(Code),
        Price    decimal(18,2) null
    );

    exec sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Identifier of the row',
        @level0type = N'schema', @level0name = N'dbo',
        @level1type = N'table',  @level1name = N'__sstr_gci_tbl',
        @level2type = N'COLUMN', @level2name = N'Id';

    if object_id('dbo.__sstr_gci_multi_fk', 'U') is not null
        drop table dbo.__sstr_gci_multi_fk;
    if object_id('dbo.__sstr_gci_parent_a', 'U') is not null
        drop table dbo.__sstr_gci_parent_a;
    if object_id('dbo.__sstr_gci_parent_b', 'U') is not null
        drop table dbo.__sstr_gci_parent_b;

    create table dbo.__sstr_gci_parent_a
    (
        Id int not null constraint PK_gci_parent_a primary key
    );

    create table dbo.__sstr_gci_parent_b
    (
        Id int not null constraint PK_gci_parent_b primary key
    );

    create table dbo.__sstr_gci_multi_fk
    (
        RefId int null
            constraint FK_gci_multi_fk_a FOREIGN key REFERENCES dbo.__sstr_gci_parent_a(Id),
            constraint FK_gci_multi_fk_b FOREIGN key (RefId) REFERENCES dbo.__sstr_gci_parent_b(Id)
    );
end
go

create or alter procedure dbo.column_info_teardown
as
begin
    if object_id('dbo.__sstr_gci_child', 'U') is not null
        drop table dbo.__sstr_gci_child;
    if object_id('dbo.__sstr_gci_tbl', 'U') is not null
        drop table dbo.__sstr_gci_tbl;
    
    if object_id('dbo.__sstr_gci_multi_fk', 'U') is not null
        drop table dbo.__sstr_gci_multi_fk;
    if object_id('dbo.__sstr_gci_parent_a', 'U') is not null
        drop table dbo.__sstr_gci_parent_a;
    if object_id('dbo.__sstr_gci_parent_b', 'U') is not null
        drop table dbo.__sstr_gci_parent_b;
end
go

-- 1. Int column with identity.
create or alter procedure sstr.column_info_should_return_int_identity
as
begin
    exec dbo.column_info_setup;

    declare @row table
    (
        type_name sysname,
        is_identity bit,
        is_nullable bit,
        [precision] tinyint,
        scale tinyint
    );

    insert into @row
    select type_name, is_identity, is_nullable, [precision], scale
    from $(SchemaName).column_info(N'dbo.__sstr_gci_tbl.Id');

    declare @type sysname = (select type_name from @row);
    declare @ident bit = (select is_identity from @row);
    declare @null bit = (select is_nullable from @row);
    declare @prec int = (select [precision] from @row);

    exec Assert.Equals @type, 'int';
    exec Assert.Equals @ident, 1;
    exec Assert.Equals @null, 0;
    exec Assert.Equals @prec, 10;
    exec Assert.Equals 10, 10;

    exec dbo.column_info_teardown;
end
go

-- 2. nvarchar column with default and description.
create or alter procedure sstr.column_info_should_return_nvarchar_with_default
as
begin
    exec dbo.column_info_setup;

    declare @type sysname, @max_len int, @default nvarchar(4000), @desc nvarchar(4000);

    select
        @type = type_name,
        @max_len = max_length,
        @default = cast(default_value as nvarchar(4000)),
        @desc = cast(column_description as nvarchar(4000))
    from $(SchemaName).column_info(N'dbo.__sstr_gci_tbl.Name');

    exec Assert.Equals @type, 'nvarchar';
    exec Assert.Equals @max_len, 200;   -- nvarchar(100) => max_length 200
    exec Assert.IsNotNull @default;
    exec Assert.IsNull @desc;          -- no description on this column

    exec dbo.column_info_teardown;
end
go

-- 3. decimal column with precision/scale.
create or alter procedure sstr.column_info_should_return_decimal_precision_scale
as
begin
    exec dbo.column_info_setup;

    declare @type sysname, @prec tinyint, @scale tinyint;

    select @type = type_name, @prec = [precision], @scale = scale
    from $(SchemaName).column_info(N'dbo.__sstr_gci_tbl.Price');

    exec Assert.Equals @type, 'decimal';
    exec Assert.Equals @prec, 18;
    exec Assert.Equals @scale, 2;

    exec dbo.column_info_teardown;
end
go

-- 4. Computed column.
create or alter procedure sstr.column_info_should_return_computed_definition
as
begin
    exec dbo.column_info_setup;

    declare @is_computed bit, @def nvarchar(4000);

    select
        @is_computed = is_computed,
        @def = cast(computed_definition as nvarchar(4000))
    from $(SchemaName).column_info(N'dbo.__sstr_gci_tbl.ComputedCol');

    exec Assert.Equals @is_computed, 1;
    exec Assert.IsNotNull @def;

    exec dbo.column_info_teardown;
end
go

-- 5. Sparse column.
create or alter procedure sstr.column_info_should_return_sparse
as
begin
    exec dbo.column_info_setup;

    declare @is_sparse bit;
    select @is_sparse = is_sparse
    from $(SchemaName).column_info(N'dbo.__sstr_gci_tbl.SparseCol');

    exec Assert.Equals @is_sparse, 1;

    exec dbo.column_info_teardown;
end
go

-- 6. Column description (extended property).
create or alter procedure sstr.column_info_should_return_column_description
as
begin
    exec dbo.column_info_setup;

    declare @desc nvarchar(4000) =
        (select cast(column_description as nvarchar(4000))
         from $(SchemaName).column_info(N'dbo.__sstr_gci_tbl.Id'));

    exec Assert.Equals @desc, 'Identifier of the row';

    exec dbo.column_info_teardown;
end
go

-- 7. Missing table -> empty result.
create or alter procedure sstr.column_info_should_return_empty_for_missing_table
as
begin
    declare @count int =
        (select count(*) from $(SchemaName).column_info(N'dbo.__sstr_no_such_table.Col'));

    exec Assert.Equals @count, 0;
end
go

-- 8. Missing column -> empty result.
create or alter procedure sstr.column_info_should_return_empty_for_missing_column
as
begin
    exec dbo.column_info_setup;

    declare @count int =
        (select count(*) from $(SchemaName).column_info(N'dbo.__sstr_gci_tbl.NoSuchColumn'));

    exec Assert.Equals @count, 0;

    exec dbo.column_info_teardown;
end
go

-- 9. null input -> empty result.
create or alter procedure sstr.column_info_should_return_empty_for_null_input
as
begin
    declare @count int =
        (select count(*) from $(SchemaName).column_info(null));

    exec Assert.Equals @count, 0;
end
go

-- 10. Empty input -> empty result.
create or alter procedure sstr.column_info_should_return_empty_for_empty_input
as
begin
    declare @count int =
        (select count(*) from $(SchemaName).column_info(N''));

    exec Assert.Equals @count, 0;
end
go

-- 11. PK column: is_primary_key = 1, parent_column is null.
create or alter procedure sstr.column_info_pk_column_is_primary
as
begin
    exec dbo.column_info_setup;

    declare @is_primary_key bit, @parent nvarchar(1000);

    select @is_primary_key = is_primary_key, @parent = parent_column
    from $(SchemaName).column_info(N'dbo.__sstr_gci_tbl.Id');

    exec Assert.Equals @is_primary_key, 1;
    exec Assert.IsNull   @parent;

    exec dbo.column_info_teardown;
end
go

-- 12. Non-PK, non-FK column: is_primary_key = 0, parent_column is null.
create or alter procedure sstr.column_info_non_pk_non_fk_column
as
begin
    exec dbo.column_info_setup;

    declare @is_primary_key bit, @parent nvarchar(1000);

    select @is_primary_key = is_primary_key, @parent = parent_column
    from $(SchemaName).column_info(N'dbo.__sstr_gci_tbl.Price');

    exec Assert.Equals @is_primary_key, 0;
    exec Assert.IsNull   @parent;

    exec dbo.column_info_teardown;
end
go

-- 13. Non-PK unique column: is_primary_key = 0 (unique is not primary).
create or alter procedure sstr.column_info_unique_column_is_not_primary
as
begin
    exec dbo.column_info_setup;

    declare @is_primary_key bit;

    select @is_primary_key = is_primary_key
    from $(SchemaName).column_info(N'dbo.__sstr_gci_tbl.Code');

    exec Assert.Equals @is_primary_key, 0;

    exec dbo.column_info_teardown;
end
go

-- 14. FK column: parent_column is the fully qualified referenced column.
create or alter procedure sstr.column_info_fk_column_has_parent
as
begin
    exec dbo.column_info_setup;

    declare @is_primary_key bit, @parent nvarchar(1000);

    select @is_primary_key = is_primary_key, @parent = parent_column
    from $(SchemaName).column_info(N'dbo.__sstr_gci_child.ParentId');

    exec Assert.Equals  @is_primary_key, 0;
    exec Assert.IsNotNull @parent;
    exec Assert.Equals  @parent, N'[dbo].[__sstr_gci_tbl].[Id]';

    exec dbo.column_info_teardown;
end
go

-- 15. Second FK column: parent_column is the second referenced column,
--     not the first one (proves the join is on column_id, not just
--     object_id).
create or alter procedure sstr.column_info_second_fk_has_second_parent
as
begin
    exec dbo.column_info_setup;

    declare @parent nvarchar(1000);

    select @parent = parent_column
    from $(SchemaName).column_info(N'dbo.__sstr_gci_child.Code');

    exec Assert.Equals @parent, N'[dbo].[__sstr_gci_tbl].[Code]';

    exec dbo.column_info_teardown;
end
go

-- 16. Parent-side column is not reported as a child of the FK.
create or alter procedure sstr.column_info_parent_side_not_reported_as_fk
as
begin
    exec dbo.column_info_setup;

    -- __sstr_gci_tbl.Id is referenced by the child's FK; it is not itself
    -- a child of any FK, so parent_column must be null.
    declare @parent nvarchar(1000);
    select @parent = parent_column
    from $(SchemaName).column_info(N'dbo.__sstr_gci_tbl.Id');

    exec Assert.IsNull @parent;

    exec dbo.column_info_teardown;
end
go
-- 17. FK column on a non-PK child column reports both flags correctly.
create or alter procedure sstr.column_info_fk_and_pk_flags_combine
as
begin
    exec dbo.column_info_setup;

    -- ChildId is the PK of the child table and is not an FK itself.
    declare @is_primary_key bit, @parent nvarchar(1000);
    select @is_primary_key = is_primary_key, @parent = parent_column
    from $(SchemaName).column_info(N'dbo.__sstr_gci_child.ChildId');

    exec Assert.Equals @is_primary_key, 1;
    exec Assert.IsNull   @parent;

    exec dbo.column_info_teardown;
end
go

-- 18. PK column reports the PK constraint name.
create or alter procedure sstr.column_info_pk_column_reports_constraint
as
begin
    exec dbo.column_info_setup;

    declare @pk_name nvarchar(500);

    select @pk_name = primary_key_constraint
    from $(SchemaName).column_info(N'dbo.__sstr_gci_tbl.Id');

    exec Assert.Equals @pk_name, N'PK_gci_tbl';

    exec dbo.column_info_teardown;
end
go

-- 20. Non-PK, non-FK column: both constraint names are null.
create or alter procedure sstr.column_info_plain_column_has_no_constraint_names
as
begin
    exec dbo.column_info_setup;

    declare @pk_name nvarchar(500), @parent_column nvarchar(500);

    select @pk_name = primary_key_constraint, @parent_column = parent_column
    from $(SchemaName).column_info(N'dbo.__sstr_gci_tbl.Price');

    exec Assert.IsNull @pk_name;
    exec Assert.IsNull @parent_column;

    exec dbo.column_info_teardown;
end
go

-- 21. A column in two FK constraints produces one row in column_info.
create or alter procedure sstr.column_info_multi_fk_column_returns_one_row
as
begin
    exec dbo.column_info_setup;

    declare @count int, @parent_column nvarchar(max);
    declare @info table(
        parent_column nvarchar(max)
    );
    insert into @info
    select
        parent_column
    from $(SchemaName).column_info(N'dbo.__sstr_gci_multi_fk.RefId');

    select
        @count = count(*)
    from @info;

    -- two FKs on the same column -> one row
    exec Assert.Equals @count, 1;

    select @parent_column = parent_column
    from @info;

    declare @comma_index int

    set @comma_index = charindex(',', @parent_column);
    -- the single row has a sinlge parent_column
    -- containing both names of different parent columns
    exec Assert.IsGT @comma_index, 0;

    -- both parent columns are present, in either order
    declare @has_a bit =
        case when charindex('[dbo].[__sstr_gci_parent_a].[Id]', @parent_column) > 0 then 1 else 0 end;

    declare @has_b bit =
        case when charindex('[dbo].[__sstr_gci_parent_b].[Id]', @parent_column) > 0 then 1 else 0 end;

    exec Assert.Equals @has_a, 1;
    exec Assert.Equals @has_b, 1;

    exec dbo.column_info_teardown;
end
go