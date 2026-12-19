-- =============================================
-- Tests for $(SchemaName).type_exists
-- =============================================

create or alter procedure dbo.type_exists_setup
as
begin
    if object_id('dbo.__sstr_te_tbl', 'U') is not null
        drop table dbo.__sstr_te_tbl;

    drop type if exists dbo.__sstr_te_alias;
    drop type if exists dbo.__sstr_te_table_type;

    if schema_id('__sstr_te_schema') is not null
    begin
        drop type if exists __sstr_te_schema.__sstr_te_custom;

        exec(N'drop schema __sstr_te_schema');
    end;

    exec(N'create schema __sstr_te_schema');

    create type dbo.__sstr_te_alias
        from int not null;

    create type __sstr_te_schema.__sstr_te_custom
        from int not null;

    create type dbo.__sstr_te_table_type as table
    (
        Id int not null
    );

    create table dbo.__sstr_te_tbl
    (
        Id int not null
    );
end
go

create or alter procedure dbo.type_exists_teardown
as
begin
    if object_id('dbo.__sstr_te_tbl', 'U') is not null
        drop table dbo.__sstr_te_tbl;

    drop type if exists dbo.__sstr_te_alias;
    drop type if exists dbo.__sstr_te_table_type;

    -- Types must be dropped before their schema can be dropped.
    if schema_id('__sstr_te_schema') is not null
    begin
        drop type if exists __sstr_te_schema.__sstr_te_custom;

        exec(N'drop schema __sstr_te_schema');
    end;
end
go

-- 1. Returns 1 for an existing alias type by its unqualified name.
create or alter procedure sstr.type_exists_should_return_1_for_unqualified_alias
as
begin
    exec dbo.type_exists_setup;

    declare @result bit = $(SchemaName).type_exists(N'__sstr_te_alias');
    exec Assert.Equals @result, 1;

    exec dbo.type_exists_teardown;
end
go

-- 2. Returns 1 for a schema-qualified alias type name.
create or alter procedure sstr.type_exists_should_return_1_for_schema_qualified_alias
as
begin
    exec dbo.type_exists_setup;

    declare @result bit = $(SchemaName).type_exists(N'dbo.__sstr_te_alias');
    exec Assert.Equals @result, 1;

    exec dbo.type_exists_teardown;
end
go

-- 3. Returns 1 for a db.schema.type name.
create or alter procedure sstr.type_exists_should_return_1_for_db_qualified_alias
as
begin
    exec dbo.type_exists_setup;

    declare @current_db sysname = db_name();
    declare @name nvarchar(1035) = @current_db + N'.dbo.__sstr_te_alias';

    declare @result bit = $(SchemaName).type_exists(@name);
    exec Assert.Equals @result, 1;

    exec dbo.type_exists_teardown;
end
go

-- 4. Returns 1 for a bracket-quoted name.
create or alter procedure sstr.type_exists_should_return_1_for_bracket_quoted_alias
as
begin
    exec dbo.type_exists_setup;

    declare @result bit =
        $(SchemaName).type_exists(N'[__sstr_te_schema].[__sstr_te_custom]');
    exec Assert.Equals @result, 1;

    exec dbo.type_exists_teardown;
end
go

-- 5. Returns 1 for a table type.
create or alter procedure sstr.type_exists_should_return_1_for_table_type
as
begin
    exec dbo.type_exists_setup;

    declare @result bit = $(SchemaName).type_exists(N'dbo.__sstr_te_table_type');
    exec Assert.Equals @result, 1;

    exec dbo.type_exists_teardown;
end
go

-- 6. Returns 0 for a missing type.
create or alter procedure sstr.type_exists_should_return_0_for_missing_type
as
begin
    exec dbo.type_exists_setup;

    declare @result bit = $(SchemaName).type_exists(N'dbo.__sstr_te_no_such');
    exec Assert.Equals @result, 0;

    exec dbo.type_exists_teardown;
end
go

-- 7. Returns 0 for an empty name.
create or alter procedure sstr.type_exists_should_return_0_for_empty_name
as
begin
    exec dbo.type_exists_setup;

    declare @name $(SchemaName).object_name = N'';
    declare @result bit = $(SchemaName).type_exists(@name);
    exec Assert.Equals @result, 0;

    exec dbo.type_exists_teardown;
end
go

-- 8. Returns 0 for a null name.
create or alter procedure sstr.type_exists_should_return_0_for_null_name
as
begin
    exec dbo.type_exists_setup;

    declare @name $(SchemaName).object_name;
    declare @result bit = $(SchemaName).type_exists(@name);
    exec Assert.Equals @result, 0;

    exec dbo.type_exists_teardown;
end
go

-- 9. Returns 0 for a whitespace-only name.
create or alter procedure sstr.type_exists_should_return_0_for_whitespace_name
as
begin
    exec dbo.type_exists_setup;

    declare @name $(SchemaName).object_name = N'   ';
    declare @result bit = $(SchemaName).type_exists(@name);
    exec Assert.Equals @result, 0;

    exec dbo.type_exists_teardown;
end
go

-- 10. Returns 0 for a temp name (#); types cannot be temporary.
create or alter procedure sstr.type_exists_should_return_0_for_temp_name
as
begin
    exec dbo.type_exists_setup;

    declare @result bit = $(SchemaName).type_exists(N'#__sstr_te_alias');
    exec Assert.Equals @result, 0;

    exec dbo.type_exists_teardown;
end
go

-- 11. Returns 0 for a cross-database name.
create or alter procedure sstr.type_exists_should_return_0_for_cross_database_name
as
begin
    exec dbo.type_exists_setup;

    declare @result bit = $(SchemaName).type_exists(N'tempdb.dbo.__sstr_te_alias');
    exec Assert.Equals @result, 0;

    exec dbo.type_exists_teardown;
end
go

-- 12. A table with the same name does not satisfy the predicate.
create or alter procedure sstr.type_exists_should_return_0_for_table_with_same_name
as
begin
    exec dbo.type_exists_setup;

    declare @result bit = $(SchemaName).type_exists(N'dbo.__sstr_te_tbl');
    exec Assert.Equals @result, 0;

    exec dbo.type_exists_teardown;
end
go

-- 13. Returns 0 for a system type such as int.
create or alter procedure sstr.type_exists_should_return_0_for_system_type
as
begin
    exec dbo.type_exists_setup;

    declare @result bit = $(SchemaName).type_exists(N'int');
    exec Assert.Equals @result, 0;

    exec dbo.type_exists_teardown;
end
go

-- 14. Returns 0 for a missing schema.
create or alter procedure sstr.type_exists_should_return_0_for_missing_schema
as
begin
    exec dbo.type_exists_setup;

    declare @result bit =
        $(SchemaName).type_exists(N'__sstr_te_no_schema.__sstr_te_alias');
    exec Assert.Equals @result, 0;

    exec dbo.type_exists_teardown;
end
go

-- 15. Returns 0 for an invalid (four-part) name.
create or alter procedure sstr.type_exists_should_return_0_for_invalid_name
as
begin
    exec dbo.type_exists_setup;

    declare @name nvarchar(1035) = db_name() + N'.dbo.__sstr_te_alias.col';
    declare @result bit = $(SchemaName).type_exists(@name);
    exec Assert.Equals @result, 0;

    exec dbo.type_exists_teardown;
end
go
