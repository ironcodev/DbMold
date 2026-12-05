-- =============================================
-- Tests for $(SchemaName).create_default
-- =============================================

create or alter procedure dbo.create_default_setup
as
begin
    if object_id('dbo.__sstr_cd_tbl', 'U') is not null
        drop table dbo.__sstr_cd_tbl;
    create table dbo.__sstr_cd_tbl
    (
        Id int not null,
        NoDefault int null,
        WithDefault int not null DEFAULT (0)
    );
end
go

create or alter procedure dbo.create_default_teardown
as
begin
    if object_id('dbo.__sstr_cd_tbl', 'U') is not null
        drop table dbo.__sstr_cd_tbl;
end
go

-- 1. Create a default on a column that has none.
create or alter procedure sstr.create_default_should_add_default_when_none
as
begin
    exec dbo.create_default_setup;

    exec $(SchemaName).create_default N'dbo.__sstr_cd_tbl.NoDefault', '42';

    declare @result bit = $(SchemaName).default_exists(N'dbo.__sstr_cd_tbl.NoDefault', N'42');
    exec Assert.Equals @result, 1;

    exec dbo.create_default_teardown;
end
go

-- 2. Idempotent.
create or alter procedure sstr.create_default_should_be_idempotent
as
begin
    exec dbo.create_default_setup;

    exec $(SchemaName).create_default N'dbo.__sstr_cd_tbl.NoDefault', '42';
    exec $(SchemaName).create_default N'dbo.__sstr_cd_tbl.NoDefault', '42';

    declare @count int =
        (select count(*) from sys.default_constraints dc
         join sys.columns c
           on c.object_id = dc.parent_object_id
          and c.column_id = dc.parent_column_id
         where dc.parent_object_id = object_id('dbo.__sstr_cd_tbl')
           and c.name = N'NoDefault');

    exec Assert.Equals @count, 1;

    exec dbo.create_default_teardown;
end
go

-- 3. Sync to new value.
create or alter procedure sstr.create_default_should_sync_to_new_value
as
begin
    exec dbo.create_default_setup;

    exec $(SchemaName).create_default N'dbo.__sstr_cd_tbl.NoDefault', '42';
    exec $(SchemaName).create_default N'dbo.__sstr_cd_tbl.NoDefault', '43';

    declare @new_val bit = $(SchemaName).default_exists(N'dbo.__sstr_cd_tbl.NoDefault', N'43');
    exec Assert.Equals @new_val, 1;

    declare @old_gone bit = $(SchemaName).default_exists(N'dbo.__sstr_cd_tbl.NoDefault', N'42');
    exec Assert.Equals @old_gone, 0;

    exec dbo.create_default_teardown;
end
go

-- 4. Replace an existing default.
create or alter procedure sstr.create_default_should_replace_existing_default
as
begin
    exec dbo.create_default_setup;

    exec $(SchemaName).create_default N'dbo.__sstr_cd_tbl.WithDefault', '99';

    declare @new_val bit = $(SchemaName).default_exists(N'dbo.__sstr_cd_tbl.WithDefault', N'99');
    exec Assert.Equals @new_val, 1;

    declare @old_gone bit = $(SchemaName).default_exists(N'dbo.__sstr_cd_tbl.WithDefault', N'0');
    exec Assert.Equals @old_gone, 0;

    exec dbo.create_default_teardown;
end
go

-- 5. Custom constraint name.
create or alter procedure sstr.create_default_should_honor_custom_name
as
begin
    exec dbo.create_default_setup;

    exec $(SchemaName).create_default
        N'dbo.__sstr_cd_tbl.NoDefault', '42', N'DF_Custom_NoDefault';

    declare @count int =
        (select count(*) from sys.default_constraints
         where name = N'DF_Custom_NoDefault'
           and parent_object_id = object_id('dbo.__sstr_cd_tbl'));

    exec Assert.Equals @count, 1;

    exec dbo.create_default_teardown;
end
go

-- 6. Default constraint name is DF_<table>_<column> when @name is null.
create or alter procedure sstr.create_default_should_use_default_name
as
begin
    exec dbo.create_default_setup;

    exec $(SchemaName).create_default N'dbo.__sstr_cd_tbl.NoDefault', '42';

    declare @count int =
        (select count(*) from sys.default_constraints
         where name = N'DF___sstr_cd_tbl_NoDefault'
           and parent_object_id = object_id('dbo.__sstr_cd_tbl'));

    exec Assert.Equals @count, 1;

    exec dbo.create_default_teardown;
end
go

-- 7. Missing table -> error.
create or alter procedure sstr.create_default_should_error_for_missing_table
as
begin
    declare @caught bit = 0;
    begin try
        exec $(SchemaName).create_default N'dbo.__sstr_no_such_table.Col', '0';
    end try
    begin catch
        set @caught = 1;
    end catch
    exec Assert.Equals @caught, 1;
end
go

-- 8. Missing column -> error.
create or alter procedure sstr.create_default_should_error_for_missing_column
as
begin
    exec dbo.create_default_setup;

    declare @caught bit = 0;
    begin try
        exec $(SchemaName).create_default N'dbo.__sstr_cd_tbl.NoSuchColumn', '0';
    end try
    begin catch
        set @caught = 1;
    end catch
    exec Assert.Equals @caught, 1;

    exec dbo.create_default_teardown;
end
go

-- 9. null column -> error.
create or alter procedure sstr.create_default_should_error_for_null_column
as
begin
    declare @caught bit = 0;
    begin try
        exec $(SchemaName).create_default null, '0';
    end try
    begin catch
        set @caught = 1;
    end catch
    exec Assert.Equals @caught, 1;
end
go

-- 10. null value -> error.
create or alter procedure sstr.create_default_should_error_for_null_value
as
begin
    exec dbo.create_default_setup;

    declare @caught bit = 0;
    begin try
        exec $(SchemaName).create_default N'dbo.__sstr_cd_tbl.NoDefault', null;
    end try
    begin catch
        set @caught = 1;
    end catch
    exec Assert.Equals @caught, 1;

    exec dbo.create_default_teardown;
end
go

-- 11. String default.
create or alter procedure sstr.create_default_should_handle_string_default
as
begin
    exec dbo.create_default_setup;

    exec $(SchemaName).create_default N'dbo.__sstr_cd_tbl.NoDefault', N'N''hello''';

    declare @result bit = $(SchemaName).default_exists(N'dbo.__sstr_cd_tbl.NoDefault', N'N''hello''');
    exec Assert.Equals @result, 1;

    exec dbo.create_default_teardown;
end
go