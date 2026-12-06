-- =============================================
-- Tests for $(SchemaName).create_primary_key
-- =============================================

create or alter procedure dbo.create_primary_key_setup
as
begin
    if object_id('dbo.__sstr_pk_child', 'U') is not null
        drop table dbo.__sstr_pk_child;

    if object_id('dbo.__sstr_pk_tbl', 'U') is not null
        drop table dbo.__sstr_pk_tbl;

    create table dbo.__sstr_pk_tbl
    (
        Id    int          not null,
        Code  nvarchar(50) not null,
        Price int          null,
        Note  nvarchar(50) null
    );

    create table dbo.__sstr_pk_child
    (
        Id       int not null,
        ParentId int not null
    );
end
go

create or alter procedure dbo.create_primary_key_teardown
as
begin
    if object_id('dbo.__sstr_pk_child', 'U') is not null
        drop table dbo.__sstr_pk_child;

    if object_id('dbo.__sstr_pk_tbl', 'U') is not null
        drop table dbo.__sstr_pk_tbl;
end
go

-- --- internals for Assert.Raises (no-arg wrappers) ---------------------

create or alter procedure dbo.create_primary_key_missing_table_internal
as
begin
    exec $(SchemaName).create_primary_key @spec = N'{
        "table": "dbo.__sstr_no_such_table",
        "columns": [ "Id" ]
    }';
end
go

create or alter procedure dbo.create_primary_key_invalid_json_internal
as
begin
    exec $(SchemaName).create_primary_key @spec = N'{ "table": ';
end
go

create or alter procedure dbo.create_primary_key_missing_columns_internal
as
begin
    exec $(SchemaName).create_primary_key @spec = N'{
        "table": "dbo.__sstr_pk_tbl"
    }';
end
go

create or alter procedure dbo.create_primary_key_nullable_column_internal
as
begin
    exec $(SchemaName).create_primary_key @spec = N'{
        "table": "dbo.__sstr_pk_tbl",
        "columns": [ "Note" ]
    }';
end
go

create or alter procedure dbo.create_primary_key_duplicate_column_internal
as
begin
    exec $(SchemaName).create_primary_key @spec = N'{
        "table": "dbo.__sstr_pk_tbl",
        "columns": [ "Id", "Id" ]
    }';
end
go

create or alter procedure dbo.create_primary_key_invalid_sort_internal
as
begin
    exec $(SchemaName).create_primary_key @spec = N'{
        "table": "dbo.__sstr_pk_tbl",
        "columns": [ { "name": "Id", "sort": "sideways" } ]
    }';
end
go

create or alter procedure dbo.create_primary_key_clustered_mismatch_internal
as
begin
    exec $(SchemaName).create_primary_key @spec = N'{
        "table": "dbo.__sstr_pk_tbl",
        "columns": [ "Id" ],
        "clustered": true
    }';
end
go

create or alter procedure dbo.create_primary_key_fk_reference_internal
as
begin
    exec $(SchemaName).create_primary_key @spec = N'{
        "table": "dbo.__sstr_pk_tbl",
        "columns": [ "Code" ]
    }';
end
go

create or alter procedure dbo.create_primary_key_clustered_exists_internal
as
begin
    exec $(SchemaName).create_primary_key @spec = N'{
        "table": "dbo.__sstr_pk_tbl",
        "columns": [ "Id" ]
    }';
end
go

create or alter procedure dbo.create_primary_key_name_collision_internal
as
begin
    exec $(SchemaName).create_primary_key @spec = N'{
        "name": "IX_sstr_pk_collision",
        "table": "dbo.__sstr_pk_tbl",
        "columns": [ "Id" ]
    }';
end
go

-- --- tests -------------------------------------------------------------

-- 1. Creates a clustered primary key by default.
create or alter procedure sstr.create_primary_key_should_create_clustered_primary_key
as
begin
    exec dbo.create_primary_key_setup;

    exec $(SchemaName).create_primary_key @spec = N'{
        "table": "dbo.__sstr_pk_tbl",
        "columns": [ "Id" ]
    }';

    declare @type tinyint =
    (
        select i.[type]
        from sys.indexes i
        where i.object_id = object_id('dbo.__sstr_pk_tbl')
          and i.is_primary_key = 1
    );
    exec Assert.Equals @type, 1;

    declare @count int =
    (
        select count(*)
        from sys.key_constraints kc
        where kc.parent_object_id = object_id('dbo.__sstr_pk_tbl')
          and kc.[type] = 'PK'
    );
    exec Assert.Equals @count, 1;

    exec dbo.create_primary_key_teardown;
end
go

