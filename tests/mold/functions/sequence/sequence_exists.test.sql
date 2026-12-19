-- =============================================
-- Tests for $(SchemaName).sequence_exists
-- =============================================

create or alter procedure dbo.sequence_exists_setup
as
begin
    drop sequence if exists dbo.__sstr_seq_basic;

    if object_id('dbo.__sstr_seq_tbl', 'U') is not null
        drop table dbo.__sstr_seq_tbl;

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

    create table dbo.__sstr_seq_tbl
    (
        Id int not null
    );
end
go

create or alter procedure dbo.sequence_exists_teardown
as
begin
    drop sequence if exists dbo.__sstr_seq_basic;

    if object_id('dbo.__sstr_seq_tbl', 'U') is not null
        drop table dbo.__sstr_seq_tbl;

    -- Sequences must be dropped before their schema can be dropped.
    if schema_id('__sstr_seq_schema') is not null
    begin
        if object_id('__sstr_seq_schema.__sstr_seq_custom', 'SO') is not null
            drop sequence __sstr_seq_schema.__sstr_seq_custom;

        exec(N'drop schema __sstr_seq_schema');
    end;
end
go

-- 1. Returns 1 for an existing sequence by its unqualified name.
create or alter procedure sstr.sequence_exists_should_return_1_for_unqualified_name
as
begin
    exec dbo.sequence_exists_setup;

    declare @result bit = $(SchemaName).sequence_exists(N'__sstr_seq_basic');
    exec Assert.Equals @result, 1;

    exec dbo.sequence_exists_teardown;
end
go

-- 2. Returns 1 for a schema-qualified sequence name.
create or alter procedure sstr.sequence_exists_should_return_1_for_schema_qualified_name
as
begin
    exec dbo.sequence_exists_setup;

    declare @result bit = $(SchemaName).sequence_exists(N'dbo.__sstr_seq_basic');
    exec Assert.Equals @result, 1;

    exec dbo.sequence_exists_teardown;
end
go

-- 3. Returns 1 for a db.schema.sequence name.
create or alter procedure sstr.sequence_exists_should_return_1_for_db_qualified_name
as
begin
    exec dbo.sequence_exists_setup;

    declare @current_db sysname = db_name();
    declare @name nvarchar(1035) = @current_db + N'.dbo.__sstr_seq_basic';

    declare @result bit = $(SchemaName).sequence_exists(@name);
    exec Assert.Equals @result, 1;

    exec dbo.sequence_exists_teardown;
end
go

-- 4. Returns 1 for a bracket-quoted name.
create or alter procedure sstr.sequence_exists_should_return_1_for_bracket_quoted_name
as
begin
    exec dbo.sequence_exists_setup;

    declare @result bit =
        $(SchemaName).sequence_exists(N'[__sstr_seq_schema].[__sstr_seq_custom]');
    exec Assert.Equals @result, 1;

    exec dbo.sequence_exists_teardown;
end
go

-- 5. Returns 0 for a missing sequence.
create or alter procedure sstr.sequence_exists_should_return_0_for_missing_sequence
as
begin
    exec dbo.sequence_exists_setup;

    declare @result bit = $(SchemaName).sequence_exists(N'dbo.__sstr_seq_no_such');
    exec Assert.Equals @result, 0;

    exec dbo.sequence_exists_teardown;
end
go

-- 6. Returns 0 for an empty name.
create or alter procedure sstr.sequence_exists_should_return_0_for_empty_name
as
begin
    exec dbo.sequence_exists_setup;

    declare @name $(SchemaName).object_name = N'';
    declare @result bit = $(SchemaName).sequence_exists(@name);
    exec Assert.Equals @result, 0;

    exec dbo.sequence_exists_teardown;
end
go

-- 7. Returns 0 for a null name.
create or alter procedure sstr.sequence_exists_should_return_0_for_null_name
as
begin
    exec dbo.sequence_exists_setup;

    declare @name $(SchemaName).object_name;
    declare @result bit = $(SchemaName).sequence_exists(@name);
    exec Assert.Equals @result, 0;

    exec dbo.sequence_exists_teardown;
end
go

-- 8. Returns 0 for a temp name (#); sequences cannot be temporary.
create or alter procedure sstr.sequence_exists_should_return_0_for_temp_name
as
begin
    exec dbo.sequence_exists_setup;

    declare @result bit = $(SchemaName).sequence_exists(N'#__sstr_seq_basic');
    exec Assert.Equals @result, 0;

    exec dbo.sequence_exists_teardown;
end
go

-- 9. Returns 0 for a cross-database name.
create or alter procedure sstr.sequence_exists_should_return_0_for_cross_database_name
as
begin
    exec dbo.sequence_exists_setup;

    declare @result bit = $(SchemaName).sequence_exists(N'tempdb.dbo.__sstr_seq_basic');
    exec Assert.Equals @result, 0;

    exec dbo.sequence_exists_teardown;
end
go

-- 10. A table with the same name does not satisfy the predicate.
create or alter procedure sstr.sequence_exists_should_return_0_for_table_with_same_name
as
begin
    exec dbo.sequence_exists_setup;

    declare @result bit = $(SchemaName).sequence_exists(N'dbo.__sstr_seq_tbl');
    exec Assert.Equals @result, 0;

    exec dbo.sequence_exists_teardown;
end
go

-- 11. Returns 0 for a missing schema.
create or alter procedure sstr.sequence_exists_should_return_0_for_missing_schema
as
begin
    exec dbo.sequence_exists_setup;

    declare @result bit =
        $(SchemaName).sequence_exists(N'__sstr_seq_no_schema.__sstr_seq_basic');
    exec Assert.Equals @result, 0;

    exec dbo.sequence_exists_teardown;
end
go

-- 12. Returns 0 for an invalid (four-part) name.
create or alter procedure sstr.sequence_exists_should_return_0_for_invalid_name
as
begin
    exec dbo.sequence_exists_setup;

    declare @name nvarchar(1035) = db_name() + N'.dbo.__sstr_seq_basic.col';
    declare @result bit = $(SchemaName).sequence_exists(@name);
    exec Assert.Equals @result, 0;

    exec dbo.sequence_exists_teardown;
end
go
