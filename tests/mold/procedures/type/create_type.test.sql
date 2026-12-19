-- =============================================
-- Tests for $(SchemaName).create_type
-- =============================================

create or alter procedure dbo.create_type_setup
as
begin
    if object_id(N'dbo.__sstr_ct_holder', N'U') is not null
        drop table dbo.__sstr_ct_holder;

    if object_id(N'dbo.__sstr_ct_tt_proc', N'P') is not null
        drop procedure dbo.__sstr_ct_tt_proc;

    drop type if exists dbo.__sstr_ct_tt_dep;
    drop type if exists dbo.__sstr_ct_tt_alias;
    drop type if exists dbo.__sstr_ct_tt_types;
    drop type if exists dbo.__sstr_ct_tt_kind;
    drop type if exists dbo.__sstr_ct_tt;
    drop type if exists dbo.__sstr_ct_tt_dry;

    drop type if exists dbo.__sstr_ct_dependent;
    drop type if exists dbo.__sstr_ct_base;
    drop type if exists dbo.__sstr_ct_tabletype;
    drop type if exists dbo.__sstr_ct_default;
    drop type if exists dbo.__sstr_ct_varchar;
    drop type if exists dbo.__sstr_ct_decimal;
    drop type if exists dbo.__sstr_ct_changed;
    drop type if exists dbo.__sstr_ct_nullable;
    drop type if exists dbo.__sstr_ct_rebuild;
    drop type if exists dbo.__sstr_ct_dry;
    drop type if exists dbo.__sstr_ct_alias_col;
    drop type if exists dbo.__sstr_ct_alias_kind;

    if schema_id(N'__sstr_ct_schema') is not null
    begin
        drop type if exists __sstr_ct_schema.__sstr_ct_custom;
        exec(N'drop schema __sstr_ct_schema');
    end;

    exec(N'create schema __sstr_ct_schema');
end
go

create or alter procedure dbo.create_type_teardown
as
begin
    if object_id(N'dbo.__sstr_ct_holder', N'U') is not null
        drop table dbo.__sstr_ct_holder;

    if object_id(N'dbo.__sstr_ct_tt_proc', N'P') is not null
        drop procedure dbo.__sstr_ct_tt_proc;

    drop type if exists dbo.__sstr_ct_tt_dep;
    drop type if exists dbo.__sstr_ct_tt_alias;
    drop type if exists dbo.__sstr_ct_tt_types;
    drop type if exists dbo.__sstr_ct_tt_kind;
    drop type if exists dbo.__sstr_ct_tt;
    drop type if exists dbo.__sstr_ct_tt_dry;

    drop type if exists dbo.__sstr_ct_dependent;
    drop type if exists dbo.__sstr_ct_base;
    drop type if exists dbo.__sstr_ct_tabletype;
    drop type if exists dbo.__sstr_ct_default;
    drop type if exists dbo.__sstr_ct_varchar;
    drop type if exists dbo.__sstr_ct_decimal;
    drop type if exists dbo.__sstr_ct_changed;
    drop type if exists dbo.__sstr_ct_nullable;
    drop type if exists dbo.__sstr_ct_rebuild;
    drop type if exists dbo.__sstr_ct_dry;
    drop type if exists dbo.__sstr_ct_alias_col;
    drop type if exists dbo.__sstr_ct_alias_kind;

    if schema_id(N'__sstr_ct_schema') is not null
    begin
        drop type if exists __sstr_ct_schema.__sstr_ct_custom;
        exec(N'drop schema __sstr_ct_schema');
    end;
end
go

-- 1. Creates a type with every option defaulted.
create or alter procedure sstr.create_type_should_create_with_defaults
as
begin
    exec dbo.create_type_setup;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_default",
        "base_type": "int"
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'CREATED';
    drop table #r;

    declare @user_type_id int = type_id(N'dbo.__sstr_ct_default');
    exec Assert.IsNotNull @user_type_id;

    declare @system_type_id int =
        (select system_type_id from sys.types where user_type_id = @user_type_id);
    exec Assert.Equals @system_type_id, 56;

    declare @is_nullable bit =
        (select is_nullable from sys.types where user_type_id = @user_type_id);
    exec Assert.Equals @is_nullable, 0;

    exec dbo.create_type_teardown;
end
go

-- 2. Creates a nullable varchar(50) type.
create or alter procedure sstr.create_type_should_create_nullable_varchar
as
begin
    exec dbo.create_type_setup;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_varchar",
        "base_type": "varchar(50)",
        "nullable": true
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'CREATED';
    drop table #r;

    declare @user_type_id int = type_id(N'dbo.__sstr_ct_varchar');

    declare @system_type_id int =
        (select system_type_id from sys.types where user_type_id = @user_type_id);
    exec Assert.Equals @system_type_id, 167;

    declare @max_length smallint =
        (select max_length from sys.types where user_type_id = @user_type_id);
    exec Assert.Equals @max_length, 50;

    declare @is_nullable bit =
        (select is_nullable from sys.types where user_type_id = @user_type_id);
    exec Assert.Equals @is_nullable, 1;

    exec dbo.create_type_teardown;
