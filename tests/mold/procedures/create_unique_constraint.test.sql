-- =============================================
-- Tests for $(SchemaName).create_unique_constraint
-- =============================================

create or alter procedure dbo.create_unique_constraint_setup
as
begin
    if object_id('dbo.__sstr_cuq_tbl', 'U') is not null
        drop table dbo.__sstr_cuq_tbl;

    create table dbo.__sstr_cuq_tbl
    (
        Id        int           not null,
        Code      nvarchar(50)  null,
        Price     int           null,
        CreatedAt datetime2(0)  not null
    );

    if object_id('dbo.__sstr_cuq_pk_tbl', 'U') is not null
        drop table dbo.__sstr_cuq_pk_tbl;

    create table dbo.__sstr_cuq_pk_tbl
    (
        Id    int           not null,
        Code  nvarchar(50)  null,
        constraint __sstr_cuq_pk primary key clustered (Id)
    );

    if object_id('dbo.__sstr_cuq_ix_tbl', 'U') is not null
        drop table dbo.__sstr_cuq_ix_tbl;

    create table dbo.__sstr_cuq_ix_tbl
    (
        Id    int           not null,
        Code  nvarchar(50)  null
    );

    create nonclustered index __sstr_cuq_ix on dbo.__sstr_cuq_ix_tbl (Code);
end
go

create or alter procedure dbo.create_unique_constraint_teardown
as
begin
    if object_id('dbo.__sstr_cuq_tbl', 'U') is not null
        drop table dbo.__sstr_cuq_tbl;

    if object_id('dbo.__sstr_cuq_pk_tbl', 'U') is not null
        drop table dbo.__sstr_cuq_pk_tbl;

    if object_id('dbo.__sstr_cuq_ix_tbl', 'U') is not null
        drop table dbo.__sstr_cuq_ix_tbl;
end
go

-- 1. Creates a nonclustered unique constraint.
create or alter procedure sstr.create_unique_constraint_should_create_nonclustered
as
begin
    exec dbo.create_unique_constraint_setup;

    exec $(SchemaName).create_unique_constraint @spec = N'{
        "name": "UQ_cuq_code",
        "table": "dbo.__sstr_cuq_tbl",
        "definition": [ "Code" ]
    }';

    declare @is_uq bit =
        (select is_unique_constraint from sys.indexes
         where object_id = object_id('dbo.__sstr_cuq_tbl') and name = N'UQ_cuq_code');
    exec Assert.Equals @is_uq, 1;

    declare @idx_type tinyint =
        (select type from sys.indexes
         where object_id = object_id('dbo.__sstr_cuq_tbl') and name = N'UQ_cuq_code');
    exec Assert.Equals @idx_type, 2;

    declare @kc_count int =
        (select count(*) from sys.key_constraints
         where parent_object_id = object_id('dbo.__sstr_cuq_tbl')
           and name = N'UQ_cuq_code'
           and type = N'UQ');
    exec Assert.Equals @kc_count, 1;

    declare @is_system_named bit =
        (select is_system_named from sys.key_constraints
         where parent_object_id = object_id('dbo.__sstr_cuq_tbl')
           and name = N'UQ_cuq_code');
    exec Assert.Equals @is_system_named, 0;

    exec dbo.create_unique_constraint_teardown;
end
go

-- 2. Creates a clustered unique constraint.
create or alter procedure sstr.create_unique_constraint_should_create_clustered
as
begin
    exec dbo.create_unique_constraint_setup;

    exec $(SchemaName).create_unique_constraint @spec = N'{
        "name": "UQ_cuq_code",
        "table": "dbo.__sstr_cuq_tbl",
        "definition": [ "Code" ],
        "clustered": true
    }';

    declare @idx_type tinyint =
        (select type from sys.indexes
         where object_id = object_id('dbo.__sstr_cuq_tbl') and name = N'UQ_cuq_code');
    exec Assert.Equals @idx_type, 1;

    declare @is_uq bit =
        (select is_unique_constraint from sys.indexes
         where object_id = object_id('dbo.__sstr_cuq_tbl') and name = N'UQ_cuq_code');
    exec Assert.Equals @is_uq, 1;

    exec dbo.create_unique_constraint_teardown;
