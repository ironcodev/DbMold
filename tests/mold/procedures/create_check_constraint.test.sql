-- =============================================
-- Tests for $(SchemaName).create_check_constraint
-- =============================================

create or alter procedure dbo.create_check_constraint_setup
as
begin
    if object_id('dbo.__sstr_cck_tbl', 'U') is not null
        drop table dbo.__sstr_cck_tbl;

    create table dbo.__sstr_cck_tbl
    (
        Id    int  not null,
        Price int  null,
        Qty   int  null
    );

    if object_id('dbo.__sstr_cck_default_tbl', 'U') is not null
        drop table dbo.__sstr_cck_default_tbl;

    create table dbo.__sstr_cck_default_tbl
    (
        Id    int  not null constraint __sstr_cck_df default 0,
        Price int  null
    );
end
go

create or alter procedure dbo.create_check_constraint_teardown
as
begin
    if object_id('dbo.__sstr_cck_tbl', 'U') is not null
        drop table dbo.__sstr_cck_tbl;

    if object_id('dbo.__sstr_cck_default_tbl', 'U') is not null
        drop table dbo.__sstr_cck_default_tbl;
end
go

-- 1. Creates a CHECK constraint, enabled and trusted.
create or alter procedure sstr.create_check_constraint_should_create
as
begin
    exec dbo.create_check_constraint_setup;

    exec $(SchemaName).create_check_constraint @spec = N'{
        "name": "CK_cck_price",
        "table": "dbo.__sstr_cck_tbl",
        "definition": "[Price] > 0"
    }';

    declare @count int =
        (select count(*) from sys.check_constraints
         where parent_object_id = object_id('dbo.__sstr_cck_tbl')
           and name = N'CK_cck_price');
    exec Assert.Equals @count, 1;

    declare @is_disabled bit =
        (select is_disabled from sys.check_constraints
         where parent_object_id = object_id('dbo.__sstr_cck_tbl')
           and name = N'CK_cck_price');
    exec Assert.Equals @is_disabled, 0;

    declare @is_not_trusted bit =
        (select is_not_trusted from sys.check_constraints
         where parent_object_id = object_id('dbo.__sstr_cck_tbl')
           and name = N'CK_cck_price');
    exec Assert.Equals @is_not_trusted, 0;

    exec dbo.create_check_constraint_teardown;
end
go

-- 2. Derives the default name from the normalized definition hash.
create or alter procedure sstr.create_check_constraint_should_derive_default_name
as
begin
    exec dbo.create_check_constraint_setup;

    exec $(SchemaName).create_check_constraint @spec = N'{
        "table": "dbo.__sstr_cck_tbl",
        "definition": "[Price] > 0"
    }';

    declare @hash8 varchar(8) = right(
        convert(varchar(64), hashbytes(
            'SHA2_256',
            $(SchemaName)._normalize_check_expression(N'[Price] > 0')), 2),
        8);
    declare @expected_name sysname = N'CK___sstr_cck_tbl_' + @hash8;

    declare @count int =
        (select count(*) from sys.check_constraints
         where parent_object_id = object_id('dbo.__sstr_cck_tbl')
           and name = @expected_name);
    exec Assert.Equals @count, 1;

    exec dbo.create_check_constraint_teardown;
end
go

-- 3. Idempotent: re-running the same spec is a NO CHANGE.
create or alter procedure sstr.create_check_constraint_should_be_idempotent
as
begin
    exec dbo.create_check_constraint_setup;

    declare @cck_spec nvarchar(max) = N'{
        "name": "CK_cck_price",
        "table": "dbo.__sstr_cck_tbl",
        "definition": "[Price] > 0"
    }';

    exec $(SchemaName).create_check_constraint @spec = @cck_spec;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_check_constraint @spec = @cck_spec;

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'NO CHANGE';
    drop table #r;

    declare @count int =
        (select count(*) from sys.check_constraints
         where parent_object_id = object_id('dbo.__sstr_cck_tbl')
           and name = N'CK_cck_price');
    exec Assert.Equals @count, 1;

    exec dbo.create_check_constraint_teardown;
end
go

