-- =============================================
-- Tests for $(SchemaName).drop_type
-- =============================================

create or alter procedure dbo.drop_type_setup
as
begin
    if object_id('dbo.__sstr_te_drop_dep_tbl', 'U') is not null
        drop table dbo.__sstr_te_drop_dep_tbl;

    drop type if exists dbo.__sstr_te_drop_alias;
    drop type if exists dbo.__sstr_te_drop_table_type;

    if schema_id('__sstr_te_schema') is not null
    begin
        drop type if exists __sstr_te_schema.__sstr_te_drop_custom;

        exec(N'drop schema __sstr_te_schema');
    end;

    exec(N'create schema __sstr_te_schema');

    create type dbo.__sstr_te_drop_alias
        from int not null;

    create type __sstr_te_schema.__sstr_te_drop_custom
        from int not null;

    create type dbo.__sstr_te_drop_table_type as table
    (
        Id int not null
    );
end
go

create or alter procedure dbo.drop_type_teardown
as
begin
    -- A table that uses the type must be dropped before the type.
    if object_id('dbo.__sstr_te_drop_dep_tbl', 'U') is not null
        drop table dbo.__sstr_te_drop_dep_tbl;

    drop type if exists dbo.__sstr_te_drop_alias;
    drop type if exists dbo.__sstr_te_drop_table_type;

    -- Types must be dropped before their schema can be dropped.
    if schema_id('__sstr_te_schema') is not null
    begin
        drop type if exists __sstr_te_schema.__sstr_te_drop_custom;

        exec(N'drop schema __sstr_te_schema');
    end;
end
go

-- 1. Drops an existing alias type.
create or alter procedure sstr.drop_type_should_drop_existing_alias
as
begin
    exec dbo.drop_type_setup;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).drop_type @spec = N'{ "name": "dbo.__sstr_te_drop_alias" }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'DROPPED';
    drop table #r;

    declare @exists bit = $(SchemaName).type_exists(N'dbo.__sstr_te_drop_alias');
    exec Assert.Equals @exists, 0;

    exec dbo.drop_type_teardown;
end
go

-- 2. Dropping twice is idempotent: the second call is a NO CHANGE.
create or alter procedure sstr.drop_type_should_be_idempotent
as
begin
    exec dbo.drop_type_setup;

    exec $(SchemaName).drop_type @spec = N'{ "name": "dbo.__sstr_te_drop_alias" }';

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).drop_type @spec = N'{ "name": "dbo.__sstr_te_drop_alias" }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'NO CHANGE';
    drop table #r;

    declare @exists bit = $(SchemaName).type_exists(N'dbo.__sstr_te_drop_alias');
    exec Assert.Equals @exists, 0;

    exec dbo.drop_type_teardown;
end
go

-- 3. A missing schema is a NO CHANGE no-op.
create or alter procedure sstr.drop_type_should_be_noop_when_schema_missing
as
begin
    exec dbo.drop_type_setup;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).drop_type @spec = N'{
        "name": "__sstr_te_no_schema.__sstr_te_drop_alias"
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'NO CHANGE';
    drop table #r;

    declare @exists bit = $(SchemaName).type_exists(N'dbo.__sstr_te_drop_alias');
    exec Assert.Equals @exists, 1;

    exec dbo.drop_type_teardown;
end
go

-- 4. A missing type is a NO CHANGE no-op.
create or alter procedure sstr.drop_type_should_be_noop_when_type_missing
as
begin
    exec dbo.drop_type_setup;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).drop_type @spec = N'{
        "name": "dbo.__sstr_te_drop_no_such"
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'NO CHANGE';
    drop table #r;

    declare @exists bit = $(SchemaName).type_exists(N'dbo.__sstr_te_drop_alias');
    exec Assert.Equals @exists, 1;

    exec dbo.drop_type_teardown;
end
go