end
go

-- 3. Derives the default name when "name" is omitted.
create or alter procedure sstr.create_unique_constraint_should_default_name
as
begin
    exec dbo.create_unique_constraint_setup;

    exec $(SchemaName).create_unique_constraint @spec = N'{
        "table": "dbo.__sstr_cuq_tbl",
        "definition": [ "Code", "Price" ]
    }';

    declare @kc_count int =
        (select count(*) from sys.key_constraints
         where parent_object_id = object_id('dbo.__sstr_cuq_tbl')
           and type = N'UQ'
           and name = N'UQ___sstr_cuq_tbl_CodeXPrice');
    exec Assert.Equals @kc_count, 1;

    exec dbo.create_unique_constraint_teardown;
end
go

-- 4. Honors a descending key column.
create or alter procedure sstr.create_unique_constraint_should_honor_desc_key
as
begin
    exec dbo.create_unique_constraint_setup;

    exec $(SchemaName).create_unique_constraint @spec = N'{
        "name": "UQ_cuq_code_price",
        "table": "dbo.__sstr_cuq_tbl",
        "definition": [ "Code", {"name": "Price", "sort": "desc"} ]
    }';

    declare @desc_count int =
        (select count(*)
         from sys.index_columns ic
           inner join sys.columns c
               on c.object_id = ic.object_id
              and c.column_id = ic.column_id
         where ic.object_id = object_id('dbo.__sstr_cuq_tbl')
           and ic.index_id = 2
           and ic.is_descending_key = 1
           and c.name = N'Price');
    exec Assert.Equals @desc_count, 1;

    declare @key_count int =
        (select count(*) from sys.index_columns
         where object_id = object_id('dbo.__sstr_cuq_tbl') and index_id = 2 and key_ordinal > 0);
    exec Assert.Equals @key_count, 2;

    exec dbo.create_unique_constraint_teardown;
end
go

-- 5. Idempotent: re-running the same spec is a NO CHANGE.
create or alter procedure sstr.create_unique_constraint_should_be_idempotent
as
begin
    exec dbo.create_unique_constraint_setup;

    declare @uq_spec nvarchar(max) = N'{
        "name": "UQ_cuq_code",
        "table": "dbo.__sstr_cuq_tbl",
        "definition": [ "Code" ]
    }';

    exec $(SchemaName).create_unique_constraint @spec = @uq_spec;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_unique_constraint @spec = @uq_spec;

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'NO CHANGE';
    drop table #r;

    declare @kc_count int =
        (select count(*) from sys.key_constraints
         where parent_object_id = object_id('dbo.__sstr_cuq_tbl')
           and name = N'UQ_cuq_code');
    exec Assert.Equals @kc_count, 1;

    exec dbo.create_unique_constraint_teardown;
end
go

-- 6. A clustered/nonclustered change is refused (a re-add would decide the
--    table's clustering, so the caller must drop the constraint manually).
create or alter procedure dbo.create_unique_constraint_cluster_change_internal
as
begin
    exec dbo.create_unique_constraint_setup;

    exec $(SchemaName).create_unique_constraint @spec = N'{
        "name": "UQ_cuq_code",
        "table": "dbo.__sstr_cuq_tbl",
        "definition": [ "Code" ]
    }';

    exec $(SchemaName).create_unique_constraint @spec = N'{
        "name": "UQ_cuq_code",
        "table": "dbo.__sstr_cuq_tbl",
        "definition": [ "Code" ],
        "clustered": true
    }';
end
go

create or alter procedure sstr.create_unique_constraint_should_refuse_cluster_change
as
begin
    exec Assert.Raises 'dbo.create_unique_constraint_cluster_change_internal', 50010;

    declare @idx_type tinyint =
        (select type from sys.indexes
         where object_id = object_id('dbo.__sstr_cuq_tbl') and name = N'UQ_cuq_code');
    exec Assert.Equals @idx_type, 2;

    exec dbo.create_unique_constraint_teardown;
end
go