end
go

-- 3. Creates a decimal(10,2) type.
create or alter procedure sstr.create_type_should_create_decimal
as
begin
    exec dbo.create_type_setup;

    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_decimal",
        "base_type": "decimal(10,2)"
    }';

    declare @user_type_id int = type_id(N'dbo.__sstr_ct_decimal');

    declare @system_type_id int =
        (select system_type_id from sys.types where user_type_id = @user_type_id);
    exec Assert.Equals @system_type_id, 106;

    declare @precision tinyint =
        (select [precision] from sys.types where user_type_id = @user_type_id);
    exec Assert.Equals @precision, 10;

    declare @scale tinyint =
        (select scale from sys.types where user_type_id = @user_type_id);
    exec Assert.Equals @scale, 2;

    exec dbo.create_type_teardown;
end
go

-- 4. Creates a schema-qualified type.
create or alter procedure sstr.create_type_should_create_in_schema
as
begin
    exec dbo.create_type_setup;

    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_schema.__sstr_ct_custom",
        "base_type": "int"
    }';

    declare @user_type_id int = type_id(N'__sstr_ct_schema.__sstr_ct_custom');
    exec Assert.IsNotNull @user_type_id;

    declare @schema_name sysname =
    (
        select s.name
        from            sys.types   t
            inner join  sys.schemas s on s.schema_id = t.schema_id
        where t.user_type_id = @user_type_id
    );
    exec Assert.Equals @schema_name, N'__sstr_ct_schema';

    exec dbo.create_type_teardown;
end
go

-- 5. Re-running an identical spec is a no-op.
create or alter procedure sstr.create_type_should_be_idempotent
as
begin
    exec dbo.create_type_setup;

    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_default",
        "base_type": "int"
    }';

    declare @user_type_id int = type_id(N'dbo.__sstr_ct_default');

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_default",
        "base_type": "int"
    }';

    declare @status nvarchar(20) = (select status from #r);
    declare @detail nvarchar(max) = (select detail from #r);
    drop table #r;

    exec Assert.Equals @status, N'NO CHANGE';
    exec Assert.MaxEquals @detail, N'type already matches spec';

    declare @new_user_type_id int = type_id(N'dbo.__sstr_ct_default');
    exec Assert.Equals @new_user_type_id, @user_type_id;

    exec dbo.create_type_teardown;
end
go

-- 6. Changing the base type recreates the type.
create or alter procedure sstr.create_type_should_alter_base_type
as
begin
    exec dbo.create_type_setup;

    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_changed",
        "base_type": "int"
    }';

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_changed",
        "base_type": "varchar(30)"
    }';

    declare @status nvarchar(20) = (select status from #r);
    declare @detail nvarchar(max) = (select detail from #r);
    drop table #r;

    exec Assert.Equals @status, N'ALTERED';
    exec Assert.MaxEquals @detail, N'type recreated';

    declare @user_type_id int = type_id(N'dbo.__sstr_ct_changed');

    declare @system_type_id int =
        (select system_type_id from sys.types where user_type_id = @user_type_id);
    exec Assert.Equals @system_type_id, 167;

    declare @max_length smallint =
        (select max_length from sys.types where user_type_id = @user_type_id);
    exec Assert.Equals @max_length, 30;

    exec dbo.create_type_teardown;
end
go

-- 7. Changing nullability recreates the type.
create or alter procedure sstr.create_type_should_alter_nullability
as
begin
    exec dbo.create_type_setup;

    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_nullable",
        "base_type": "varchar(20)"
    }';

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_nullable",
        "base_type": "varchar(20)",
        "nullable": true
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'ALTERED';
    drop table #r;

    declare @user_type_id int = type_id(N'dbo.__sstr_ct_nullable');

    declare @is_nullable bit =
        (select is_nullable from sys.types where user_type_id = @user_type_id);
    exec Assert.Equals @is_nullable, 1;

    exec dbo.create_type_teardown;
end
go

-- 8. rebuild: true recreates an identical type.
create or alter procedure sstr.create_type_should_rebuild
as
begin
    exec dbo.create_type_setup;

    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_rebuild",
        "base_type": "int"
    }';

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_rebuild",
        "base_type": "int",
        "rebuild": true
    }';

    declare @status nvarchar(20) = (select status from #r);
    declare @detail nvarchar(max) = (select detail from #r);
    drop table #r;

    exec Assert.Equals @status, N'ALTERED';
    exec Assert.MaxEquals @detail, N'type rebuilt';

    exec dbo.create_type_teardown;
end
go

-- 9. dryRun returns the create SQL without creating anything.
create or alter procedure sstr.create_type_should_dry_run_create
as
begin
    exec dbo.create_type_setup;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_dry",
        "base_type": "int",
        "dryRun": true
    }';

    declare @status nvarchar(20) = (select status from #r);
    declare @detail nvarchar(max) = (select detail from #r);
    drop table #r;

    exec Assert.Equals @status, N'DRY RUN';
    exec Assert.MaxEquals @detail, N'create type [dbo].[__sstr_ct_dry] from int not null;';

    declare @user_type_id int = type_id(N'dbo.__sstr_ct_dry');
    exec Assert.IsNull @user_type_id;

    exec dbo.create_type_teardown;
end
go

-- 10. A dry-run alter leaves the existing type unchanged.
create or alter procedure sstr.create_type_should_dry_run_alter_without_change
as
begin
    exec dbo.create_type_setup;

    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_changed",
        "base_type": "int"
    }';

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_changed",
        "base_type": "varchar(30)",
        "dryRun": true
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'DRY RUN';
    drop table #r;

    declare @user_type_id int = type_id(N'dbo.__sstr_ct_changed');

    declare @system_type_id int =
        (select system_type_id from sys.types where user_type_id = @user_type_id);
    exec Assert.Equals @system_type_id, 56;

    declare @max_length smallint =
        (select max_length from sys.types where user_type_id = @user_type_id);
    exec Assert.Equals @max_length, 4;

    exec dbo.create_type_teardown;
end
go

-- 11. A dependent column blocks a recreate with 50010.
create or alter procedure dbo.create_type_dependent_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_dependent",
        "base_type": "varchar(30)"
    }';
end
go

create or alter procedure sstr.create_type_should_error_when_dependent
as
begin
    exec dbo.create_type_setup;

    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_dependent",
        "base_type": "int"
    }';

    declare @user_type_id int = type_id(N'dbo.__sstr_ct_dependent');

    exec(N'create table dbo.__sstr_ct_holder (id int not null, val dbo.__sstr_ct_dependent not null)');

    exec Assert.Raises 'dbo.create_type_dependent_internal', 50010;

    declare @system_type_id int =
        (select system_type_id from sys.types where user_type_id = @user_type_id);
    exec Assert.Equals @system_type_id, 56;

    declare @column_type_id int =
    (
        select c.user_type_id
        from sys.columns c
        where c.object_id = object_id(N'dbo.__sstr_ct_holder')
          and c.name = N'val'
    );
    exec Assert.Equals @column_type_id, @user_type_id;

    exec dbo.create_type_teardown;
