-- =============================================
-- Tests for $(SchemaName).drop_check_constraint
-- =============================================

create or alter procedure dbo.drop_check_constraint_setup
as
begin
    if object_id('dbo.__sstr_dck_tbl2', 'U') is not null
        drop table dbo.__sstr_dck_tbl2;
    if object_id('dbo.__sstr_dck_tbl1', 'U') is not null
        drop table dbo.__sstr_dck_tbl1;

    -- Constraint names are unique PER SCHEMA, so a genuinely ambiguous name
    -- needs two schemas: dbo.CK_dck_shared and __sstr_dck.CK_dck_shared.
    if object_id('__sstr_dck.__sstr_dck_tbl_other', 'U') is not null
        drop table __sstr_dck.__sstr_dck_tbl_other;
    if schema_id('__sstr_dck') is null
        exec(N'create schema __sstr_dck');

    create table dbo.__sstr_dck_tbl1
    (
        Id    int not null constraint PK___sstr_dck_tbl1 primary key,
        Price int null,
        Qty   int null,
        constraint CK___sstr_dck_tbl1_Price check ([Price] > 0),
        constraint CK___sstr_dck_tbl1_Qty   check ([Qty]   >= 0)
    );

    -- The same expression as dbo.__sstr_dck_tbl1's Price check, on another
    -- table: a "definition" match on one table must not touch it.
    create table dbo.__sstr_dck_tbl2
    (
        Id    int not null,
        Price int null,
        Qty   int null,
        constraint CK_dck_shared check ([Price] > 0)
    );

    -- The same constraint name in another schema: makes "name only" ambiguous.
    create table __sstr_dck.__sstr_dck_tbl_other
    (
        Id  int not null,
        Qty int null,
        constraint CK_dck_shared check ([Qty] >= 0)
    );
end
go

create or alter procedure dbo.drop_check_constraint_teardown
as
begin
    if object_id('__sstr_dck.__sstr_dck_tbl_other', 'U') is not null
        drop table __sstr_dck.__sstr_dck_tbl_other;
    if object_id('dbo.__sstr_dck_tbl2', 'U') is not null
        drop table dbo.__sstr_dck_tbl2;
    if object_id('dbo.__sstr_dck_tbl1', 'U') is not null
        drop table dbo.__sstr_dck_tbl1;

    if schema_id('__sstr_dck') is not null
        exec(N'drop schema __sstr_dck');
end
go

-- 1. Drops by name + table.
create or alter procedure sstr.drop_check_constraint_should_drop_by_name_and_table
as
begin
    exec dbo.drop_check_constraint_setup;

    exec $(SchemaName).drop_check_constraint @spec = N'{
        "name": "CK___sstr_dck_tbl1_Price",
        "table": "dbo.__sstr_dck_tbl1"
    }';

    declare @gone bit = case when exists
    (
        select 1
        from sys.check_constraints
        where name = N'CK___sstr_dck_tbl1_Price'
    ) then 1 else 0 end;
    exec Assert.Equals @gone, 0;

    declare @kept bit = case when exists
    (
        select 1
        from sys.check_constraints
        where name = N'CK___sstr_dck_tbl1_Qty'
    ) then 1 else 0 end;
    exec Assert.Equals @kept, 1;

    exec dbo.drop_check_constraint_teardown;
end
go

-- 2. Drops by table + definition (normalized comparison).
create or alter procedure sstr.drop_check_constraint_should_drop_by_definition
as
begin
    exec dbo.drop_check_constraint_setup;

    exec $(SchemaName).drop_check_constraint @spec = N'{
        "table": "dbo.__sstr_dck_tbl1",
        "definition": "[price] > 0"
    }';

    declare @gone bit = case when exists
    (
        select 1
        from sys.check_constraints
        where name = N'CK___sstr_dck_tbl1_Price'
    ) then 1 else 0 end;
    exec Assert.Equals @gone, 0;

    declare @kept bit = case when exists
    (
        select 1
        from sys.check_constraints
        where name = N'CK___sstr_dck_tbl1_Qty'
    ) then 1 else 0 end;
    exec Assert.Equals @kept, 1;

    -- The same expression on another table is untouched.
    declare @other bit = case when exists
    (
        select 1
        from sys.check_constraints
        where name = N'CK_dck_shared'
    ) then 1 else 0 end;
    exec Assert.Equals @other, 1;

    exec dbo.drop_check_constraint_teardown;