-- 5. A dry run returns the DROP SQL and keeps the type.
create or alter procedure sstr.drop_type_should_dry_run_without_dropping
as
begin
    exec dbo.drop_type_setup;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).drop_type @spec = N'{
        "name": "dbo.__sstr_te_drop_alias",
        "dryRun": true
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'DRY RUN';

    declare @detail nvarchar(max) = (select detail from #r);
    declare @expected nvarchar(max) = N'drop type [dbo].[__sstr_te_drop_alias];';
    exec Assert.MaxEquals @detail, @expected;
    drop table #r;

    declare @exists bit = $(SchemaName).type_exists(N'dbo.__sstr_te_drop_alias');
    exec Assert.Equals @exists, 1;

    exec dbo.drop_type_teardown;
end
go

-- 6. A table column that uses the type blocks the drop with 50010.
create or alter procedure dbo.drop_type_dependency_internal
as
begin
    exec $(SchemaName).drop_type @spec = N'{ "name": "dbo.__sstr_te_drop_alias" }';
end
go

create or alter procedure sstr.drop_type_should_raise_when_dependency_exists
as
begin
    exec dbo.drop_type_setup;

    exec(N'create table dbo.__sstr_te_drop_dep_tbl (Id int not null, Phone dbo.__sstr_te_drop_alias not null)');

    exec Assert.Raises 'dbo.drop_type_dependency_internal', 50010;

    declare @exists bit = $(SchemaName).type_exists(N'dbo.__sstr_te_drop_alias');
    exec Assert.Equals @exists, 1;

    exec dbo.drop_type_teardown;
end
go

-- 7. Drops a table type.
create or alter procedure sstr.drop_type_should_drop_table_type
as
begin
    exec dbo.drop_type_setup;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).drop_type @spec = N'{
        "name": "dbo.__sstr_te_drop_table_type"
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'DROPPED';
    drop table #r;

    declare @exists bit = $(SchemaName).type_exists(N'dbo.__sstr_te_drop_table_type');
    exec Assert.Equals @exists, 0;

    exec dbo.drop_type_teardown;
end
go

-- 8. Invalid JSON -> error 50000.
create or alter procedure dbo.drop_type_invalid_json_internal
as
begin
    exec $(SchemaName).drop_type @spec = N'{ not valid json';
end
go

create or alter procedure sstr.drop_type_should_error_for_invalid_json
as
begin
    exec dbo.drop_type_setup;

    exec Assert.Raises 'dbo.drop_type_invalid_json_internal', 50000;

    exec dbo.drop_type_teardown;
end
go

-- 9. Missing name -> error 50000.
create or alter procedure dbo.drop_type_missing_name_internal
as
begin
    exec $(SchemaName).drop_type @spec = N'{}';
end
go

create or alter procedure sstr.drop_type_should_error_for_missing_name
as
begin
    exec dbo.drop_type_setup;

    exec Assert.Raises 'dbo.drop_type_missing_name_internal', 50000;

    exec dbo.drop_type_teardown;
end
go

-- 10. Four-part name -> error 50000.
create or alter procedure dbo.drop_type_invalid_name_internal
as
begin
    declare @name nvarchar(1035) = db_name() + N'.dbo.__sstr_te_drop_alias.col';
    declare @spec nvarchar(max) = N'{ "name": "' + @name + N'" }';

    exec $(SchemaName).drop_type @spec = @spec;
end
go

create or alter procedure sstr.drop_type_should_error_for_invalid_name
as
begin
    exec dbo.drop_type_setup;

    exec Assert.Raises 'dbo.drop_type_invalid_name_internal', 50000;

    exec dbo.drop_type_teardown;
end
go

-- 11. Cross-database name -> error 50000, type untouched.
create or alter procedure dbo.drop_type_cross_database_internal
as
begin
    exec $(SchemaName).drop_type @spec = N'{ "name": "tempdb.dbo.__sstr_te_drop_alias" }';
end
go

create or alter procedure sstr.drop_type_should_error_for_cross_database_name
as
begin
    exec dbo.drop_type_setup;

    exec Assert.Raises 'dbo.drop_type_cross_database_internal', 50000;

    declare @exists bit = $(SchemaName).type_exists(N'dbo.__sstr_te_drop_alias');
    exec Assert.Equals @exists, 1;

    exec dbo.drop_type_teardown;
end
go

-- 12. Temp name -> error 50000.
create or alter procedure dbo.drop_type_temp_name_internal
as
begin
    exec $(SchemaName).drop_type @spec = N'{ "name": "#__sstr_te_drop_alias" }';
end
go

create or alter procedure sstr.drop_type_should_error_for_temp_name
as
begin
    exec dbo.drop_type_setup;

    exec Assert.Raises 'dbo.drop_type_temp_name_internal', 50000;

    exec dbo.drop_type_teardown;
end
go