end
go

-- 12. Invalid JSON -> error 50000.
create or alter procedure dbo.create_type_invalid_json_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{ not valid json';
end
go

create or alter procedure sstr.create_type_should_error_for_invalid_json
as
begin
    exec dbo.create_type_setup;

    exec Assert.Raises 'dbo.create_type_invalid_json_internal', 50000;

    exec dbo.create_type_teardown;
end
go

-- 13. Missing name -> error 50000.
create or alter procedure dbo.create_type_missing_name_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{ "base_type": "int" }';
end
go

create or alter procedure sstr.create_type_should_error_for_missing_name
as
begin
    exec dbo.create_type_setup;

    exec Assert.Raises 'dbo.create_type_missing_name_internal', 50000;

    exec dbo.create_type_teardown;
end
go

-- 14. Missing type -> error 50000.
create or alter procedure dbo.create_type_missing_type_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{ "name": "__sstr_ct_default" }';
end
go

create or alter procedure sstr.create_type_should_error_for_missing_type
as
begin
    exec dbo.create_type_setup;

    exec Assert.Raises 'dbo.create_type_missing_type_internal', 50000;

    declare @user_type_id int = type_id(N'dbo.__sstr_ct_default');
    exec Assert.IsNull @user_type_id;

    exec dbo.create_type_teardown;
end
go

-- 15. Empty type -> error 50000.
create or alter procedure dbo.create_type_empty_type_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_default",
        "base_type": "   "
    }';
end
go

create or alter procedure sstr.create_type_should_error_for_empty_type
as
begin
    exec dbo.create_type_setup;

    exec Assert.Raises 'dbo.create_type_empty_type_internal', 50000;

    exec dbo.create_type_teardown;
end
go

-- 16. Unknown base type -> error 50002.
create or alter procedure dbo.create_type_invalid_base_type_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_default",
        "base_type": "not_a_type"
    }';
end
go

