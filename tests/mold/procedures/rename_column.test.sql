set ansi_nulls on;
set quoted_identifier on;
set arithabort on;
go

-- =============================================
-- Tests for $(SchemaName).rename_column
-- =============================================

create or alter procedure dbo.rename_column_teardown
as
begin
    if object_id(N'dbo.__sstr_rename_child', N'U') is not null
        drop table dbo.__sstr_rename_child;

    if object_id(N'dbo.__sstr_rename_tbl', N'U') is not null
        drop table dbo.__sstr_rename_tbl;

    if object_id(N'dbo.__sstr_rename_err_tbl', N'U') is not null
        drop table dbo.__sstr_rename_err_tbl;

    if object_id(N'dbo.__sstr_rename_sys_tbl', N'U') is not null
        drop table dbo.__sstr_rename_sys_tbl;

    if object_id(N'dbo.__sstr_rename_idx_tbl', N'U') is not null
        drop table dbo.__sstr_rename_idx_tbl;

    if object_id(N'dbo.__sstr_rename_under_tbl', N'U') is not null
        drop table dbo.__sstr_rename_under_tbl;
end
go

create or alter procedure dbo.rename_column_setup
as
begin
    set ansi_nulls on;
    set quoted_identifier on;
    set arithabort on;
    set ansi_padding on;
    set ansi_warnings on;
    set concat_null_yields_null on;
    set numeric_roundabort off;

    exec dbo.rename_column_teardown;

    create table dbo.__sstr_rename_tbl
    (
        [Id]     int           not null constraint [PK_rename_tbl] primary key,
        [Price]  decimal(18,2) not null
                     constraint [DF_rename_tbl_Price] default (0)
                     constraint [CK_rename_tbl_Price] check ([Price] >= 0),
        [Qty]    int           not null,
        [Total]  as ([Price] * [Qty]) persisted,
        [Total2] as ([Price] + [Qty])
    );

    create index [IX_rename_tbl_Price] on dbo.__sstr_rename_tbl([Price]);

    alter table dbo.__sstr_rename_tbl
        add constraint [UQ_rename_tbl_Price] unique ([Price]);

    create table dbo.__sstr_rename_child
    (
        [Id]       int           not null constraint [PK_rename_child] primary key,
        [PriceRef] decimal(18,2) not null,
        constraint [FK_rename_child_PriceRef_rename_tbl]
            foreign key ([PriceRef]) references dbo.__sstr_rename_tbl([Price])
    );

    create table dbo.__sstr_rename_err_tbl
    (
        [Id]        int not null,
        [Price]     int null,
        [RealPrice] int null
    );

    create table dbo.__sstr_rename_sys_tbl
    (
        [Id]    int not null constraint [PK_rename_sys_tbl] primary key,
        [Price] int null default (0) check ([Price] >= 0)
    );

    create table dbo.__sstr_rename_idx_tbl
    (
        [Id]    int not null constraint [PK_rename_idx_tbl] primary key,
        [Price] int not null,
        [Total] as ([Price] * 2) persisted
    );

    create index [IX_rename_idx_tbl_Total] on dbo.__sstr_rename_idx_tbl([Total]);

    create table dbo.__sstr_rename_under_tbl
    (
        [Id]         int not null constraint [PK_rename_under_tbl] primary key,
        [unit_price] int not null constraint [DF_rename_under_tbl_unit_price] default (0)
    );

    create index [IX_rename_under_tbl_unit_price] on dbo.__sstr_rename_under_tbl([unit_price]);
end
go

