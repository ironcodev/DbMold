-- =============================================
-- Tests for $(SchemaName).drop_sequence
-- =============================================

create or alter procedure dbo.drop_sequence_setup
as
begin
    if object_id('dbo.__sstr_seq_dep_tbl', 'U') is not null
        drop table dbo.__sstr_seq_dep_tbl;

    drop sequence if exists dbo.__sstr_seq_basic;

    if schema_id('__sstr_seq_schema') is not null
    begin
        if object_id('__sstr_seq_schema.__sstr_seq_custom', 'SO') is not null
            drop sequence __sstr_seq_schema.__sstr_seq_custom;

        exec(N'drop schema __sstr_seq_schema');
    end;

    exec(N'create schema __sstr_seq_schema');

    create sequence dbo.__sstr_seq_basic
        as int
        start with 1;

    create sequence __sstr_seq_schema.__sstr_seq_custom
        as int
        start with 1;
end
go

create or alter procedure dbo.drop_sequence_teardown
as
begin
    if object_id('dbo.__sstr_seq_dep_tbl', 'U') is not null
        drop table dbo.__sstr_seq_dep_tbl;

    drop sequence if exists dbo.__sstr_seq_basic;

    -- Sequences must be dropped before their schema can be dropped.
    if schema_id('__sstr_seq_schema') is not null
    begin
        if object_id('__sstr_seq_schema.__sstr_seq_custom', 'SO') is not null
            drop sequence __sstr_seq_schema.__sstr_seq_custom;

        exec(N'drop schema __sstr_seq_schema');
    end;
end
go

-- 1. Drops an existing sequence.
create or alter procedure sstr.drop_sequence_should_drop_existing
as
begin
    exec dbo.drop_sequence_setup;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).drop_sequence @spec = N'{ "name": "dbo.__sstr_seq_basic" }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'DROPPED';
    drop table #r;

    declare @exists bit = $(SchemaName).sequence_exists(N'dbo.__sstr_seq_basic');
    exec Assert.Equals @exists, 0;

    exec dbo.drop_sequence_teardown;
end
go

-- 2. A missing sequence is a NO CHANGE no-op.
create or alter procedure sstr.drop_sequence_should_be_noop_when_sequence_missing
as
begin
    exec dbo.drop_sequence_setup;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).drop_sequence @spec = N'{ "name": "dbo.__sstr_seq_no_such" }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'NO CHANGE';
    drop table #r;

    declare @exists bit = $(SchemaName).sequence_exists(N'dbo.__sstr_seq_basic');
    exec Assert.Equals @exists, 1;

    exec dbo.drop_sequence_teardown;
end
go

-- 3. A missing schema is a NO CHANGE no-op.
create or alter procedure sstr.drop_sequence_should_be_noop_when_schema_missing
as
begin
    exec dbo.drop_sequence_setup;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).drop_sequence @spec = N'{
        "name": "__sstr_seq_no_schema.__sstr_seq_basic"
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'NO CHANGE';
    drop table #r;

    declare @exists bit = $(SchemaName).sequence_exists(N'dbo.__sstr_seq_basic');
    exec Assert.Equals @exists, 1;

    exec dbo.drop_sequence_teardown;
end
go

-- 4. A dry run returns the DROP SQL and keeps the sequence.
create or alter procedure sstr.drop_sequence_should_dry_run_without_dropping
as
begin
    exec dbo.drop_sequence_setup;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).drop_sequence @spec = N'{
        "name": "dbo.__sstr_seq_basic",
        "dryRun": true
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'DRY RUN';

    declare @detail nvarchar(max) = (select detail from #r);
    declare @expected nvarchar(max) = N'drop sequence if exists [dbo].[__sstr_seq_basic];';
    exec Assert.MaxEquals @detail, @expected;
    drop table #r;

    declare @exists bit = $(SchemaName).sequence_exists(N'dbo.__sstr_seq_basic');
    exec Assert.Equals @exists, 1;

    exec dbo.drop_sequence_teardown;
end
go

-- 5. Dropping twice is idempotent: the second call is a NO CHANGE.
create or alter procedure sstr.drop_sequence_should_be_idempotent
as
begin
    exec dbo.drop_sequence_setup;

    exec $(SchemaName).drop_sequence @spec = N'{ "name": "dbo.__sstr_seq_basic" }';

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).drop_sequence @spec = N'{ "name": "dbo.__sstr_seq_basic" }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'NO CHANGE';
    drop table #r;

    declare @exists bit = $(SchemaName).sequence_exists(N'dbo.__sstr_seq_basic');
    exec Assert.Equals @exists, 0;

    exec dbo.drop_sequence_teardown;
end
go

-- 6. Drops a schema-qualified sequence.
create or alter procedure sstr.drop_sequence_should_drop_schema_qualified
as
begin
    exec dbo.drop_sequence_setup;

    exec $(SchemaName).drop_sequence @spec = N'{
        "name": "__sstr_seq_schema.__sstr_seq_custom"
    }';

    declare @exists bit = $(SchemaName).sequence_exists(N'__sstr_seq_schema.__sstr_seq_custom');
    exec Assert.Equals @exists, 0;

    declare @kept bit = $(SchemaName).sequence_exists(N'dbo.__sstr_seq_basic');
    exec Assert.Equals @kept, 1;

    exec dbo.drop_sequence_teardown;
