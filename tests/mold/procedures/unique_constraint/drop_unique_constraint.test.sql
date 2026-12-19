-- =============================================
-- Tests for $(SchemaName).drop_unique_constraint
-- =============================================

create or alter procedure dbo.drop_unique_constraint_setup
as
begin
    if object_id('dbo.__sstr_duq_tbl2', 'U') is not null
        drop table dbo.__sstr_duq_tbl2;
    if object_id('dbo.__sstr_duq_tbl1', 'U') is not null
        drop table dbo.__sstr_duq_tbl1;

    -- Constraint names are unique PER SCHEMA, so a genuinely ambiguous name
    -- needs two schemas: dbo.UQ_duq_shared and __sstr_duq.UQ_duq_shared.
    if object_id('__sstr_duq.__sstr_duq_tbl_other', 'U') is not null
        drop table __sstr_duq.__sstr_duq_tbl_other;
    if schema_id('__sstr_duq') is null
        exec(N'create schema __sstr_duq');

    create table dbo.__sstr_duq_tbl1
    (
        Id    int          not null constraint PK___sstr_duq_tbl1 primary key,
        Code  nvarchar(50) null,
        Price int          null,
        constraint UQ___sstr_duq_tbl1_Code  unique (Code),
        constraint UQ___sstr_duq_tbl1_Price unique (Price desc)
    );

    create table dbo.__sstr_duq_tbl2
    (
        Id    int          not null,
        Code  nvarchar(50) null,
        constraint UQ_duq_shared unique (Code)
    );

    -- A plain unique index (never a candidate for drop_unique_constraint).
    create UNIQUE NONCLUSTERED index UX_duq_code on dbo.__sstr_duq_tbl2 (Code desc);

    -- The same constraint name in another schema: makes "name only" ambiguous.
    create table __sstr_duq.__sstr_duq_tbl_other
    (
        Id    int          not null,
        Code  nvarchar(50) null,
        constraint UQ_duq_shared unique (Code)
    );
end
go

create or alter procedure dbo.drop_unique_constraint_teardown
as
begin
    if object_id('__sstr_duq.__sstr_duq_tbl_other', 'U') is not null
        drop table __sstr_duq.__sstr_duq_tbl_other;
    if object_id('dbo.__sstr_duq_tbl2', 'U') is not null
        drop table dbo.__sstr_duq_tbl2;
    if object_id('dbo.__sstr_duq_tbl1', 'U') is not null
        drop table dbo.__sstr_duq_tbl1;

    if schema_id('__sstr_duq') is not null
        exec(N'drop schema __sstr_duq');
end
go

-- 1. Missing name only -> no-op.
create or alter procedure sstr.drop_unique_constraint_should_be_noop_when_name_missing
as
begin
    exec dbo.drop_unique_constraint_setup;

    exec $(SchemaName).drop_unique_constraint @spec = N'{ "name": "UQ_no_such" }';

    declare @kept bit = case when exists
    (
        select 1
        from sys.key_constraints
        where name = N'UQ___sstr_duq_tbl1_Code'
    ) then 1 else 0 end;
    exec Assert.Equals @kept, 1;

    exec dbo.drop_unique_constraint_teardown;
end
go

-- 2. Missing table (with name) -> no-op.
create or alter procedure sstr.drop_unique_constraint_should_be_noop_when_table_missing
as
begin
    exec dbo.drop_unique_constraint_setup;

    exec $(SchemaName).drop_unique_constraint @spec = N'{
        "name": "UQ___sstr_duq_tbl1_Code",
        "table": "dbo.__sstr_duq_no_such_table"
    }';

    declare @kept bit = case when exists
    (
        select 1
        from sys.key_constraints
        where name = N'UQ___sstr_duq_tbl1_Code'
    ) then 1 else 0 end;
    exec Assert.Equals @kept, 1;

    exec dbo.drop_unique_constraint_teardown;
end
go

-- 3. Invalid sort order -> error.
create or alter procedure dbo.drop_unique_constraint_invalid_sort_internal
as
begin
    exec $(SchemaName).drop_unique_constraint @spec = N'{
        "table": "dbo.__sstr_duq_tbl1",
        "definition": [ { "name": "Price", "sort": "bogus" } ]
    }';
end
go

create or alter procedure sstr.drop_unique_constraint_should_error_for_invalid_sort
as
begin
    exec dbo.drop_unique_constraint_setup;

    exec Assert.Raises 'dbo.drop_unique_constraint_invalid_sort_internal', 50000;

    declare @kept bit = case when exists
    (
        select 1
        from sys.key_constraints
        where name = N'UQ___sstr_duq_tbl1_Price'
    ) then 1 else 0 end;
    exec Assert.Equals @kept, 1;

    exec dbo.drop_unique_constraint_teardown;
end
go