-- 2. Creates a nonclustered primary key when asked.
create or alter procedure sstr.create_primary_key_should_create_nonclustered_primary_key
as
begin
    exec dbo.create_primary_key_setup;

    exec $(SchemaName).create_primary_key @spec = N'{
        "table": "dbo.__sstr_pk_tbl",
        "columns": [ "Code" ],
        "clustered": false
    }';

    declare @type tinyint =
    (
        select i.[type]
        from sys.indexes i
        where i.object_id = object_id('dbo.__sstr_pk_tbl')
          and i.is_primary_key = 1
    );
    exec Assert.Equals @type, 2;

    declare @key_col sysname =
    (
        select c.name
        from sys.indexes i
          inner join sys.index_columns ic
              on ic.object_id = i.object_id
             and ic.index_id = i.index_id
          inner join sys.columns c
              on c.object_id = ic.object_id
             and c.column_id = ic.column_id
        where i.object_id = object_id('dbo.__sstr_pk_tbl')
          and i.is_primary_key = 1
          and ic.key_ordinal = 1
    );
    exec Assert.Equals @key_col, N'Code';

    exec dbo.create_primary_key_teardown;
end
go

-- 3. Derives the default PK_<table>_<col> name.
create or alter procedure sstr.create_primary_key_should_use_default_name
as
begin
    exec dbo.create_primary_key_setup;

    exec $(SchemaName).create_primary_key @spec = N'{
        "table": "dbo.__sstr_pk_tbl",
        "columns": [ "Id" ]
    }';

    declare @name sysname =
    (
        select kc.name
        from sys.key_constraints kc
        where kc.parent_object_id = object_id('dbo.__sstr_pk_tbl')
          and kc.[type] = 'PK'
    );
    exec Assert.Equals @name, N'PK___sstr_pk_tbl_Id';

    exec dbo.create_primary_key_teardown;
end
go

-- 4. Re-running the same spec reports NO CHANGE.
create or alter procedure sstr.create_primary_key_should_return_no_change
as
begin
    exec dbo.create_primary_key_setup;

    declare @pk_spec nvarchar(max) = N'{
        "table": "dbo.__sstr_pk_tbl",
        "columns": [ "Id" ]
    }';

    exec $(SchemaName).create_primary_key @spec = @pk_spec;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_primary_key @spec = @pk_spec;

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'NO CHANGE';
    drop table #r;

    declare @count int =
    (
        select count(*)
        from sys.key_constraints kc
        where kc.parent_object_id = object_id('dbo.__sstr_pk_tbl')
          and kc.[type] = 'PK'
    );
    exec Assert.Equals @count, 1;

    exec dbo.create_primary_key_teardown;
end
go

-- 5. A key-column change converges the primary key and keeps its name.
create or alter procedure sstr.create_primary_key_should_converge_key_columns
as
begin
    exec dbo.create_primary_key_setup;

    declare @id_spec nvarchar(max) = N'{
        "table": "dbo.__sstr_pk_tbl",
        "columns": [ "Id" ]
    }';
    exec $(SchemaName).create_primary_key @spec = @id_spec;

    declare @code_spec nvarchar(max) = N'{
        "table": "dbo.__sstr_pk_tbl",
        "columns": [ "Code" ]
    }';

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_primary_key @spec = @code_spec;

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'ALTERED';
    drop table #r;

    declare @key_col sysname =
    (
        select c.name
        from sys.indexes i
          inner join sys.index_columns ic
              on ic.object_id = i.object_id
             and ic.index_id = i.index_id
          inner join sys.columns c
              on c.object_id = ic.object_id
             and c.column_id = ic.column_id
        where i.object_id = object_id('dbo.__sstr_pk_tbl')
          and i.is_primary_key = 1
          and ic.key_ordinal = 1
    );
    exec Assert.Equals @key_col, N'Code';

    -- "name" was omitted, so the existing constraint name is preserved.
    declare @name sysname =
    (
        select kc.name
        from sys.key_constraints kc
        where kc.parent_object_id = object_id('dbo.__sstr_pk_tbl')
          and kc.[type] = 'PK'
    );
    exec Assert.Equals @name, N'PK___sstr_pk_tbl_Id';

    exec dbo.create_primary_key_teardown;
end
go