end
go

-- 7. Drops an unqualified sequence name.
create or alter procedure sstr.drop_sequence_should_drop_unqualified_name
as
begin
    exec dbo.drop_sequence_setup;

    exec $(SchemaName).drop_sequence @spec = N'{ "name": "__sstr_seq_basic" }';

    declare @exists bit = $(SchemaName).sequence_exists(N'dbo.__sstr_seq_basic');
    exec Assert.Equals @exists, 0;

    exec dbo.drop_sequence_teardown;
end
go

-- 8. A dependent default constraint blocks the drop; the sequence remains.
create or alter procedure dbo.drop_sequence_dependency_internal
as
begin
    exec $(SchemaName).drop_sequence @spec = N'{ "name": "dbo.__sstr_seq_basic" }';
end
go

create or alter procedure sstr.drop_sequence_should_fail_when_dependency_exists
as
begin
    exec dbo.drop_sequence_setup;

    create table dbo.__sstr_seq_dep_tbl
    (
        Id  int not null,
        Num int not null constraint DF___sstr_seq_dep_tbl
            default (next value for dbo.__sstr_seq_basic)
    );

    exec Assert.Raises 'dbo.drop_sequence_dependency_internal';

    declare @exists bit = $(SchemaName).sequence_exists(N'dbo.__sstr_seq_basic');
    exec Assert.Equals @exists, 1;

    exec dbo.drop_sequence_teardown;
end
go

-- 9. Invalid JSON -> error 50000.
create or alter procedure dbo.drop_sequence_invalid_json_internal
as
begin
    exec $(SchemaName).drop_sequence @spec = N'{ not valid json';
end
go

create or alter procedure sstr.drop_sequence_should_error_for_invalid_json
as
begin
    exec dbo.drop_sequence_setup;

    exec Assert.Raises 'dbo.drop_sequence_invalid_json_internal', 50000;

    exec dbo.drop_sequence_teardown;
end
go

-- 10. Missing name -> error 50000.
create or alter procedure dbo.drop_sequence_missing_name_internal
as
begin
    exec $(SchemaName).drop_sequence @spec = N'{}';
end
go

create or alter procedure sstr.drop_sequence_should_error_for_missing_name
as
begin
    exec dbo.drop_sequence_setup;

    exec Assert.Raises 'dbo.drop_sequence_missing_name_internal', 50000;

    exec dbo.drop_sequence_teardown;
end
go

-- 11. Empty name -> error 50000.
create or alter procedure dbo.drop_sequence_empty_name_internal
as
begin
    exec $(SchemaName).drop_sequence @spec = N'{ "name": "" }';
end
go

create or alter procedure sstr.drop_sequence_should_error_for_empty_name
as
begin
    exec dbo.drop_sequence_setup;

    exec Assert.Raises 'dbo.drop_sequence_empty_name_internal', 50000;

    exec dbo.drop_sequence_teardown;
end
go

-- 12. Four-part name -> error 50000.
create or alter procedure dbo.drop_sequence_invalid_name_internal
as
begin
    declare @name nvarchar(1035) = db_name() + N'.dbo.__sstr_seq_basic.col';
    declare @spec nvarchar(max) = N'{ "name": "' + @name + N'" }';

    exec $(SchemaName).drop_sequence @spec = @spec;
end
go

create or alter procedure sstr.drop_sequence_should_error_for_invalid_name
as
begin
    exec dbo.drop_sequence_setup;

    exec Assert.Raises 'dbo.drop_sequence_invalid_name_internal', 50000;

    exec dbo.drop_sequence_teardown;
end
go

-- 13. Cross-database name -> error 50000, sequence untouched.
create or alter procedure dbo.drop_sequence_cross_database_internal
as
begin
    exec $(SchemaName).drop_sequence @spec = N'{ "name": "tempdb.dbo.__sstr_seq_basic" }';
end
go

create or alter procedure sstr.drop_sequence_should_error_for_cross_database_name
as
begin
    exec dbo.drop_sequence_setup;

    exec Assert.Raises 'dbo.drop_sequence_cross_database_internal', 50000;

    declare @exists bit = $(SchemaName).sequence_exists(N'dbo.__sstr_seq_basic');
    exec Assert.Equals @exists, 1;

    exec dbo.drop_sequence_teardown;
end
go

-- 14. Temp name -> error 50000.
create or alter procedure dbo.drop_sequence_temp_name_internal
as
begin
    exec $(SchemaName).drop_sequence @spec = N'{ "name": "#__sstr_seq_basic" }';
end
go

create or alter procedure sstr.drop_sequence_should_error_for_temp_name
as
begin
    exec dbo.drop_sequence_setup;

    exec Assert.Raises 'dbo.drop_sequence_temp_name_internal', 50000;

    exec dbo.drop_sequence_teardown;
end
go