-- 4. Converges to a changed definition, keeping exactly one constraint.
create or alter procedure sstr.create_check_constraint_should_converge_definition
as
begin
    exec dbo.create_check_constraint_setup;

    exec $(SchemaName).create_check_constraint @spec = N'{
        "name": "CK_cck_price",
        "table": "dbo.__sstr_cck_tbl",
        "definition": "[Price] > 0"
    }';

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_check_constraint @spec = N'{
        "name": "CK_cck_price",
        "table": "dbo.__sstr_cck_tbl",
        "definition": "[Price] > 10"
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'ALTERED';
    drop table #r;

    declare @count int =
        (select count(*) from sys.check_constraints
         where parent_object_id = object_id('dbo.__sstr_cck_tbl')
           and name = N'CK_cck_price');
    exec Assert.Equals @count, 1;

    declare @stored nvarchar(max) =
        (select definition from sys.check_constraints
         where parent_object_id = object_id('dbo.__sstr_cck_tbl')
           and name = N'CK_cck_price');
    declare @actual nvarchar(max) = $(SchemaName)._normalize_check_expression(@stored);
    declare @expected nvarchar(max) = $(SchemaName)._normalize_check_expression(N'[Price] > 10');
    exec Assert.MaxEquals @actual, @expected;

    exec dbo.create_check_constraint_teardown;
end
go

-- 5. "dryRun": true returns the SQL and creates nothing.
create or alter procedure sstr.create_check_constraint_should_not_create_on_dry_run
as
begin
    exec dbo.create_check_constraint_setup;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_check_constraint @spec = N'{
        "name": "CK_cck_price",
        "table": "dbo.__sstr_cck_tbl",
        "definition": "[Price] > 0",
        "dryRun": true
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'DRY RUN';

    declare @detail nvarchar(max) = (select detail from #r);
    declare @expected nvarchar(max) = N'alter table [dbo].[__sstr_cck_tbl] with check add constraint [CK_cck_price] check ([Price] > 0);';
    exec Assert.MaxEquals @detail, @expected;
    drop table #r;

    declare @count int =
        (select count(*) from sys.check_constraints
         where parent_object_id = object_id('dbo.__sstr_cck_tbl')
           and name = N'CK_cck_price');
    exec Assert.Equals @count, 0;

    exec dbo.create_check_constraint_teardown;
end
go

-- 6. "disabled": true creates a disabled constraint.
create or alter procedure sstr.create_check_constraint_should_create_disabled
as
begin
    exec dbo.create_check_constraint_setup;

    exec $(SchemaName).create_check_constraint @spec = N'{
        "name": "CK_cck_price",
        "table": "dbo.__sstr_cck_tbl",
        "definition": "[Price] > 0",
        "disabled": true
    }';

    declare @is_disabled bit =
        (select is_disabled from sys.check_constraints
         where parent_object_id = object_id('dbo.__sstr_cck_tbl')
           and name = N'CK_cck_price');
    exec Assert.Equals @is_disabled, 1;

    exec dbo.create_check_constraint_teardown;
end
go

-- 7. "not_for_replication": true emits CHECK NOT FOR REPLICATION.
create or alter procedure sstr.create_check_constraint_should_set_not_for_replication
as
begin
    exec dbo.create_check_constraint_setup;

    exec $(SchemaName).create_check_constraint @spec = N'{
        "name": "CK_cck_price",
        "table": "dbo.__sstr_cck_tbl",
        "definition": "[Price] > 0",
        "not_for_replication": true
    }';

    declare @nfr bit =
        (select is_not_for_replication from sys.check_constraints
         where parent_object_id = object_id('dbo.__sstr_cck_tbl')
           and name = N'CK_cck_price');
    exec Assert.Equals @nfr, 1;

    exec dbo.create_check_constraint_teardown;
end
go

