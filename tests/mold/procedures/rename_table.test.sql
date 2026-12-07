create or alter procedure dbo.rename_table_setup
as
begin
    set nocount on
    
    exec dbo.rename_table_teardown
    
    create table dbo.rt_src(id int);
    create table dbo.rt_dep(id int);
end
go

create or alter procedure dbo.rename_table_teardown
as
begin
    set nocount on

    if object_id(N'dbo.rt_view', N'V') is not null
        exec(N'drop view dbo.rt_view');

    drop table if exists dbo.rt_src
    drop table if exists dbo.rt_dst
    drop table if exists dbo.rt_dep
end
go

create or alter procedure sstr.test_rename_table_success
as
begin
    exec dbo.rename_table_setup

    exec $(SchemaName).rename_table N'{ "from": "dbo.rt_src", "to": "dbo.rt_dst" }'

    declare @exists bit, @gone bit;

    exec sp_executesql N'
        set @exists = $(SchemaName).table_exists(N''dbo.rt_dst'');
        set @gone   = $(SchemaName).table_exists(N''dbo.rt_src'');
        ', N'@exists bit out, @gone bit out',
        @exists = @exists out,
        @gone = @gone out

    exec Assert.IsTrue @exists, N'dst exists'
    exec Assert.IsFalse @gone, N'src exists'

    exec dbo.rename_table_teardown
end
go

create or alter procedure sstr.test_rename_table_no_change_missing
as
begin
    exec dbo.rename_table_setup

    exec $(SchemaName).rename_table N'{ "from": "dbo.rt_nope", "to": "dbo.rt_dst" }'

    declare @exists bit = $(SchemaName).table_exists(N'dbo.nope')
    exec Assert.IsFalse @exists

    exec dbo.rename_table_teardown
end
go

create or alter procedure sstr.test_rename_table_dry_run
as
begin
    exec dbo.rename_table_setup

    exec $(SchemaName).rename_table N'{ "from": "dbo.rt_src", "to": "dbo.rt_dst", "dryRun": true }'

    declare @still bit = $(SchemaName).table_exists(N'dbo.rt_src'),
            @new   bit = $(SchemaName).table_exists(N'dbo.rt_dst')
    exec Assert.IsTrue @still
    exec Assert.IsFalse @new

    exec dbo.rename_table_teardown
end
go

create or alter procedure sstr.test_rename_table_target_exists
as
begin
    exec dbo.rename_table_setup

    declare @err int = 0
    begin try
        exec $(SchemaName).rename_table N'{ "from": "dbo.rt_src", "to": "dbo.rt_dep" }'
    end try
    begin catch
        set @err = error_number()
    end catch
    exec Assert.Equals 50000, @err

    exec dbo.rename_table_teardown
end
go

create or alter procedure sstr.test_rename_table_schema_mismatch
as
begin
    exec dbo.rename_table_setup

    declare @err int = 0
    begin try
        exec $(SchemaName).rename_table N'{ "from": "dbo.rt_src", "to": "sys.rt_dst" }'
    end try
    begin catch
        set @err = error_number()
    end catch
    exec Assert.Equals 50000, @err

    exec dbo.rename_table_teardown
end
go

create or alter procedure sstr.test_rename_table_null_spec
as
begin
    -- silent exit: no throw, nothing created
    exec $(SchemaName).rename_table null
    exec $(SchemaName).rename_table N''
    exec $(SchemaName).rename_table N'   '

    declare @exists bit = $(SchemaName).table_exists(N'dbo.rt_dst')
    exec Assert.IsFalse @exists
end
go

create or alter procedure sstr.test_rename_table_blocks_when_view_depends
as
begin
    exec dbo.rename_table_setup;

    exec(N'create view dbo.rt_view as select id from dbo.rt_src');

    -- 1. rename_table must refuse: expect error 50010.
    declare @err int = null;

    begin try
        exec $(SchemaName).rename_table
            N'{ "from": "dbo.rt_src", "to": "dbo.rt_dst" }';
    end try
    begin catch
        set @err = error_number();
    end catch;

    exec Assert.Equals 50010, @err, 'rename_table should raise 50010';

    -- 2. The source table must still exist (rename was refused).
    declare @src_exists bit =
        case when object_id(N'dbo.rt_src', N'U') is not null then 1 else 0 end;
    exec Assert.IsTrue @src_exists, 'dbo.rt_src must still exist';

    -- 3. The target table must NOT exist.
    declare @dst_exists bit =
        case when object_id(N'dbo.rt_dst', N'U') is not null then 1 else 0 end;
    exec Assert.IsFalse @dst_exists, 'dbo.rt_dst must not exist';

    -- 4. The view must still name the old table (definition untouched).
    declare @def nvarchar(max) = object_definition(object_id(N'dbo.rt_view'));
    declare @hit bit = case when @def like N'%rt_src%' then 1 else 0 end;
    exec Assert.IsTrue @hit, 'view definition must still name rt_src';

    exec dbo.rename_table_teardown;
end
go