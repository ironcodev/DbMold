-- tests for $(SchemaName).rename_table
create or alter procedure dbo.rename_table_setup
as
begin
    set nocount on
    exec $(SchemaName).drop_table N'{ "name": "dbo.rt_src" }'
    exec $(SchemaName).drop_table N'{ "name": "dbo.rt_dst" }'
    exec $(SchemaName).drop_table N'{ "name": "dbo.rt_dep" }'
    exec $(SchemaName).create_table N'{ "name": "dbo.rt_src", "columns": [ { "name": "id", "type": "int" } ] }'
    exec $(SchemaName).create_table N'{ "name": "dbo.rt_dep", "columns": [ { "name": "id", "type": "int" } ] }'
end
go

create or alter procedure dbo.rename_table_teardown
as
begin
    set nocount on
    if object_id(N'dbo.rt_view', N'V') is not null exec(N'drop view dbo.rt_view')
    exec $(SchemaName).drop_table N'{ "name": "dbo.rt_src" }'
    exec $(SchemaName).drop_table N'{ "name": "dbo.rt_dst" }'
    exec $(SchemaName).drop_table N'{ "name": "dbo.rt_dep" }'
end
go

create or alter procedure sstr.test_rename_table_success
as
begin
    exec dbo.rename_table_setup

    exec $(SchemaName).rename_table N'{ "from": "dbo.rt_src", "to": "dbo.rt_dst" }'

    declare @exists bit = $(SchemaName).table_exists(N'dbo.rt_dst'),
            @gone   bit = $(SchemaName).table_exists(N'dbo.rt_src')
    exec Assert.Equals @expected = 1, @actual = @exists
    exec Assert.Equals @expected = 0, @actual = @gone

    exec dbo.rename_table_teardown
end
go

create or alter procedure sstr.test_rename_table_no_change_missing
as
begin
    exec dbo.rename_table_setup

    exec $(SchemaName).rename_table N'{ "from": "dbo.nope", "to": "dbo.rt_dst" }'

    declare @exists bit = $(SchemaName).table_exists(N'dbo.rt_dst')
    exec Assert.Equals @expected = 0, @actual = @exists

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
    exec Assert.Equals @expected = 1, @actual = @still
    exec Assert.Equals @expected = 0, @actual = @new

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
    exec Assert.Equals @expected = 50000, @actual = @err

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
    exec Assert.Equals @expected = 50000, @actual = @err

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
    exec Assert.Equals @expected = 0, @actual = @exists
end
go

create or alter procedure sstr.test_rename_table_refreshes_view
as
begin
    exec dbo.rename_table_setup

    exec(N'create view dbo.rt_view as select id from dbo.rt_src')

    exec $(SchemaName).rename_table N'{ "from": "dbo.rt_src", "to": "dbo.rt_dst" }'

    declare @def nvarchar(max) = object_definition(object_id(N'dbo.rt_view'))
    declare @hit bit = case when @def like N'%rt_dst%' then 1 else 0 end
    exec Assert.Equals @expected = 1, @actual = @hit

    exec dbo.rename_table_teardown
end
go