create or alter procedure sstr.create_type_should_error_for_invalid_base_type
as
begin
    exec dbo.create_type_setup;

    exec Assert.Raises 'dbo.create_type_invalid_base_type_internal', 50002;

    exec dbo.create_type_teardown;
end
go

-- 17. A user-defined base type -> error 50002.
create or alter procedure dbo.create_type_user_defined_base_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_dependent",
        "base_type": "__sstr_ct_base"
    }';
end
go

create or alter procedure sstr.create_type_should_error_for_user_defined_base_type
as
begin
    exec dbo.create_type_setup;

    exec(N'create type dbo.__sstr_ct_base from int not null');

    exec Assert.Raises 'dbo.create_type_user_defined_base_internal', 50002;

    declare @user_type_id int = type_id(N'dbo.__sstr_ct_dependent');
    exec Assert.IsNull @user_type_id;

    exec dbo.create_type_teardown;
end
go

-- 18. A trailing '?' with nullable = false -> error 50002.
create or alter procedure dbo.create_type_nullable_conflict_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_default",
        "base_type": "varchar(20)?",
        "nullable": false
    }';
end
go

create or alter procedure sstr.create_type_should_error_for_nullable_conflict
as
begin
    exec dbo.create_type_setup;

    exec Assert.Raises 'dbo.create_type_nullable_conflict_internal', 50002;

    declare @user_type_id int = type_id(N'dbo.__sstr_ct_default');
    exec Assert.IsNull @user_type_id;

    exec dbo.create_type_teardown;
end
go

-- 19. Missing schema -> error 50000.
create or alter procedure dbo.create_type_missing_schema_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "no_such_schema.__sstr_ct_default",
        "base_type": "int"
    }';
end
go

create or alter procedure sstr.create_type_should_error_for_missing_schema
as
begin
    exec dbo.create_type_setup;

    exec Assert.Raises 'dbo.create_type_missing_schema_internal', 50000;

    exec dbo.create_type_teardown;
end
go

-- 20. Cross-database name -> error 50000.
create or alter procedure dbo.create_type_cross_database_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "master.dbo.__sstr_ct_default",
        "base_type": "int"
    }';
end
go

create or alter procedure sstr.create_type_should_error_for_cross_database
as
begin
    exec dbo.create_type_setup;

    exec Assert.Raises 'dbo.create_type_cross_database_internal', 50000;

    exec dbo.create_type_teardown;
end
go

-- 21. Temp type name -> error 50000.
create or alter procedure dbo.create_type_temp_name_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "#__sstr_ct_temp",
        "base_type": "int"
    }';
end
go

create or alter procedure sstr.create_type_should_error_for_temp_name
as
begin
    exec dbo.create_type_setup;

    exec Assert.Raises 'dbo.create_type_temp_name_internal', 50000;

    exec dbo.create_type_teardown;
end
go

-- 22. An existing table type with the name -> error 50010.
create or alter procedure dbo.create_type_table_type_collision_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tabletype",
        "base_type": "int"
    }';
end
go

create or alter procedure sstr.create_type_should_error_for_table_type_collision
as
begin
    exec dbo.create_type_setup;

    exec(N'create type dbo.__sstr_ct_tabletype as table (id int not null)');

    exec Assert.Raises 'dbo.create_type_table_type_collision_internal', 50010;

    declare @is_table_type bit =
    (
        select t.is_table_type
        from sys.types t
        where t.user_type_id = type_id(N'dbo.__sstr_ct_tabletype')
    );
    exec Assert.Equals @is_table_type, 1;

    exec dbo.create_type_teardown;
end
go

-- 23. An unsupported system base type (xml) -> error 50002.
create or alter procedure dbo.create_type_unsupported_base_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_default",
        "base_type": "xml"
    }';
end
go

create or alter procedure sstr.create_type_should_error_for_unsupported_base_type
as
begin
    exec dbo.create_type_setup;

    exec Assert.Raises 'dbo.create_type_unsupported_base_internal', 50002;

    declare @user_type_id int = type_id(N'dbo.__sstr_ct_default');
    exec Assert.IsNull @user_type_id;

    exec dbo.create_type_teardown;
end
go

-- 24. sysname is rejected by SQL Server as an alias base type -> error 50002.
create or alter procedure dbo.create_type_sysname_base_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_default",
        "base_type": "sysname"
    }';
end
go

create or alter procedure sstr.create_type_should_error_for_sysname_base_type
as
begin
    exec dbo.create_type_setup;

    exec Assert.Raises 'dbo.create_type_sysname_base_internal', 50002;

    declare @user_type_id int = type_id(N'dbo.__sstr_ct_default');
    exec Assert.IsNull @user_type_id;

    exec dbo.create_type_teardown;
end
go

-- 25. char(max) is not a valid alias base type -> error 50002.
create or alter procedure dbo.create_type_char_max_base_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_default",
        "base_type": "char(max)"
    }';