-- 6. A supplied, different name renames the primary key (ALTERED).
create or alter procedure sstr.create_primary_key_should_rename_when_name_supplied
as
begin
    exec dbo.create_primary_key_setup;

    exec $(SchemaName).create_primary_key @spec = N'{
        "name": "PK_sstr_pk_id",
        "table": "dbo.__sstr_pk_tbl",
        "columns": [ "Id" ]
    }';

    declare @rename_spec nvarchar(max) = N'{
        "name": "PK_sstr_pk_id_v2",
        "table": "dbo.__sstr_pk_tbl",
        "columns": [ "Id" ]
    }';

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_primary_key @spec = @rename_spec;

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'ALTERED';
    drop table #r;

    declare @name sysname =
    (
        select kc.name
        from sys.key_constraints kc
        where kc.parent_object_id = object_id('dbo.__sstr_pk_tbl')
          and kc.[type] = 'PK'
    );
    exec Assert.Equals @name, N'PK_sstr_pk_id_v2';

    declare @old_count int =
    (
        select count(*)
        from sys.key_constraints kc
        where kc.parent_object_id = object_id('dbo.__sstr_pk_tbl')
          and kc.name = N'PK_sstr_pk_id'
    );
    exec Assert.Equals @old_count, 0;

    exec dbo.create_primary_key_teardown;
end
go

-- 7. dryRun previews the create and the converge SQL without executing.
create or alter procedure sstr.create_primary_key_should_preview_dry_run
as
begin
    exec dbo.create_primary_key_setup;

    create table #r (status nvarchar(20), detail nvarchar(max));

    declare @create_spec nvarchar(max) = N'{
        "table": "dbo.__sstr_pk_tbl",
        "columns": [ "Id" ],
        "dryRun": true
    }';
    insert #r exec $(SchemaName).create_primary_key @spec = @create_spec;

    declare @status nvarchar(20) = (select status from #r);
    declare @detail nvarchar(max) = (select detail from #r);
    exec Assert.Equals @status, N'DRY RUN';

    declare @pos int = charindex(N'add constraint', @detail);
    exec Assert.IsGT @pos, 0;

    declare @count int =
    (
        select count(*)
        from sys.key_constraints kc
        where kc.parent_object_id = object_id('dbo.__sstr_pk_tbl')
          and kc.[type] = 'PK'
    );
    exec Assert.Equals @count, 0;

    -- Create the real primary key, then preview a converge.
    exec $(SchemaName).create_primary_key @spec = N'{
        "name": "PK_sstr_pk_id",
        "table": "dbo.__sstr_pk_tbl",
        "columns": [ "Id" ]
    }';

    delete #r;

    declare @converge_spec nvarchar(max) = N'{
        "table": "dbo.__sstr_pk_tbl",
        "columns": [ "Code" ],
        "dryRun": true
    }';
    insert #r exec $(SchemaName).create_primary_key @spec = @converge_spec;

    select @status = status, @detail = detail from #r;
    exec Assert.Equals @status, N'DRY RUN';

    set @pos = charindex(N'drop constraint', @detail);
    exec Assert.IsGT @pos, 0;

    declare @key_col sysname =
    (
        select c.name
        from sys.indexes i
          inner join sys.index_columns ic
              on ic.object_id = i.object_id
             and ic.index_id = i.index_id
          inner join sys.columns c
              on c.object_id = ic.object_id
             and c.column_id = ic.column_id
        where i.object_id = object_id('dbo.__sstr_pk_tbl')
          and i.is_primary_key = 1
          and ic.key_ordinal = 1
    );
    exec Assert.Equals @key_col, N'Id';

    declare @pk_count int =
    (
        select count(*)
        from sys.key_constraints kc
        where kc.parent_object_id = object_id('dbo.__sstr_pk_tbl')
          and kc.[type] = 'PK'
    );
    exec Assert.Equals @pk_count, 1;

    drop table #r;

    exec dbo.create_primary_key_teardown;
end
go

-- 8. Missing table raises 50001.
create or alter procedure sstr.create_primary_key_should_error_for_missing_table
as
begin
    exec Assert.Raises 'dbo.create_primary_key_missing_table_internal', 50001;
end
go

-- 9. Invalid JSON raises 50000.
create or alter procedure sstr.create_primary_key_should_error_for_invalid_json
as
begin
    exec Assert.Raises 'dbo.create_primary_key_invalid_json_internal', 50000;
end
go

-- 10. Missing "columns" raises 50000.
create or alter procedure sstr.create_primary_key_should_error_for_missing_columns
as
begin
    exec dbo.create_primary_key_setup;
    exec Assert.Raises 'dbo.create_primary_key_missing_columns_internal', 50000;
    exec dbo.create_primary_key_teardown;
end
go

-- 11. A nullable key column raises 50000.
create or alter procedure sstr.create_primary_key_should_error_for_nullable_key_column
as
begin
    exec dbo.create_primary_key_setup;
    exec Assert.Raises 'dbo.create_primary_key_nullable_column_internal', 50000;
    exec dbo.create_primary_key_teardown;
end
go

-- 12. A duplicate key column raises 50000.
create or alter procedure sstr.create_primary_key_should_error_for_duplicate_column
as
begin
    exec dbo.create_primary_key_setup;
    exec Assert.Raises 'dbo.create_primary_key_duplicate_column_internal', 50000;
    exec dbo.create_primary_key_teardown;