-- 4. Neither name nor definition -> error.
create or alter procedure dbo.drop_unique_constraint_neither_internal
as
begin
    exec $(SchemaName).drop_unique_constraint @spec = N'{}';
end
go

create or alter procedure sstr.drop_unique_constraint_should_error_when_neither_name_nor_definition
as
begin
    exec Assert.Raises 'dbo.drop_unique_constraint_neither_internal', 50000;

    declare @caught bit = 1;
    exec Assert.Equals @caught, 1;
end
go

-- 5. Both name and definition -> error.
create or alter procedure dbo.drop_unique_constraint_both_internal
as
begin
    exec $(SchemaName).drop_unique_constraint @spec = N'{
        "name": "UQ___sstr_duq_tbl1_Code",
        "table": "dbo.__sstr_duq_tbl1",
        "definition": [ "Code" ]
    }';
end
go

create or alter procedure sstr.drop_unique_constraint_should_error_when_name_and_definition
as
begin
    exec dbo.drop_unique_constraint_setup;

    exec Assert.Raises 'dbo.drop_unique_constraint_both_internal', 50000;

    declare @kept bit = case when exists
    (
        select 1
        from sys.key_constraints
        where name = N'UQ___sstr_duq_tbl1_Code'
    ) then 1 else 0 end;
    exec Assert.Equals @kept, 1;

    exec dbo.drop_unique_constraint_teardown;
end
go

-- 6. Definition without table -> error.
create or alter procedure dbo.drop_unique_constraint_no_table_internal
as
begin
    exec $(SchemaName).drop_unique_constraint @spec = N'{ "definition": [ "Code" ] }';
end
go

create or alter procedure sstr.drop_unique_constraint_should_error_when_definition_without_table
as
begin
    exec Assert.Raises 'dbo.drop_unique_constraint_no_table_internal', 50000;

    declare @caught bit = 1;
    exec Assert.Equals @caught, 1;
end
go

-- 7. Name only + multiple matches -> error.
create or alter procedure dbo.drop_unique_constraint_ambiguous_internal
as
begin
    exec $(SchemaName).drop_unique_constraint @spec = N'{ "name": "UQ_duq_shared" }';
end
go

create or alter procedure sstr.drop_unique_constraint_should_error_when_name_only_is_ambiguous
as
begin
    -- The setup provides dbo.UQ_duq_shared and __sstr_duq.UQ_duq_shared.
    exec dbo.drop_unique_constraint_setup;

    exec Assert.Raises 'dbo.drop_unique_constraint_ambiguous_internal', 50000;

    declare @still_there bit = case when exists
    (
        select 1
        from       sys.key_constraints kc
          inner join sys.tables         t on t.object_id = kc.parent_object_id
        where kc.name = N'UQ_duq_shared'
          and t.name = N'__sstr_duq_tbl2'
    ) then 1 else 0 end;
    exec Assert.Equals @still_there, 1;

    exec dbo.drop_unique_constraint_teardown;
end
go

-- 8. Definition matching more than one unique constraint -> error.
create or alter procedure dbo.drop_unique_constraint_ambiguous_definition_internal
as
begin
    exec $(SchemaName).drop_unique_constraint @spec = N'{
        "table": "dbo.__sstr_duq_tbl1",
        "definition": [ "Code" ]
    }';
end
go

create or alter procedure sstr.drop_unique_constraint_should_error_when_definition_is_ambiguous
as
begin
    exec dbo.drop_unique_constraint_setup;

    alter table dbo.__sstr_duq_tbl1 add constraint UQ___sstr_duq_tbl1_Code2 unique (Code);

    exec Assert.Raises 'dbo.drop_unique_constraint_ambiguous_definition_internal', 50000;

    declare @count int =
    (
        select count(*)
        from sys.key_constraints kc
        inner join sys.tables         t on t.object_id = kc.parent_object_id
        where kc.name in (N'UQ___sstr_duq_tbl1_Code', N'UQ___sstr_duq_tbl1_Code2')
          and t.name = N'__sstr_duq_tbl1'
    );
    exec Assert.Equals @count, 2;

    exec dbo.drop_unique_constraint_teardown;
end
go

-- 9. Drops by name + table.
create or alter procedure sstr.drop_unique_constraint_should_drop_by_name_and_table
as
begin
    exec dbo.drop_unique_constraint_setup;

    exec $(SchemaName).drop_unique_constraint @spec = N'{
        "name": "UQ___sstr_duq_tbl1_Code",
        "table": "dbo.__sstr_duq_tbl1"
    }';

    declare @gone bit = case when exists
    (
        select 1
        from sys.key_constraints
        where name = N'UQ___sstr_duq_tbl1_Code'
    ) then 1 else 0 end;
    exec Assert.Equals @gone, 0;

    declare @kept bit = case when exists
    (
        select 1
        from sys.key_constraints
        where name = N'UQ___sstr_duq_tbl1_Price'
    ) then 1 else 0 end;
    exec Assert.Equals @kept, 1;

    exec dbo.drop_unique_constraint_teardown;