end
go

-- 3. Drops by name only when the name is unique.
create or alter procedure sstr.drop_check_constraint_should_drop_by_name_only_when_unique
as
begin
    exec dbo.drop_check_constraint_setup;

    exec $(SchemaName).drop_check_constraint @spec = N'{ "name": "CK___sstr_dck_tbl1_Qty" }';

    declare @gone bit = case when exists
    (
        select 1
        from sys.check_constraints
        where name = N'CK___sstr_dck_tbl1_Qty'
    ) then 1 else 0 end;
    exec Assert.Equals @gone, 0;

    exec dbo.drop_check_constraint_teardown;
end
go

-- 4. Missing name only -> no-op.
create or alter procedure sstr.drop_check_constraint_should_be_noop_when_name_missing
as
begin
    exec dbo.drop_check_constraint_setup;

    exec $(SchemaName).drop_check_constraint @spec = N'{ "name": "CK_no_such" }';

    declare @kept bit = case when exists
    (
        select 1
        from sys.check_constraints
        where name = N'CK___sstr_dck_tbl1_Price'
    ) then 1 else 0 end;
    exec Assert.Equals @kept, 1;

    exec dbo.drop_check_constraint_teardown;
end
go

-- 5. Missing table (with name) -> no-op.
create or alter procedure sstr.drop_check_constraint_should_be_noop_when_table_missing
as
begin
    exec dbo.drop_check_constraint_setup;

    exec $(SchemaName).drop_check_constraint @spec = N'{
        "name": "CK___sstr_dck_tbl1_Price",
        "table": "dbo.__sstr_dck_no_such_table"
    }';

    declare @kept bit = case when exists
    (
        select 1
        from sys.check_constraints
        where name = N'CK___sstr_dck_tbl1_Price'
    ) then 1 else 0 end;
    exec Assert.Equals @kept, 1;

    exec dbo.drop_check_constraint_teardown;
end
go

-- 6. Definition + missing table -> silent no-op.
create or alter procedure sstr.drop_check_constraint_should_be_noop_when_definition_table_missing
as
begin
    exec dbo.drop_check_constraint_setup;

    exec $(SchemaName).drop_check_constraint @spec = N'{
        "table": "dbo.__sstr_dck_no_such_table",
        "definition": "[price] > 0"
    }';

    declare @kept bit = case when exists
    (
        select 1
        from sys.check_constraints
        where name = N'CK___sstr_dck_tbl1_Price'
    ) then 1 else 0 end;
    exec Assert.Equals @kept, 1;

    exec dbo.drop_check_constraint_teardown;
end
go

-- 7. Definition that matches nothing -> silent no-op.
create or alter procedure sstr.drop_check_constraint_should_be_noop_when_definition_does_not_match
as
begin
    exec dbo.drop_check_constraint_setup;

    exec $(SchemaName).drop_check_constraint @spec = N'{
        "table": "dbo.__sstr_dck_tbl1",
        "definition": "[qty] > 100"
    }';

    declare @kept bit = case when exists
    (
        select 1
        from sys.check_constraints
        where name in (N'CK___sstr_dck_tbl1_Price', N'CK___sstr_dck_tbl1_Qty')
    ) then 1 else 0 end;
    exec Assert.Equals @kept, 1;

    exec dbo.drop_check_constraint_teardown;
end
go

-- 8. Dry run does not drop.
create or alter procedure sstr.drop_check_constraint_should_dry_run_without_dropping
as
begin
    exec dbo.drop_check_constraint_setup;

    exec $(SchemaName).drop_check_constraint @spec = N'{
        "name": "CK___sstr_dck_tbl1_Price",
        "table": "dbo.__sstr_dck_tbl1",
        "dryRun": true
    }';

    declare @still_there bit = case when exists
    (
        select 1
        from sys.check_constraints
        where name = N'CK___sstr_dck_tbl1_Price'
    ) then 1 else 0 end;
    exec Assert.Equals @still_there, 1;

    exec dbo.drop_check_constraint_teardown;