-- 7. Converges an existing constraint when an option changes.
create or alter procedure sstr.create_unique_constraint_should_converge_options
as
begin
    exec dbo.create_unique_constraint_setup;

    exec $(SchemaName).create_unique_constraint @spec = N'{
        "name": "UQ_cuq_code",
        "table": "dbo.__sstr_cuq_tbl",
        "definition": [ "Code" ]
    }';

    -- Prove the converge DDL carries the option before trusting the catalog.
    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_unique_constraint @spec = N'{
        "name": "UQ_cuq_code",
        "table": "dbo.__sstr_cuq_tbl",
        "definition": [ "Code" ],
        "options": { "fillfactor": 80 },
        "dryRun": true
    }';

    declare @ddl nvarchar(max) = (select detail from #r);
    declare @expected_ddl nvarchar(max)
    -- Compare line-ending-agnostically: the procedure joins the two
    -- statements with CRLF, which must not depend on how this file is saved.
    set @ddl = replace(replace(@ddl, char(13), N''), char(10), N' ');
    set @expected_ddl = N'alter table [dbo].[__sstr_cuq_tbl] drop constraint [UQ_cuq_code]; '
        + N'alter table [dbo].[__sstr_cuq_tbl] add constraint [UQ_cuq_code] unique nonclustered ([Code]) with (FILLFACTOR = 80);';

    exec Assert.MaxEquals @ddl, @expected_ddl;
        
    drop table #r;

    exec $(SchemaName).create_unique_constraint @spec = N'{
        "name": "UQ_cuq_code",
        "table": "dbo.__sstr_cuq_tbl",
        "definition": [ "Code" ],
        "options": { "fillfactor": 80 }
    }';

    declare @fillfactor tinyint =
        (select fill_factor from sys.indexes
         where object_id = object_id('dbo.__sstr_cuq_tbl') and name = N'UQ_cuq_code');
    exec Assert.Equals @fillfactor, 80;

    declare @kc_count int =
        (select count(*) from sys.key_constraints
         where parent_object_id = object_id('dbo.__sstr_cuq_tbl')
           and name = N'UQ_cuq_code');
    exec Assert.Equals @kc_count, 1;

    exec dbo.create_unique_constraint_teardown;
end
go

-- 8. "dryRun": true does not create the constraint.
create or alter procedure sstr.create_unique_constraint_should_not_create_on_dry_run
as
begin
    exec dbo.create_unique_constraint_setup;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_unique_constraint @spec = N'{
        "name": "UQ_cuq_code",
        "table": "dbo.__sstr_cuq_tbl",
        "definition": [ "Code" ],
        "dryRun": true
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'DRY RUN';

    declare @ddl nvarchar(max) = (select detail from #r);
    exec Assert.MaxEquals @ddl, N'alter table [dbo].[__sstr_cuq_tbl] add constraint [UQ_cuq_code] unique nonclustered ([Code]);';
    drop table #r;

    declare @kc_count int =
        (select count(*) from sys.key_constraints
         where parent_object_id = object_id('dbo.__sstr_cuq_tbl')
           and name = N'UQ_cuq_code');
    exec Assert.Equals @kc_count, 0;

    exec dbo.create_unique_constraint_teardown;
end
go

-- 9. Missing table -> error 50001.
create or alter procedure dbo.create_unique_constraint_missing_table_internal
as
begin
    exec $(SchemaName).create_unique_constraint @spec = N'{
        "name": "UQ_cuq_code",
        "table": "dbo.__sstr_cuq_no_such_table",
        "definition": [ "Code" ]
    }';
end
go

create or alter procedure sstr.create_unique_constraint_should_error_for_missing_table
as
begin
    exec dbo.create_unique_constraint_setup;

    exec Assert.Raises 'dbo.create_unique_constraint_missing_table_internal', 50001;

    exec dbo.create_unique_constraint_teardown;
end
go

-- 10. Empty definition -> error 50000.
create or alter procedure dbo.create_unique_constraint_empty_definition_internal
as
begin
    exec $(SchemaName).create_unique_constraint @spec = N'{
        "name": "UQ_cuq_code",
        "table": "dbo.__sstr_cuq_tbl",
        "definition": [ ]
    }';
end
go