end
go

create or alter procedure sstr.create_type_should_error_for_char_max_base_type
as
begin
    exec dbo.create_type_setup;

    exec Assert.Raises 'dbo.create_type_char_max_base_internal', 50002;

    declare @user_type_id int = type_id(N'dbo.__sstr_ct_default');
    exec Assert.IsNull @user_type_id;

    exec dbo.create_type_teardown;
end
go

-- 26. An argument-less decimal converges to decimal(38,0) and is idempotent.
create or alter procedure sstr.create_type_should_converge_argumentless_decimal
as
begin
    exec dbo.create_type_setup;

    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_decimal",
        "base_type": "decimal"
    }';

    declare @user_type_id int = type_id(N'dbo.__sstr_ct_decimal');

    declare @precision int =
        (select [precision] from sys.types where user_type_id = @user_type_id);
    exec Assert.Equals @precision, 38;

    declare @scale int =
        (select scale from sys.types where user_type_id = @user_type_id);
    exec Assert.Equals @scale, 0;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_decimal",
        "base_type": "decimal"
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'NO CHANGE';
    drop table #r;

    exec dbo.create_type_teardown;
end
go

-- 27. The old "type" property is rejected -> error 50000.
create or alter procedure dbo.create_type_legacy_type_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_default",
        "type": "int"
    }';
end
go

create or alter procedure sstr.create_type_should_error_for_legacy_type_property
as
begin
    exec dbo.create_type_setup;

    exec Assert.Raises 'dbo.create_type_legacy_type_internal', 50000;

    exec dbo.create_type_teardown;
end
go

-- 28. Creates a table type with columns.
create or alter procedure sstr.create_type_should_create_table_type
as
begin
    exec dbo.create_type_setup;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt",
        "columns": [
            { "name": "Id", "type": "int" },
            { "name": "Name", "type": "nvarchar(50)", "nullable": true }
        ]
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'CREATED';
    drop table #r;

    declare @user_type_id int = type_id(N'dbo.__sstr_ct_tt');
    exec Assert.IsNotNull @user_type_id;

    declare @table_type_object_id int =
        (select type_table_object_id from sys.table_types where user_type_id = @user_type_id);
    exec Assert.IsNotNull @table_type_object_id;

    declare @column_count int =
        (select count(*) from sys.columns where object_id = @table_type_object_id);
    exec Assert.Equals @column_count, 2;

    declare @id_system_type_id int =
    (
        select system_type_id
        from sys.columns
        where object_id = @table_type_object_id
          and name = N'Id'
    );
    exec Assert.Equals @id_system_type_id, 56;

    declare @name_is_nullable bit =
    (
        select is_nullable
        from sys.columns
        where object_id = @table_type_object_id
          and name = N'Name'
    );
    exec Assert.Equals @name_is_nullable, 1;

    exec dbo.create_type_teardown;
end
go

-- 29. Re-running an identical table type spec is a no-op.
create or alter procedure sstr.create_type_should_be_idempotent_for_table_type
as
begin
    exec dbo.create_type_setup;

    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt",
        "columns": [
            { "name": "Id", "type": "int" },
            { "name": "Name", "type": "nvarchar(50)", "nullable": true }
        ]
    }';

    declare @old_user_type_id int = type_id(N'dbo.__sstr_ct_tt');

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt",
        "columns": [
            { "name": "Id", "type": "int" },
            { "name": "Name", "type": "nvarchar(50)", "nullable": true }
        ]
    }';

    declare @status nvarchar(20) = (select status from #r);
    declare @detail nvarchar(max) = (select detail from #r);
    exec Assert.Equals @status, N'NO CHANGE';
    exec Assert.MaxEquals @detail, N'table type already matches spec';
    drop table #r;

    declare @new_user_type_id int = type_id(N'dbo.__sstr_ct_tt');
    exec Assert.Equals @new_user_type_id, @old_user_type_id;

    exec dbo.create_type_teardown;
end
go

-- 30. Changing a table type column type recreates the type.
create or alter procedure sstr.create_type_should_alter_table_type_column_type
as
begin
    exec dbo.create_type_setup;

    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt",
        "columns": [
            { "name": "Id", "type": "int" }
        ]
    }';

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt",
        "columns": [
            { "name": "Id", "type": "bigint" }
        ]
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'ALTERED';
    drop table #r;

    declare @table_type_object_id int =
        (select type_table_object_id from sys.table_types where user_type_id = type_id(N'dbo.__sstr_ct_tt'));

    declare @system_type_id int =
    (
        select system_type_id
        from sys.columns
        where object_id = @table_type_object_id
          and name = N'Id'
    );
    exec Assert.Equals @system_type_id, 127;

    exec dbo.create_type_teardown;
end
go

-- 31. Adding a table type column recreates the type.
create or alter procedure sstr.create_type_should_add_table_type_column
as
begin
    exec dbo.create_type_setup;

    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt",
        "columns": [
            { "name": "Id", "type": "int" }
        ]
    }';

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt",
        "columns": [
            { "name": "Id", "type": "int" },
            { "name": "Extra", "type": "bit" }
        ]
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'ALTERED';
    drop table #r;

    declare @table_type_object_id int =
        (select type_table_object_id from sys.table_types where user_type_id = type_id(N'dbo.__sstr_ct_tt'));

    declare @column_count int =
        (select count(*) from sys.columns where object_id = @table_type_object_id);
    exec Assert.Equals @column_count, 2;

    exec dbo.create_type_teardown;