/*
-- 1. Renames the column.
create or alter procedure sstr.rename_column_renames_column
as
begin
    exec dbo.rename_column_setup;

    exec $(SchemaName).rename_column @spec = N'{
        "from": "dbo.__sstr_rename_tbl.Price",
        "to":   "RealPrice"
    }';

    declare @new_exists bit = $(SchemaName).column_exists(N'dbo.__sstr_rename_tbl.RealPrice');
    declare @old_exists bit = $(SchemaName).column_exists(N'dbo.__sstr_rename_tbl.Price');

    exec Assert.Equals @new_exists, 1, 'new column exists';
    exec Assert.Equals @old_exists, 0, 'old column is gone';

    exec dbo.rename_column_teardown;
end
go

-- 2. Missing column is a warning and a no-op.
create or alter procedure sstr.rename_column_missing_column_is_noop
as
begin
    exec dbo.rename_column_setup;

    exec $(SchemaName).rename_column @spec = N'{
        "from": "dbo.__sstr_rename_tbl.NoSuchColumn",
        "to":   "Whatever"
    }';

    declare @old_exists bit = $(SchemaName).column_exists(N'dbo.__sstr_rename_tbl.Price');
    declare @new_exists bit = $(SchemaName).column_exists(N'dbo.__sstr_rename_tbl.Whatever');

    exec Assert.Equals @old_exists, 1, 'existing column untouched';
    exec Assert.Equals @new_exists, 0, 'no new column';

    exec dbo.rename_column_teardown;
end
go

-- 3. Missing table is a warning and a no-op.
create or alter procedure sstr.rename_column_missing_table_is_noop
as
begin
    exec dbo.rename_column_setup;

    exec $(SchemaName).rename_column @spec = N'{
        "from": "dbo.__sstr_no_such_rename_table.Col",
        "to":   "Renamed"
    }';

    declare @exists bit = $(SchemaName).table_exists(N'dbo.__sstr_no_such_rename_table');

    exec Assert.Equals @exists, 0, 'table was not created';

    exec dbo.rename_column_teardown;
end
go

-- 4. Same source and target name is a no-op.
create or alter procedure sstr.rename_column_same_name_is_noop
as
begin
    exec dbo.rename_column_setup;

    exec $(SchemaName).rename_column @spec = N'{
        "from": "dbo.__sstr_rename_tbl.Price",
        "to":   "Price"
    }';

    declare @exists bit = $(SchemaName).column_exists(N'dbo.__sstr_rename_tbl.Price');

    exec Assert.Equals @exists, 1, 'column still exists';

    exec dbo.rename_column_teardown;
end
go

-- 5. Computed columns are recreated, including the persisted flag.
create or alter procedure sstr.rename_column_recreates_computed_columns
as
begin
    exec dbo.rename_column_setup;

    exec $(SchemaName).rename_column @spec = N'{
        "from": "dbo.__sstr_rename_tbl.Price",
        "to":   "RealPrice"
    }';

    declare @is_comp1 bit, @persisted1 bit, @def1 nvarchar(max);

    select
        @is_comp1   = [is_computed],
        @persisted1 = [is_persisted],
        @def1       = [computed_definition]
    from $(SchemaName).column_info(N'dbo.__sstr_rename_tbl.Total');

    declare @has_new1 bit = case when charindex(N'[RealPrice]', @def1) > 0 then 1 else 0 end;
    declare @has_old1 bit = case when charindex(N'[Price]', @def1) > 0 then 1 else 0 end;

    exec Assert.Equals @is_comp1,   1, 'Total is still computed';
    exec Assert.Equals @persisted1, 1, 'Total is still persisted';
    exec Assert.Equals @has_new1,   1, 'Total uses the new column name';
    exec Assert.Equals @has_old1,   0, 'Total no longer uses the old column name';

    declare @is_comp2 bit, @persisted2 bit, @def2 nvarchar(max);

    select
        @is_comp2   = [is_computed],
        @persisted2 = [is_persisted],
        @def2       = [computed_definition]
    from $(SchemaName).column_info(N'dbo.__sstr_rename_tbl.Total2');

    declare @has_new2 bit = case when charindex(N'[RealPrice]', @def2) > 0 then 1 else 0 end;

    exec Assert.Equals @is_comp2,   1, 'Total2 is still computed';
    exec Assert.Equals @persisted2, 0, 'Total2 is still not persisted';
    exec Assert.Equals @has_new2,   1, 'Total2 uses the new column name';

    exec dbo.rename_column_teardown;
end
go

-- 6. Recreated computed columns still evaluate correctly.
create or alter procedure sstr.rename_column_preserves_computed_values
as
begin
    exec dbo.rename_column_setup;

    exec $(SchemaName).rename_column @spec = N'{
        "from": "dbo.__sstr_rename_tbl.Price",
        "to":   "RealPrice"
    }';

    insert into dbo.__sstr_rename_tbl ([Id], [RealPrice], [Qty])
    values (1, 10, 3);

    declare @total int, @total2 int;

    select
        @total  = [Total],
        @total2 = [Total2]
    from dbo.__sstr_rename_tbl
    where [Id] = 1;

    exec Assert.Equals @total,  30, 'Total still computes';
    exec Assert.Equals @total2, 13, 'Total2 still computes';

    exec dbo.rename_column_teardown;
end
go

-- 7. Related constraint and index names are renamed.
create or alter procedure sstr.rename_column_renames_related_objects
as
begin
    exec dbo.rename_column_setup;

    exec $(SchemaName).rename_column @spec = N'{
        "from": "dbo.__sstr_rename_tbl.Price",
        "to":   "RealPrice"
    }';

    declare @df bit = case when object_id(N'dbo.DF_rename_tbl_RealPrice', N'D') is not null then 1 else 0 end;
    declare @ck bit = case when object_id(N'dbo.CK_rename_tbl_RealPrice', N'C') is not null then 1 else 0 end;
    declare @uq bit = case when object_id(N'dbo.UQ_rename_tbl_RealPrice', N'UQ') is not null then 1 else 0 end;
    declare @ix bit = case when exists
                            (
                                select 1
                                from sys.indexes
                                where [object_id] = object_id(N'dbo.__sstr_rename_tbl')
                                  and [name] = N'IX_rename_tbl_RealPrice'
                            ) then 1 else 0 end;
    declare @pk bit = case when object_id(N'dbo.PK_rename_tbl', N'PK') is not null then 1 else 0 end;

    exec Assert.Equals @df, 1, 'default constraint renamed';
    exec Assert.Equals @ck, 1, 'check constraint renamed';
    exec Assert.Equals @uq, 1, 'unique constraint renamed';
    exec Assert.Equals @ix, 1, 'index renamed';
    exec Assert.Equals @pk, 1, 'primary key name untouched';

    exec dbo.rename_column_teardown;
end
go

-- 8. A column name that itself contains underscores is matched as one token.
create or alter procedure sstr.rename_column_handles_underscored_column
as
begin
    exec dbo.rename_column_setup;

    exec $(SchemaName).rename_column @spec = N'{
        "from": "dbo.__sstr_rename_under_tbl.unit_price",
        "to":   "real_price"
    }';

    declare @new_exists bit = $(SchemaName).column_exists(N'dbo.__sstr_rename_under_tbl.real_price');
    declare @df bit = case when object_id(N'dbo.DF_rename_under_tbl_real_price', N'D') is not null then 1 else 0 end;
    declare @ix bit = case when exists
                            (
                                select 1
                                from sys.indexes
                                where [object_id] = object_id(N'dbo.__sstr_rename_under_tbl')
                                  and [name] = N'IX_rename_under_tbl_real_price'
                            ) then 1 else 0 end;

    exec Assert.Equals @new_exists, 1, 'underscored column renamed';
    exec Assert.Equals @df,         1, 'default name uses the whole column token';
    exec Assert.Equals @ix,         1, 'index name uses the whole column token';

    exec dbo.rename_column_teardown;
end
go

-- 9. Default and check constraint definitions follow the new column.
create or alter procedure sstr.rename_column_preserves_constraint_definitions
as
begin
    exec dbo.rename_column_setup;

    exec $(SchemaName).rename_column @spec = N'{
        "from": "dbo.__sstr_rename_tbl.Price",
        "to":   "RealPrice"
    }';

    declare @has_default bit = $(SchemaName).default_exists(N'dbo.__sstr_rename_tbl.RealPrice', N'0');

    declare @ck_def nvarchar(max);
    select @ck_def = [definition]
    from sys.check_constraints
    where [name] = N'CK_rename_tbl_RealPrice';

    declare @ck_has_new bit = case when charindex(N'[RealPrice]', @ck_def) > 0 then 1 else 0 end;

    exec Assert.Equals @has_default, 1, 'default still applies';
    exec Assert.Equals @ck_has_new,  1, 'check uses the new column';

    insert into dbo.__sstr_rename_tbl ([Id], [Qty]) values (2, 5);

    declare @price int;

    select @price = [RealPrice]
    from dbo.__sstr_rename_tbl
    where [Id] = 2;

    exec Assert.Equals @price, 0, 'default value applied';

    exec dbo.rename_column_teardown;
end
go

-- 10. Renaming the parent column updates the FK but leaves its name alone
--    (the FK name contains the child column, not the parent column).
create or alter procedure sstr.rename_column_updates_fk_metadata
as
begin
    exec dbo.rename_column_setup;

    exec $(SchemaName).rename_column @spec = N'{
        "from": "dbo.__sstr_rename_tbl.Price",
        "to":   "RealPrice"
    }';

    declare @fk_exists bit = case when object_id(N'dbo.FK_rename_child_PriceRef_rename_tbl', N'F') is not null then 1 else 0 end;

    declare @parent_col sysname;
    select @parent_col = pc.[name]
    from            sys.foreign_key_columns fkc
        inner join  sys.columns pc
            on  pc.[object_id] = fkc.[referenced_object_id]
            and pc.[column_id]  = fkc.[referenced_column_id]
        inner join  sys.foreign_keys fk
            on  fk.[object_id] = fkc.[constraint_object_id]
    where fk.[name] = N'FK_rename_child_PriceRef_rename_tbl';

    exec Assert.Equals @fk_exists,   1,           'fk still exists';
    exec Assert.Equals @parent_col,  N'RealPrice', 'fk references the new column';

    exec dbo.rename_column_teardown;
end
go

-- 11. Renaming the child column renames the FK name.
create or alter procedure sstr.rename_column_renames_fk_name
as
begin
    exec dbo.rename_column_setup;

    exec $(SchemaName).rename_column @spec = N'{
        "from": "dbo.__sstr_rename_child.PriceRef",
        "to":   "ParentPrice"
    }';

    declare @new_fk bit = case when object_id(N'dbo.FK_rename_child_ParentPrice_rename_tbl', N'F') is not null then 1 else 0 end;
    declare @old_fk bit = case when object_id(N'dbo.FK_rename_child_PriceRef_rename_tbl', N'F') is not null then 1 else 0 end;

    exec Assert.Equals @new_fk, 1, 'fk name renamed';
    exec Assert.Equals @old_fk, 0, 'old fk name gone';

    exec dbo.rename_column_teardown;
end
go

-- 12. System-named constraints are not renamed.
create or alter procedure sstr.rename_column_skips_system_named_objects
as
begin
    exec dbo.rename_column_setup;

    declare @df_name sysname, @ck_name sysname;

    select @df_name = dc.[name]
    from            sys.default_constraints dc
        inner join  sys.columns c
            on  c.[object_id] = dc.[parent_object_id]
            and c.[column_id] = dc.[parent_column_id]
    where dc.[parent_object_id] = object_id(N'dbo.__sstr_rename_sys_tbl')
      and c.[name] = N'Price';

    select @ck_name = cc.[name]
    from            sys.check_constraints cc
        inner join  sys.columns c
            on  c.[object_id] = cc.[parent_object_id]
            and c.[column_id] = cc.[parent_column_id]
    where cc.[parent_object_id] = object_id(N'dbo.__sstr_rename_sys_tbl')
      and c.[name] = N'Price';

    exec $(SchemaName).rename_column @spec = N'{
        "from": "dbo.__sstr_rename_sys_tbl.Price",
        "to":   "RealPrice"
    }';

    declare @df_still bit = case when object_id(N'dbo.' + @df_name, N'D') is not null then 1 else 0 end;
    declare @ck_still bit = case when object_id(N'dbo.' + @ck_name, N'C') is not null then 1 else 0 end;
    declare @renamed_count int =
        (
            select count(*)
            from sys.objects
            where [parent_object_id] = object_id(N'dbo.__sstr_rename_sys_tbl')
              and [name] like N'%RealPrice%'
        );

    exec Assert.Equals @df_still,      1, 'system default kept its name';
    exec Assert.Equals @ck_still,      1, 'system check kept its name';
    exec Assert.Equals @renamed_count, 0, 'no system object renamed';

    exec dbo.rename_column_teardown;
end
go

-- 13. Dry run does not change the schema.
create or alter procedure sstr.rename_column_dry_run_is_side_effect_free
as
begin
    exec dbo.rename_column_setup;

    exec $(SchemaName).rename_column @spec = N'{
        "from":   "dbo.__sstr_rename_tbl.Price",
        "to":     "RealPrice",
        "dryRun": true
    }';

    declare @old_exists bit = $(SchemaName).column_exists(N'dbo.__sstr_rename_tbl.Price');
    declare @new_exists bit = $(SchemaName).column_exists(N'dbo.__sstr_rename_tbl.RealPrice');
    declare @total_exists bit = $(SchemaName).column_exists(N'dbo.__sstr_rename_tbl.Total');

    exec Assert.Equals @old_exists,   1, 'old column still exists';
    exec Assert.Equals @new_exists,   0, 'new column not created';
    exec Assert.Equals @total_exists, 1, 'computed column still exists';

    exec dbo.rename_column_teardown;
end
go

-- 14. Re-running the same rename is a no-op.
create or alter procedure sstr.rename_column_is_idempotent
as
begin
    exec dbo.rename_column_setup;

    exec $(SchemaName).rename_column @spec = N'{
        "from": "dbo.__sstr_rename_tbl.Price",
        "to":   "RealPrice"
    }';

    exec $(SchemaName).rename_column @spec = N'{
        "from": "dbo.__sstr_rename_tbl.Price",
        "to":   "RealPrice"
    }';

    declare @new_exists bit = $(SchemaName).column_exists(N'dbo.__sstr_rename_tbl.RealPrice');
    declare @total_exists bit = $(SchemaName).column_exists(N'dbo.__sstr_rename_tbl.Total');

    exec Assert.Equals @new_exists,   1, 'column still there';
    exec Assert.Equals @total_exists, 1, 'computed column still there';

    exec dbo.rename_column_teardown;
end
go
*/