end
go

-- 9. Both name and definition -> error.
create or alter procedure dbo.drop_check_constraint_both_internal
as
begin
    exec $(SchemaName).drop_check_constraint @spec = N'{
        "name": "CK___sstr_dck_tbl1_Price",
        "table": "dbo.__sstr_dck_tbl1",
        "definition": "[price] > 0"
    }';
end
go

create or alter procedure sstr.drop_check_constraint_should_error_when_name_and_definition
as
begin
    exec dbo.drop_check_constraint_setup;

    exec Assert.Raises 'dbo.drop_check_constraint_both_internal', 50000;

    declare @kept bit = case when exists
    (
        select 1
        from sys.check_constraints
        where name = N'CK___sstr_dck_tbl1_Price'
    ) then 1 else 0 end;
    exec Assert.Equals @kept, 1;

    exec dbo.drop_check_constraint_teardown;
end
go

-- 10. Definition without table -> error.
create or alter procedure dbo.drop_check_constraint_no_table_internal
as
begin
    exec $(SchemaName).drop_check_constraint @spec = N'{ "definition": "[price] > 0" }';
end
go

create or alter procedure sstr.drop_check_constraint_should_error_when_definition_without_table
as
begin
    exec Assert.Raises 'dbo.drop_check_constraint_no_table_internal', 50000;

    declare @caught bit = 1;
    exec Assert.Equals @caught, 1;
end
go

-- 11. Neither name nor definition -> error.
create or alter procedure dbo.drop_check_constraint_neither_internal
as
begin
    exec $(SchemaName).drop_check_constraint @spec = N'{ "table": "dbo.__sstr_dck_tbl1" }';
end
go

create or alter procedure sstr.drop_check_constraint_should_error_when_neither_name_nor_definition
as
begin
    exec Assert.Raises 'dbo.drop_check_constraint_neither_internal', 50000;

    declare @caught bit = 1;
    exec Assert.Equals @caught, 1;
end
go

-- 12. Empty definition is treated as absent -> "neither" error.
create or alter procedure dbo.drop_check_constraint_empty_definition_internal
as
begin
    exec $(SchemaName).drop_check_constraint @spec = N'{
        "table": "dbo.__sstr_dck_tbl1",
        "definition": ""
    }';
end
go

create or alter procedure sstr.drop_check_constraint_should_error_when_definition_is_empty
as
begin
    exec Assert.Raises 'dbo.drop_check_constraint_empty_definition_internal', 50000;

    declare @caught bit = 1;
    exec Assert.Equals @caught, 1;
end
go

-- 13. A non-string definition yields null -> "neither" error.
create or alter procedure dbo.drop_check_constraint_non_string_definition_internal
as
begin
    exec $(SchemaName).drop_check_constraint @spec = N'{
        "table": "dbo.__sstr_dck_tbl1",
        "definition": [ "price" ]
    }';
end
go

create or alter procedure sstr.drop_check_constraint_should_error_when_definition_is_not_a_string
as
begin
    exec Assert.Raises 'dbo.drop_check_constraint_non_string_definition_internal', 50000;

    declare @caught bit = 1;
    exec Assert.Equals @caught, 1;
end
go

-- 14. Invalid JSON -> error.
create or alter procedure dbo.drop_check_constraint_invalid_json_internal
as
begin
    exec $(SchemaName).drop_check_constraint @spec = N'{ not json';
end
go

create or alter procedure sstr.drop_check_constraint_should_error_when_json_is_invalid
as
begin
    exec Assert.Raises 'dbo.drop_check_constraint_invalid_json_internal', 50000;

    declare @caught bit = 1;
    exec Assert.Equals @caught, 1;
end
go

-- 15. Name only + multiple matches -> error.
create or alter procedure dbo.drop_check_constraint_ambiguous_name_internal
as
begin
    exec $(SchemaName).drop_check_constraint @spec = N'{ "name": "CK_dck_shared" }';