-- 8. "rebuild": true re-creates the constraint and keeps exactly one.
create or alter procedure sstr.create_check_constraint_should_rebuild
as
begin
    exec dbo.create_check_constraint_setup;

    exec $(SchemaName).create_check_constraint @spec = N'{
        "name": "CK_cck_price",
        "table": "dbo.__sstr_cck_tbl",
        "definition": "[Price] > 0"
    }';

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_check_constraint @spec = N'{
        "name": "CK_cck_price",
        "table": "dbo.__sstr_cck_tbl",
        "definition": "[Price] > 0",
        "rebuild": true
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'ALTERED';
    drop table #r;

    declare @count int =
        (select count(*) from sys.check_constraints
         where parent_object_id = object_id('dbo.__sstr_cck_tbl')
           and name = N'CK_cck_price');
    exec Assert.Equals @count, 1;

    exec dbo.create_check_constraint_teardown;
end
go

-- 9. Missing table -> error 50001.
create or alter procedure dbo.create_check_constraint_missing_table_internal
as
begin
    exec $(SchemaName).create_check_constraint @spec = N'{
        "name": "CK_cck_price",
        "table": "dbo.__sstr_cck_no_such_table",
        "definition": "[Price] > 0"
    }';
end
go

create or alter procedure sstr.create_check_constraint_should_error_for_missing_table
as
begin
    exec dbo.create_check_constraint_setup;

    exec Assert.Raises 'dbo.create_check_constraint_missing_table_internal', 50001;

    exec dbo.create_check_constraint_teardown;
end
go

-- 10. Invalid JSON -> error 50000.
create or alter procedure dbo.create_check_constraint_invalid_json_internal
as
begin
    exec $(SchemaName).create_check_constraint @spec = N'{ not valid json';
end
go

create or alter procedure sstr.create_check_constraint_should_error_for_invalid_json
as
begin
    exec dbo.create_check_constraint_setup;

    exec Assert.Raises 'dbo.create_check_constraint_invalid_json_internal', 50000;

    exec dbo.create_check_constraint_teardown;
end
go

-- 11. Empty definition -> error 50000.
create or alter procedure dbo.create_check_constraint_empty_definition_internal
as
begin
    exec $(SchemaName).create_check_constraint @spec = N'{
        "name": "CK_cck_price",
        "table": "dbo.__sstr_cck_tbl",
        "definition": ""
    }';
end
go

create or alter procedure sstr.create_check_constraint_should_error_for_empty_definition
as
begin
    exec dbo.create_check_constraint_setup;

    exec Assert.Raises 'dbo.create_check_constraint_empty_definition_internal', 50000;

    declare @count int =
        (select count(*) from sys.check_constraints
         where parent_object_id = object_id('dbo.__sstr_cck_tbl')
           and name = N'CK_cck_price');
    exec Assert.Equals @count, 0;

    exec dbo.create_check_constraint_teardown;
end
go

-- 12. "definition" that is not a string -> error 50000.
create or alter procedure dbo.create_check_constraint_definition_not_string_internal
as
begin
    exec $(SchemaName).create_check_constraint @spec = N'{
        "name": "CK_cck_price",
        "table": "dbo.__sstr_cck_tbl",
        "definition": [ "[Price] > 0" ]
    }';
end
go

create or alter procedure sstr.create_check_constraint_should_error_for_definition_not_string
as
begin
    exec dbo.create_check_constraint_setup;

    exec Assert.Raises 'dbo.create_check_constraint_definition_not_string_internal', 50000;

    exec dbo.create_check_constraint_teardown;
end
go

-- 13. Name already used by a default constraint -> error 50010.
create or alter procedure dbo.create_check_constraint_name_collision_internal
as
begin
    exec $(SchemaName).create_check_constraint @spec = N'{
        "name": "__sstr_cck_df",
        "table": "dbo.__sstr_cck_default_tbl",
        "definition": "[Price] > 0"
    }';
end
go

create or alter procedure sstr.create_check_constraint_should_error_for_name_collision
as
begin
    exec dbo.create_check_constraint_setup;

    exec Assert.Raises 'dbo.create_check_constraint_name_collision_internal', 50010;

    declare @count int =
        (select count(*) from sys.check_constraints
         where parent_object_id = object_id('dbo.__sstr_cck_default_tbl')
           and name = N'__sstr_cck_df');
    exec Assert.Equals @count, 0;

    exec dbo.create_check_constraint_teardown;
end
go