end
go

-- 10. Drops by name only when the name is unique.
create or alter procedure sstr.drop_unique_constraint_should_drop_by_name_only_when_unique
as
begin
    exec dbo.drop_unique_constraint_setup;

    exec $(SchemaName).drop_unique_constraint @spec = N'{ "name": "UQ___sstr_duq_tbl1_Price" }';

    declare @gone bit = case when exists
    (
        select 1
        from sys.key_constraints
        where name = N'UQ___sstr_duq_tbl1_Price'
    ) then 1 else 0 end;
    exec Assert.Equals @gone, 0;

    exec dbo.drop_unique_constraint_teardown;
end
go

-- 11. Name + table disambiguates a shared name.
create or alter procedure sstr.drop_unique_constraint_should_disambiguate_with_table
as
begin
    -- The setup provides dbo.UQ_duq_shared and __sstr_duq.UQ_duq_shared.
    exec dbo.drop_unique_constraint_setup;

    exec $(SchemaName).drop_unique_constraint @spec = N'{
        "name": "UQ_duq_shared",
        "table": "dbo.__sstr_duq_tbl2"
    }';

    declare @dropped bit = case when exists
    (
        select 1
        from       sys.key_constraints kc
          inner join sys.tables         t on t.object_id = kc.parent_object_id
        where kc.name = N'UQ_duq_shared'
          and t.name = N'__sstr_duq_tbl2'
    ) then 1 else 0 end;
    exec Assert.Equals @dropped, 0;

    -- The same-named constraint in the other schema is untouched.
    declare @kept bit = case when exists
    (
        select 1
        from       sys.key_constraints kc
          inner join sys.tables         t on t.object_id = kc.parent_object_id
          inner join sys.schemas        s on s.schema_id = t.schema_id
        where kc.name = N'UQ_duq_shared'
          and s.name = N'__sstr_duq'
          and t.name = N'__sstr_duq_tbl_other'
    ) then 1 else 0 end;
    exec Assert.Equals @kept, 1;

    exec dbo.drop_unique_constraint_teardown;
end
go

-- 12. Name + table when the constraint is missing -> silent no-op.
create or alter procedure sstr.drop_unique_constraint_should_be_noop_when_constraint_missing
as
begin
    exec dbo.drop_unique_constraint_setup;

    exec $(SchemaName).drop_unique_constraint @spec = N'{
        "name": "UQ_no_such",
        "table": "dbo.__sstr_duq_tbl1"
    }';

    declare @kept bit = case when exists
    (
        select 1
        from sys.key_constraints
        where name = N'UQ___sstr_duq_tbl1_Code'
    ) then 1 else 0 end;
    exec Assert.Equals @kept, 1;

    exec dbo.drop_unique_constraint_teardown;
end
go

-- 13. Drops by table + definition (ascending).
create or alter procedure sstr.drop_unique_constraint_should_drop_by_definition_asc
as
begin
    exec dbo.drop_unique_constraint_setup;

    exec $(SchemaName).drop_unique_constraint @spec = N'{
        "table": "dbo.__sstr_duq_tbl1",
        "definition": [ "Code" ]
    }';

    declare @gone bit = case when exists
    (
        select 1
        from sys.key_constraints
        where name = N'UQ___sstr_duq_tbl1_Code'
    ) then 1 else 0 end;
    exec Assert.Equals @gone, 0;

    declare @kept bit = case when exists
    (
        select 1
        from sys.key_constraints
        where name = N'UQ___sstr_duq_tbl1_Price'
    ) then 1 else 0 end;
    exec Assert.Equals @kept, 1;

    exec dbo.drop_unique_constraint_teardown;
end
go

-- 14. Drops by definition with a descending key column.
create or alter procedure sstr.drop_unique_constraint_should_drop_by_definition_desc
as
begin
    exec dbo.drop_unique_constraint_setup;

    exec $(SchemaName).drop_unique_constraint @spec = N'{
        "table": "dbo.__sstr_duq_tbl1",
        "definition": [ { "name": "Price", "sort": "desc" } ]
    }';

    declare @gone bit = case when exists
    (
        select 1
        from sys.key_constraints
        where name = N'UQ___sstr_duq_tbl1_Price'
    ) then 1 else 0 end;
    exec Assert.Equals @gone, 0;

    exec dbo.drop_unique_constraint_teardown;
end
go