end
go

-- 32. Removing a table type column recreates the type.
create or alter procedure sstr.create_type_should_remove_table_type_column
as
begin
    exec dbo.create_type_setup;

    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt",
        "columns": [
            { "name": "Id", "type": "int" },
            { "name": "Extra", "type": "bit" }
        ]
    }';

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt",
        "columns": [
            { "name": "Id", "type": "int" }
        ]
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'ALTERED';
    drop table #r;

    declare @table_type_object_id int =
        (select type_table_object_id from sys.table_types where user_type_id = type_id(N'dbo.__sstr_ct_tt'));

    declare @column_count int =
        (select count(*) from sys.columns where object_id = @table_type_object_id);
    exec Assert.Equals @column_count, 1;

    exec dbo.create_type_teardown;
end
go

-- 33. Reordering table type columns recreates the type.
create or alter procedure sstr.create_type_should_reorder_table_type_columns
as
begin
    exec dbo.create_type_setup;

    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt",
        "columns": [
            { "name": "Id", "type": "int" },
            { "name": "Code", "type": "int" }
        ]
    }';

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt",
        "columns": [
            { "name": "Code", "type": "int" },
            { "name": "Id", "type": "int" }
        ]
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'ALTERED';
    drop table #r;

    declare @table_type_object_id int =
        (select type_table_object_id from sys.table_types where user_type_id = type_id(N'dbo.__sstr_ct_tt'));

    declare @first_column sysname =
    (
        select name
        from sys.columns
        where object_id = @table_type_object_id
          and column_id = 1
    );
    exec Assert.Equals @first_column, N'Code';

    exec dbo.create_type_teardown;
end
go

-- 34. Changing table type column nullability recreates the type.
create or alter procedure sstr.create_type_should_alter_table_type_column_nullability
as
begin
    exec dbo.create_type_setup;

    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt",
        "columns": [
            { "name": "Flag", "type": "bit" }
        ]
    }';

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt",
        "columns": [
            { "name": "Flag", "type": "bit", "nullable": true }
        ]
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'ALTERED';
    drop table #r;

    declare @table_type_object_id int =
        (select type_table_object_id from sys.table_types where user_type_id = type_id(N'dbo.__sstr_ct_tt'));

    declare @is_nullable bit =
    (
        select is_nullable
        from sys.columns
        where object_id = @table_type_object_id
          and name = N'Flag'
    );
    exec Assert.Equals @is_nullable, 1;

    exec dbo.create_type_teardown;
end
go

-- 35. dryRun returns the table type SQL without creating anything.
create or alter procedure sstr.create_type_should_dry_run_table_type_create
as
begin
    exec dbo.create_type_setup;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt_dry",
        "columns": [
            { "name": "Id", "type": "int" }
        ],
        "dryRun": true
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'DRY RUN';
    drop table #r;

    declare @user_type_id int = type_id(N'dbo.__sstr_ct_tt_dry');
    exec Assert.IsNull @user_type_id;

    exec dbo.create_type_teardown;
end
go

-- 36. A dry-run table type alter leaves the existing type unchanged.
create or alter procedure sstr.create_type_should_dry_run_table_type_alter
as
begin
    exec dbo.create_type_setup;

    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt",
        "columns": [
            { "name": "Id", "type": "int" }
        ]
    }';

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt",
        "columns": [
            { "name": "Id", "type": "bigint" }
        ],
        "dryRun": true
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'DRY RUN';
    drop table #r;

    declare @table_type_object_id int =
        (select type_table_object_id from sys.table_types where user_type_id = type_id(N'dbo.__sstr_ct_tt'));

    declare @system_type_id int =
    (
        select system_type_id
        from sys.columns
        where object_id = @table_type_object_id
          and name = N'Id'
    );
    exec Assert.Equals @system_type_id, 56;

    exec dbo.create_type_teardown;
end
go