create or alter procedure sstr.create_unique_constraint_should_error_for_empty_definition
as
begin
    exec dbo.create_unique_constraint_setup;

    exec Assert.Raises 'dbo.create_unique_constraint_empty_definition_internal', 50000;

    declare @kc_count int =
        (select count(*) from sys.key_constraints
         where parent_object_id = object_id('dbo.__sstr_cuq_tbl')
           and name = N'UQ_cuq_code');
    exec Assert.Equals @kc_count, 0;

    exec dbo.create_unique_constraint_teardown;
end
go

-- 11. Unknown column -> error 50000.
create or alter procedure dbo.create_unique_constraint_unknown_column_internal
as
begin
    exec $(SchemaName).create_unique_constraint @spec = N'{
        "name": "UQ_cuq_code",
        "table": "dbo.__sstr_cuq_tbl",
        "definition": [ "NoSuchColumn" ]
    }';
end
go

create or alter procedure sstr.create_unique_constraint_should_error_for_unknown_column
as
begin
    exec dbo.create_unique_constraint_setup;

    exec Assert.Raises 'dbo.create_unique_constraint_unknown_column_internal', 50000;

    exec dbo.create_unique_constraint_teardown;
end
go

-- 12. Invalid sort order -> error 50000.
create or alter procedure dbo.create_unique_constraint_invalid_sort_internal
as
begin
    exec $(SchemaName).create_unique_constraint @spec = N'{
        "name": "UQ_cuq_code",
        "table": "dbo.__sstr_cuq_tbl",
        "definition": [ {"name": "Code", "sort": "sideways"} ]
    }';
end
go

create or alter procedure sstr.create_unique_constraint_should_error_for_invalid_sort
as
begin
    exec dbo.create_unique_constraint_setup;

    exec Assert.Raises 'dbo.create_unique_constraint_invalid_sort_internal', 50000;

    exec dbo.create_unique_constraint_teardown;
end
go

-- 13. Duplicate column -> error 50000.
create or alter procedure dbo.create_unique_constraint_duplicate_column_internal
as
begin
    exec $(SchemaName).create_unique_constraint @spec = N'{
        "name": "UQ_cuq_code",
        "table": "dbo.__sstr_cuq_tbl",
        "definition": [ "Code", "Code" ]
    }';
end
go

create or alter procedure sstr.create_unique_constraint_should_error_for_duplicate_column
as
begin
    exec dbo.create_unique_constraint_setup;

    exec Assert.Raises 'dbo.create_unique_constraint_duplicate_column_internal', 50000;

    exec dbo.create_unique_constraint_teardown;
end
go

-- 14. Clustered constraint when the table is already clustered -> error 50011.
create or alter procedure dbo.create_unique_constraint_clustered_conflict_internal
as
begin
    exec $(SchemaName).create_unique_constraint @spec = N'{
        "name": "UQ_cuq_code",
        "table": "dbo.__sstr_cuq_pk_tbl",
        "definition": [ "Code" ],
        "clustered": true
    }';
end
go

create or alter procedure sstr.create_unique_constraint_should_error_clustered_conflict
as
begin
    exec dbo.create_unique_constraint_setup;

    exec Assert.Raises 'dbo.create_unique_constraint_clustered_conflict_internal', 50011;

    exec dbo.create_unique_constraint_teardown;
end
go

-- 15. Name already a plain index -> error 50010.
create or alter procedure dbo.create_unique_constraint_name_is_index_internal
as
begin
    exec $(SchemaName).create_unique_constraint @spec = N'{
        "name": "__sstr_cuq_ix",
        "table": "dbo.__sstr_cuq_ix_tbl",
        "definition": [ "Code" ]
    }';
end
go

create or alter procedure sstr.create_unique_constraint_should_error_name_is_index
as
begin
    exec dbo.create_unique_constraint_setup;

    exec Assert.Raises 'dbo.create_unique_constraint_name_is_index_internal', 50010;

    declare @is_uq bit =
        (select is_unique_constraint from sys.indexes
         where object_id = object_id('dbo.__sstr_cuq_ix_tbl') and name = N'__sstr_cuq_ix');
    exec Assert.Equals @is_uq, 0;

    exec dbo.create_unique_constraint_teardown;
end
go