-- 15. Definition with the wrong direction -> silent no-op.
create or alter procedure sstr.drop_unique_constraint_should_be_noop_when_direction_differs
as
begin
    exec dbo.drop_unique_constraint_setup;

    exec $(SchemaName).drop_unique_constraint @spec = N'{
        "table": "dbo.__sstr_duq_tbl1",
        "definition": [ { "name": "Price", "sort": "asc" } ]
    }';

    declare @kept bit = case when exists
    (
        select 1
        from sys.key_constraints
        where name = N'UQ___sstr_duq_tbl1_Price'
    ) then 1 else 0 end;
    exec Assert.Equals @kept, 1;

    exec dbo.drop_unique_constraint_teardown;
end
go

-- 16. Definition that matches nothing -> silent no-op.
create or alter procedure sstr.drop_unique_constraint_should_be_noop_when_definition_does_not_match
as
begin
    exec dbo.drop_unique_constraint_setup;

    exec $(SchemaName).drop_unique_constraint @spec = N'{
        "table": "dbo.__sstr_duq_tbl1",
        "definition": [ "NoSuchColumn" ]
    }';

    declare @kept bit = case when exists
    (
        select 1
        from sys.key_constraints
        where name in (N'UQ___sstr_duq_tbl1_Code', N'UQ___sstr_duq_tbl1_Price')
    ) then 1 else 0 end;
    exec Assert.Equals @kept, 1;

    exec dbo.drop_unique_constraint_teardown;
end
go

-- 17. Definition + missing table -> silent no-op.
create or alter procedure sstr.drop_unique_constraint_should_be_noop_when_definition_table_missing
as
begin
    exec dbo.drop_unique_constraint_setup;

    exec $(SchemaName).drop_unique_constraint @spec = N'{
        "table": "dbo.__sstr_duq_no_such_table",
        "definition": [ "Code" ]
    }';

    declare @kept bit = case when exists
    (
        select 1
        from sys.key_constraints
        where name = N'UQ___sstr_duq_tbl1_Code'
    ) then 1 else 0 end;
    exec Assert.Equals @kept, 1;

    exec dbo.drop_unique_constraint_teardown;
end
go

-- 18. A plain unique INDEX with a matching definition is NOT dropped.
create or alter procedure sstr.drop_unique_constraint_should_not_drop_plain_unique_index
as
begin
    exec dbo.drop_unique_constraint_setup;

    exec $(SchemaName).drop_unique_constraint @spec = N'{
        "table": "dbo.__sstr_duq_tbl2",
        "definition": [ { "name": "Code", "sort": "desc" } ]
    }';

    declare @still_there bit = case when exists
    (
        select 1
        from       sys.indexes i
          inner join sys.tables  t on t.object_id = i.object_id
        where i.name = N'UX_duq_code'
          and t.name = N'__sstr_duq_tbl2'
          and i.type = 2
    ) then 1 else 0 end;
    exec Assert.Equals @still_there, 1;

    declare @uq_untouched bit = case when exists
    (
        select 1
        from       sys.key_constraints kc
          inner join sys.tables         t on t.object_id = kc.parent_object_id
        where kc.name = N'UQ_duq_shared'
          and t.name = N'__sstr_duq_tbl2'
    ) then 1 else 0 end;
    exec Assert.Equals @uq_untouched, 1;

    exec dbo.drop_unique_constraint_teardown;
end
go

-- 19. Dropping twice is idempotent (second call is a no-op).
create or alter procedure sstr.drop_unique_constraint_should_be_idempotent
as
begin
    exec dbo.drop_unique_constraint_setup;

    exec $(SchemaName).drop_unique_constraint @spec = N'{
        "name": "UQ___sstr_duq_tbl1_Code",
        "table": "dbo.__sstr_duq_tbl1"
    }';

    exec $(SchemaName).drop_unique_constraint @spec = N'{
        "name": "UQ___sstr_duq_tbl1_Code",
        "table": "dbo.__sstr_duq_tbl1"
    }';

    declare @gone bit = case when exists
    (
        select 1
        from sys.key_constraints
        where name = N'UQ___sstr_duq_tbl1_Code'
    ) then 1 else 0 end;
    exec Assert.Equals @gone, 0;

    exec dbo.drop_unique_constraint_teardown;
end
go

-- 20. Dry run does not drop.
create or alter procedure sstr.drop_unique_constraint_should_dry_run_without_dropping
as
begin
    exec dbo.drop_unique_constraint_setup;

    exec $(SchemaName).drop_unique_constraint @spec = N'{
        "name": "UQ___sstr_duq_tbl1_Code",
        "table": "dbo.__sstr_duq_tbl1",
        "dryRun": true
    }';

    declare @still_there bit = case when exists
    (
        select 1
        from sys.key_constraints
        where name = N'UQ___sstr_duq_tbl1_Code'
    ) then 1 else 0 end;
    exec Assert.Equals @still_there, 1;

    exec dbo.drop_unique_constraint_teardown;
end
go