-- 37. rebuild: true recreates an identical table type.
create or alter procedure sstr.create_type_should_rebuild_table_type
as
begin
    exec dbo.create_type_setup;

    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt",
        "columns": [
            { "name": "Id", "type": "int" }
        ]
    }';

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt",
        "columns": [
            { "name": "Id", "type": "int" }
        ],
        "rebuild": true
    }';

    declare @status nvarchar(20) = (select status from #r);
    declare @detail nvarchar(max) = (select detail from #r);
    exec Assert.Equals @status, N'ALTERED';
    exec Assert.MaxEquals @detail, N'table type rebuilt';
    drop table #r;

    exec dbo.create_type_teardown;
end
go

-- 38. A table-valued parameter blocks a table type recreate/drop with 50010.
create or alter procedure dbo.create_type_table_type_dep_change_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt_dep",
        "columns": [
            { "name": "Id", "type": "bigint" }
        ]
    }';
end
go

create or alter procedure dbo.drop_type_table_type_dep_internal
as
begin
    exec $(SchemaName).drop_type @spec = N'{ "name": "dbo.__sstr_ct_tt_dep" }';
end
go

create or alter procedure sstr.create_type_should_error_when_table_type_dependent
as
begin
    exec dbo.create_type_setup;

    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt_dep",
        "columns": [
            { "name": "Id", "type": "int" }
        ]
    }';

    exec(N'create procedure dbo.__sstr_ct_tt_proc @p dbo.__sstr_ct_tt_dep readonly as select 1');

    exec Assert.Raises 'dbo.create_type_table_type_dep_change_internal', 50010;
    exec Assert.Raises 'dbo.drop_type_table_type_dep_internal', 50010;

    declare @table_type_object_id int =
        (select type_table_object_id from sys.table_types where user_type_id = type_id(N'dbo.__sstr_ct_tt_dep'));

    declare @column_count int =
        (select count(*) from sys.columns where object_id = @table_type_object_id);
    exec Assert.Equals @column_count, 1;

    exec(N'drop procedure dbo.__sstr_ct_tt_proc');

    exec dbo.create_type_teardown;
end
go

-- 39. Both/neither kind properties and top-level nullable with columns -> 50000.
create or alter procedure dbo.create_type_both_kinds_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt_bad",
        "base_type": "int",
        "columns": [ { "name": "Id", "type": "int" } ]
    }';
end
go

create or alter procedure dbo.create_type_no_kind_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{ "name": "__sstr_ct_tt_bad" }';
end
go

create or alter procedure dbo.create_type_nullable_with_columns_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt_bad",
        "columns": [ { "name": "Id", "type": "int" } ],
        "nullable": true
    }';
end
go

create or alter procedure sstr.create_type_should_error_for_invalid_kind_properties
as
begin
    exec dbo.create_type_setup;

    exec Assert.Raises 'dbo.create_type_both_kinds_internal', 50000;
    exec Assert.Raises 'dbo.create_type_no_kind_internal', 50000;
    exec Assert.Raises 'dbo.create_type_nullable_with_columns_internal', 50000;

    exec dbo.create_type_teardown;
end
go

-- 40. Invalid columns shapes/properties -> 50000.
create or alter procedure dbo.create_type_columns_object_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt_bad",
        "columns": {}
    }';
end
go

create or alter procedure dbo.create_type_columns_empty_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt_bad",
        "columns": []
    }';
end
go

create or alter procedure dbo.create_type_column_missing_name_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt_bad",
        "columns": [ { "type": "int" } ]
    }';
end
go

create or alter procedure dbo.create_type_column_duplicate_name_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt_bad",
        "columns": [
            { "name": "Id", "type": "int" },
            { "name": "Id", "type": "bigint" }
        ]
    }';
end
go

create or alter procedure dbo.create_type_column_unknown_property_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt_bad",
        "columns": [ { "name": "Id", "type": "int", "bogus": 1 } ]
    }';
end
go

create or alter procedure sstr.create_type_should_error_for_invalid_columns
as
begin
    exec dbo.create_type_setup;

    exec Assert.Raises 'dbo.create_type_columns_object_internal', 50000;
    exec Assert.Raises 'dbo.create_type_columns_empty_internal', 50000;
    exec Assert.Raises 'dbo.create_type_column_missing_name_internal', 50000;
    exec Assert.Raises 'dbo.create_type_column_duplicate_name_internal', 50000;
    exec Assert.Raises 'dbo.create_type_column_unknown_property_internal', 50000;

    exec dbo.create_type_teardown;
end
go

-- 41. Invalid column type and nullable conflict -> 50002.
create or alter procedure dbo.create_type_column_bad_type_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt_bad",
        "columns": [ { "name": "Id", "type": "not_a_type" } ]
    }';
end
go

create or alter procedure dbo.create_type_column_nullable_conflict_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt_bad",
        "columns": [ { "name": "Id", "type": "int?", "nullable": false } ]
    }';
