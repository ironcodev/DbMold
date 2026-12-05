-- =============================================
-- Tests for $(SchemaName).drop_default
-- =============================================

create or alter procedure dbo.drop_default_setup
as
begin
    if object_id('dbo.__sstr_dd_tbl', 'U') is not null
        drop table dbo.__sstr_dd_tbl;

    create table dbo.__sstr_dd_tbl
    (
        Id              int          not null,
        NoDefault       int          null,
        WithDefault     int          not null DEFAULT (0),
        WithNamedDefault int         not null constraint DF___sstr_dd_named DEFAULT (7),
        WithStringDefault nvarchar(50) not null DEFAULT (N'hello')
    );
end
go

create or alter procedure dbo.drop_default_teardown
as
begin
    if object_id('dbo.__sstr_dd_tbl', 'U') is not null
        drop table dbo.__sstr_dd_tbl;
end
go

-- 1. Drops an existing default.
create or alter procedure sstr.drop_default_should_drop_existing_default
as
begin
    exec dbo.drop_default_setup;

    exec $(SchemaName).drop_default @spec = N'{
        "name": "dbo.__sstr_dd_tbl.WithDefault"
    }';

    declare @result bit = $(SchemaName).default_exists(N'dbo.__sstr_dd_tbl.WithDefault', null);
    exec Assert.Equals @result, 0;

    exec dbo.drop_default_teardown;
end
go

-- 2. Drops a custom-named default.
create or alter procedure sstr.drop_default_should_drop_named_default
as
begin
    exec dbo.drop_default_setup;

    exec $(SchemaName).drop_default @spec = N'{
        "name": "dbo.__sstr_dd_tbl.WithNamedDefault"
    }';

    declare @count int =
        (select count(*) from sys.default_constraints
         where name = N'DF___sstr_dd_named'
           and parent_object_id = object_id('dbo.__sstr_dd_tbl'));

    exec Assert.Equals @count, 0;

    exec dbo.drop_default_teardown;
end
go

-- 3. Drops a string default.
create or alter procedure sstr.drop_default_should_drop_string_default
as
begin
    exec dbo.drop_default_setup;

    exec $(SchemaName).drop_default @spec = N'{
        "name": "dbo.__sstr_dd_tbl.WithStringDefault"
    }';

    declare @result bit = $(SchemaName).default_exists(N'dbo.__sstr_dd_tbl.WithStringDefault', null);
    exec Assert.Equals @result, 0;

    exec dbo.drop_default_teardown;
end
go

-- 4. Idempotent: a column without a default is a silent no-op.
create or alter procedure sstr.drop_default_should_be_noop_when_no_default
as
begin
    exec dbo.drop_default_setup;

    exec $(SchemaName).drop_default @spec = N'{
        "name": "dbo.__sstr_dd_tbl.NoDefault"
    }';

    exec Assert.IsTrue 1;

    -- No exception was thrown; reaching here is the assertion.
    exec dbo.drop_default_teardown;
end
go

-- 5. Idempotent: dropping twice is safe.
create or alter procedure sstr.drop_default_should_be_idempotent
as
begin
    exec dbo.drop_default_setup;

    exec $(SchemaName).drop_default @spec = N'{
        "name": "dbo.__sstr_dd_tbl.WithDefault"
    }';
    exec $(SchemaName).drop_default @spec = N'{
        "name": "dbo.__sstr_dd_tbl.WithDefault"
    }';

    declare @result bit = $(SchemaName).default_exists(N'dbo.__sstr_dd_tbl.WithDefault', null);
    exec Assert.Equals @result, 0;

    exec dbo.drop_default_teardown;
end
go

-- 6. Missing table -> silent no-op.
create or alter procedure sstr.drop_default_should_be_noop_for_missing_table
as
begin
    exec $(SchemaName).drop_default @spec = N'{
        "name": "dbo.__sstr_no_such_table.Col"
    }';

    exec Assert.IsTrue 1;
    -- No exception was thrown.
end
go

-- 7. Missing column -> silent no-op.
create or alter procedure sstr.drop_default_should_be_noop_for_missing_column
as
begin
    exec dbo.drop_default_setup;

    exec $(SchemaName).drop_default @spec = N'{
        "name": "dbo.__sstr_dd_tbl.NoSuchColumn"
    }';

    exec Assert.IsTrue 1;
    -- No exception was thrown.
    exec dbo.drop_default_teardown;
end
go

-- 8. Invalid JSON -> error.
create or alter procedure sstr.drop_default_should_error_for_invalid_json
as
begin
    declare @caught bit = 0;
    begin try
        exec $(SchemaName).drop_default @spec = N'not json';
    end try
    begin catch
        set @caught = 1;
    end catch
    exec Assert.Equals @caught, 1;
end
go

-- 9. null name -> error.
create or alter procedure sstr.drop_default_should_error_for_null_name
as
begin
    declare @caught bit = 0;
    begin try
        exec $(SchemaName).drop_default @spec = N'{}';
    end try
    begin catch
        set @caught = 1;
    end catch
    exec Assert.Equals @caught, 1;
end
go

-- 10. Empty name -> error.
create or alter procedure sstr.drop_default_should_error_for_empty_name
as
begin
    declare @caught bit = 0;
    begin try
        exec $(SchemaName).drop_default @spec = N'{ "name": "" }';
    end try
    begin catch
        set @caught = 1;
    end catch
    exec Assert.Equals @caught, 1;
end
go

-- 11. Dry run returns SQL without dropping.
create or alter procedure sstr.drop_default_should_dry_run_without_dropping
as
begin
    exec dbo.drop_default_setup;

    exec $(SchemaName).drop_default @spec = N'{
        "name": "dbo.__sstr_dd_tbl.WithDefault",
        "dryRun": true
    }';

    declare @still_there bit = $(SchemaName).default_exists(N'dbo.__sstr_dd_tbl.WithDefault', null);
    exec Assert.Equals @still_there, 1;

    exec dbo.drop_default_teardown;
end
go