end
go

create or alter procedure sstr.drop_check_constraint_should_error_when_name_only_is_ambiguous
as
begin
    -- The setup provides dbo.CK_dck_shared and __sstr_dck.CK_dck_shared.
    exec dbo.drop_check_constraint_setup;

    exec Assert.Raises 'dbo.drop_check_constraint_ambiguous_name_internal', 50000;

    declare @count int =
    (
        select count(*)
        from sys.check_constraints
        where name = N'CK_dck_shared'
    );
    exec Assert.Equals @count, 2;

    exec dbo.drop_check_constraint_teardown;
end
go

-- 16. Definition matching more than one check constraint -> error.
create or alter procedure dbo.drop_check_constraint_ambiguous_definition_internal
as
begin
    exec $(SchemaName).drop_check_constraint @spec = N'{
        "table": "dbo.__sstr_dck_tbl1",
        "definition": "[price] > 0"
    }';
end
go

create or alter procedure sstr.drop_check_constraint_should_error_when_definition_is_ambiguous
as
begin
    exec dbo.drop_check_constraint_setup;

    -- Two constraints with the same normalized definition on one table.
    alter table dbo.__sstr_dck_tbl1 add constraint CK___sstr_dck_tbl1_Price2 check ([Price] > 0);

    exec Assert.Raises 'dbo.drop_check_constraint_ambiguous_definition_internal', 50000;

    declare @count int =
    (
        select count(*)
        from sys.check_constraints
        where name in (N'CK___sstr_dck_tbl1_Price', N'CK___sstr_dck_tbl1_Price2')
    );
    exec Assert.Equals @count, 2;

    exec dbo.drop_check_constraint_teardown;
end
go

-- 17. Name + table disambiguates a shared name.
create or alter procedure sstr.drop_check_constraint_should_disambiguate_with_table
as
begin
    -- The setup provides dbo.CK_dck_shared and __sstr_dck.CK_dck_shared.
    exec dbo.drop_check_constraint_setup;

    exec $(SchemaName).drop_check_constraint @spec = N'{
        "name": "CK_dck_shared",
        "table": "dbo.__sstr_dck_tbl2"
    }';

    declare @dropped bit = case when exists
    (
        select 1
        from       sys.check_constraints cc
          inner join sys.tables            t on t.object_id = cc.parent_object_id
        where cc.name = N'CK_dck_shared'
          and t.name = N'__sstr_dck_tbl2'
    ) then 1 else 0 end;
    exec Assert.Equals @dropped, 0;

    -- The same-named constraint in the other schema is untouched.
    declare @kept bit = case when exists
    (
        select 1
        from       sys.check_constraints cc
          inner join sys.tables            t on t.object_id = cc.parent_object_id
          inner join sys.schemas           s on s.schema_id = t.schema_id
        where cc.name = N'CK_dck_shared'
          and s.name = N'__sstr_dck'
          and t.name = N'__sstr_dck_tbl_other'
    ) then 1 else 0 end;
    exec Assert.Equals @kept, 1;

    exec dbo.drop_check_constraint_teardown;
end
go

-- 18. Dropping twice is idempotent (second call is a no-op).
create or alter procedure sstr.drop_check_constraint_should_be_idempotent
as
begin
    exec dbo.drop_check_constraint_setup;

    exec $(SchemaName).drop_check_constraint @spec = N'{
        "name": "CK___sstr_dck_tbl1_Price",
        "table": "dbo.__sstr_dck_tbl1"
    }';

    exec $(SchemaName).drop_check_constraint @spec = N'{
        "name": "CK___sstr_dck_tbl1_Price",
        "table": "dbo.__sstr_dck_tbl1"
    }';

    declare @gone bit = case when exists
    (
        select 1
        from sys.check_constraints
        where name = N'CK___sstr_dck_tbl1_Price'
    ) then 1 else 0 end;
    exec Assert.Equals @gone, 0;

    exec dbo.drop_check_constraint_teardown;
end
go