end
go

-- 13. An invalid sort order raises 50000.
create or alter procedure sstr.create_primary_key_should_error_for_invalid_sort
as
begin
    exec dbo.create_primary_key_setup;
    exec Assert.Raises 'dbo.create_primary_key_invalid_sort_internal', 50000;
    exec dbo.create_primary_key_teardown;
end
go

-- 14. A clustered <-> nonclustered change raises 50010.
create or alter procedure sstr.create_primary_key_should_error_for_clustered_mismatch
as
begin
    exec dbo.create_primary_key_setup;

    exec $(SchemaName).create_primary_key @spec = N'{
        "name": "PK_sstr_pk_nc",
        "table": "dbo.__sstr_pk_tbl",
        "columns": [ "Id" ],
        "clustered": false
    }';

    exec Assert.Raises 'dbo.create_primary_key_clustered_mismatch_internal', 50010;

    declare @type tinyint =
    (
        select i.[type]
        from sys.indexes i
        where i.object_id = object_id('dbo.__sstr_pk_tbl')
          and i.is_primary_key = 1
    );
    exec Assert.Equals @type, 2;

    exec dbo.create_primary_key_teardown;
end
go

-- 15. A foreign key referencing the primary key raises 50010 on converge.
create or alter procedure sstr.create_primary_key_should_error_for_fk_reference
as
begin
    exec dbo.create_primary_key_setup;

    exec $(SchemaName).create_primary_key @spec = N'{
        "name": "PK_sstr_pk_fk",
        "table": "dbo.__sstr_pk_tbl",
        "columns": [ "Id" ]
    }';

    alter table dbo.__sstr_pk_child
        add constraint FK_sstr_pk_child_parent
        foreign key (ParentId) references dbo.__sstr_pk_tbl (Id);

    exec Assert.Raises 'dbo.create_primary_key_fk_reference_internal', 50010;

    declare @key_col sysname =
    (
        select c.name
        from sys.indexes i
          inner join sys.index_columns ic
              on ic.object_id = i.object_id
             and ic.index_id = i.index_id
          inner join sys.columns c
              on c.object_id = ic.object_id
             and c.column_id = ic.column_id
        where i.object_id = object_id('dbo.__sstr_pk_tbl')
          and i.is_primary_key = 1
          and ic.key_ordinal = 1
    );
    exec Assert.Equals @key_col, N'Id';

    exec dbo.create_primary_key_teardown;
end
go

-- 16. Clustered PK requested while a clustered index exists raises 50011.
create or alter procedure sstr.create_primary_key_should_error_for_existing_clustered_index
as
begin
    exec dbo.create_primary_key_setup;

    create clustered index CIX_sstr_pk_id on dbo.__sstr_pk_tbl (Id);

    exec Assert.Raises 'dbo.create_primary_key_clustered_exists_internal', 50011;

    declare @count int =
    (
        select count(*)
        from sys.key_constraints kc
        where kc.parent_object_id = object_id('dbo.__sstr_pk_tbl')
          and kc.[type] = 'PK'
    );
    exec Assert.Equals @count, 0;

    exec dbo.create_primary_key_teardown;
end
go

-- 17. A name collision with an existing index raises 50010.
create or alter procedure sstr.create_primary_key_should_error_for_name_collision
as
begin
    exec dbo.create_primary_key_setup;

    create index IX_sstr_pk_collision on dbo.__sstr_pk_tbl (Id);

    exec Assert.Raises 'dbo.create_primary_key_name_collision_internal', 50010;

    exec dbo.create_primary_key_teardown;
end
go

-- 18. Idempotent: several runs leave exactly one primary key.
create or alter procedure sstr.create_primary_key_should_be_idempotent
as
begin
    exec dbo.create_primary_key_setup;

    declare @pk_spec nvarchar(max) = N'{
        "table": "dbo.__sstr_pk_tbl",
        "columns": [ "Id" ]
    }';

    exec $(SchemaName).create_primary_key @spec = @pk_spec;
    exec $(SchemaName).create_primary_key @spec = @pk_spec;
    exec $(SchemaName).create_primary_key @spec = @pk_spec;

    declare @count int =
    (
        select count(*)
        from sys.key_constraints kc
        where kc.parent_object_id = object_id('dbo.__sstr_pk_tbl')
          and kc.[type] = 'PK'
    );
    exec Assert.Equals @count, 1;

    declare @idx_count int =
    (
        select count(*)
        from sys.indexes i
        where i.object_id = object_id('dbo.__sstr_pk_tbl')
          and i.is_primary_key = 1
    );
    exec Assert.Equals @idx_count, 1;

    exec dbo.create_primary_key_teardown;
end
go