end
go

create or alter procedure sstr.create_type_should_error_for_invalid_column_types
as
begin
    exec dbo.create_type_setup;

    exec Assert.Raises 'dbo.create_type_column_bad_type_internal', 50002;
    exec Assert.Raises 'dbo.create_type_column_nullable_conflict_internal', 50002;

    exec dbo.create_type_teardown;
end
go

-- 42. An alias/table kind mismatch -> 50010.
create or alter procedure dbo.create_type_alias_to_table_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_alias_kind",
        "columns": [ { "name": "Id", "type": "int" } ]
    }';
end
go

create or alter procedure dbo.create_type_table_to_alias_internal
as
begin
    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt_kind",
        "base_type": "int"
    }';
end
go

create or alter procedure sstr.create_type_should_error_for_kind_mismatch
as
begin
    exec dbo.create_type_setup;

    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_alias_kind",
        "base_type": "int"
    }';

    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt_kind",
        "columns": [ { "name": "Id", "type": "int" } ]
    }';

    exec Assert.Raises 'dbo.create_type_alias_to_table_internal', 50010;
    exec Assert.Raises 'dbo.create_type_table_to_alias_internal', 50010;

    declare @alias_is_table_type bit =
        (select is_table_type from sys.types where user_type_id = type_id(N'dbo.__sstr_ct_alias_kind'));
    exec Assert.Equals @alias_is_table_type, 0;

    declare @table_is_table_type bit =
        (select is_table_type from sys.types where user_type_id = type_id(N'dbo.__sstr_ct_tt_kind'));
    exec Assert.Equals @table_is_table_type, 1;

    exec dbo.create_type_teardown;
end
go

-- 43. A table type column can use an alias type and stays idempotent.
create or alter procedure sstr.create_type_should_use_alias_type_in_table_type
as
begin
    exec dbo.create_type_setup;

    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_alias_col",
        "base_type": "int"
    }';

    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt_alias",
        "columns": [
            { "name": "x", "type": "dbo.__sstr_ct_alias_col" }
        ]
    }';

    declare @alias_type_id int = type_id(N'dbo.__sstr_ct_alias_col');
    declare @table_type_object_id int =
        (select type_table_object_id from sys.table_types where user_type_id = type_id(N'dbo.__sstr_ct_tt_alias'));

    declare @column_type_id int =
    (
        select user_type_id
        from sys.columns
        where object_id = @table_type_object_id
          and name = N'x'
    );
    exec Assert.Equals @column_type_id, @alias_type_id;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt_alias",
        "columns": [
            { "name": "x", "type": "dbo.__sstr_ct_alias_col" }
        ]
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'NO CHANGE';
    drop table #r;

    exec dbo.create_type_teardown;
end
go

-- 44. Table type columns of varied system types converge without recreation.
create or alter procedure sstr.create_type_should_converge_table_type_column_types
as
begin
    exec dbo.create_type_setup;

    exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt_types",
        "columns": [
            { "name": "a", "type": "decimal(10,2)" },
            { "name": "b", "type": "nchar(10)" },
            { "name": "c", "type": "nvarchar(max)" },
            { "name": "d", "type": "varbinary(max)" },
            { "name": "e", "type": "time(3)" },
            { "name": "f", "type": "datetime2(3)" },
            { "name": "g", "type": "datetimeoffset(3)" },
            { "name": "h", "type": "date" },
            { "name": "i", "type": "money" },
            { "name": "j", "type": "uniqueidentifier" },
            { "name": "k", "type": "xml" },
            { "name": "l", "type": "sysname" }
        ]
    }';

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_type @spec = N'{
        "name": "__sstr_ct_tt_types",
        "columns": [
            { "name": "a", "type": "decimal(10,2)" },
            { "name": "b", "type": "nchar(10)" },
            { "name": "c", "type": "nvarchar(max)" },
            { "name": "d", "type": "varbinary(max)" },
            { "name": "e", "type": "time(3)" },
            { "name": "f", "type": "datetime2(3)" },
            { "name": "g", "type": "datetimeoffset(3)" },
            { "name": "h", "type": "date" },
            { "name": "i", "type": "money" },
            { "name": "j", "type": "uniqueidentifier" },
            { "name": "k", "type": "xml" },
            { "name": "l", "type": "sysname" }
        ]
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'NO CHANGE';
    drop table #r;

    declare @table_type_object_id int =
        (select type_table_object_id from sys.table_types where user_type_id = type_id(N'dbo.__sstr_ct_tt_types'));

    declare @column_count int =
        (select count(*) from sys.columns where object_id = @table_type_object_id);
    exec Assert.Equals @column_count, 12;

    exec dbo.create_type_teardown;
end
go