-- 15. Invalid JSON raises 50000.
create or alter procedure dbo.rename_column_invalid_json_internal
as
begin
    exec $(SchemaName).rename_column @spec = N'{ not json';
end
go

create or alter procedure sstr.rename_column_invalid_json_raises
as
begin
    exec Assert.Raises 'dbo.rename_column_invalid_json_internal', 50000;
end
go
/*
-- 16. Missing "from" raises 50000.
create or alter procedure dbo.rename_column_missing_from_internal
as
begin
    exec $(SchemaName).rename_column @spec = N'{
        "to": "RealPrice"
    }';
end
go

create or alter procedure sstr.rename_column_missing_from_raises
as
begin
    exec Assert.Raises 'dbo.rename_column_missing_from_internal', 50000;
end
go

-- 17. Missing "to" raises 50000.
create or alter procedure dbo.rename_column_missing_to_internal
as
begin
    exec $(SchemaName).rename_column @spec = N'{
        "from": "dbo.__sstr_rename_err_tbl.Price"
    }';
end
go

create or alter procedure sstr.rename_column_missing_to_raises
as
begin
    exec Assert.Raises 'dbo.rename_column_missing_to_internal', 50000;
end
go

-- 18. Invalid column reference raises 50000.
create or alter procedure dbo.rename_column_invalid_ref_internal
as
begin
    exec $(SchemaName).rename_column @spec = N'{
        "from": "Price",
        "to":   "RealPrice"
    }';
end
go

create or alter procedure sstr.rename_column_invalid_ref_raises
as
begin
    exec Assert.Raises 'dbo.rename_column_invalid_ref_internal', 50000;
end
go

-- 19. Existing target column raises 50000.
create or alter procedure dbo.rename_column_target_exists_internal
as
begin
    exec $(SchemaName).rename_column @spec = N'{
        "from": "dbo.__sstr_rename_err_tbl.Price",
        "to":   "RealPrice"
    }';
end
go

create or alter procedure sstr.rename_column_target_exists_raises
as
begin
    exec dbo.rename_column_setup;

    exec Assert.Raises 'dbo.rename_column_target_exists_internal', 50000;

    declare @old_exists bit = $(SchemaName).column_exists(N'dbo.__sstr_rename_err_tbl.Price');
    declare @new_exists bit = $(SchemaName).column_exists(N'dbo.__sstr_rename_err_tbl.RealPrice');

    exec Assert.Equals @old_exists, 1, 'source column untouched';
    exec Assert.Equals @new_exists, 1, 'target column untouched';

    exec dbo.rename_column_teardown;
end
go

-- 20. An indexed computed column blocks the rename with 50010.
create or alter procedure dbo.rename_column_indexed_computed_internal
as
begin
    exec $(SchemaName).rename_column @spec = N'{
        "from": "dbo.__sstr_rename_idx_tbl.Price",
        "to":   "RealPrice"
    }';
end
go

create or alter procedure sstr.rename_column_indexed_computed_raises
as
begin
    exec dbo.rename_column_setup;

    exec Assert.Raises 'dbo.rename_column_indexed_computed_internal', 50010;

    declare @old_exists bit = $(SchemaName).column_exists(N'dbo.__sstr_rename_idx_tbl.Price');

    exec Assert.Equals @old_exists, 1, 'column untouched after dependency block';

    exec dbo.rename_column_teardown;
end
go
*/