set ansi_nulls on;
set quoted_identifier on;
go
-- =============================================
-- Tests for $(SchemaName).truncate_table
-- =============================================

create or alter procedure dbo.truncate_table_setup
as
begin
    set nocount on;

    if object_id(N'dbo.__sstr_trunc_vw_idx', N'V') is not null
        drop view dbo.__sstr_trunc_vw_idx;
    if object_id(N'dbo.__sstr_trunc_vw_sb', N'V') is not null
        drop view dbo.__sstr_trunc_vw_sb;
    if object_id(N'dbo.__sstr_trunc_child', N'U') is not null
        drop table dbo.__sstr_trunc_child;
    if object_id(N'dbo.__sstr_trunc_parent', N'U') is not null
        drop table dbo.__sstr_trunc_parent;

    create table dbo.__sstr_trunc_parent
    (
        [Id]   int          not null constraint [PK___sstr_trunc_parent] primary key,
        [Code] nvarchar(50) null
    );

    insert into dbo.__sstr_trunc_parent ([Id], [Code])
    values (1, N'a'), (2, N'b'), (3, N'c');

    create table dbo.__sstr_trunc_child
    (
        [Id]       int not null constraint [PK___sstr_trunc_child] primary key,
        [ParentId] int null,
        constraint [FK___sstr_trunc_child_parent]
            foreign key ([ParentId]) references dbo.__sstr_trunc_parent ([Id])
    );
end
go

create or alter procedure dbo.truncate_table_teardown
as
begin
    set nocount on;

    if object_id(N'dbo.__sstr_trunc_vw_idx', N'V') is not null
        drop view dbo.__sstr_trunc_vw_idx;
    if object_id(N'dbo.__sstr_trunc_vw_sb', N'V') is not null
        drop view dbo.__sstr_trunc_vw_sb;
    if object_id(N'dbo.__sstr_trunc_child', N'U') is not null
        drop table dbo.__sstr_trunc_child;
    if object_id(N'dbo.__sstr_trunc_parent', N'U') is not null
        drop table dbo.__sstr_trunc_parent;
end
go

-- 1. Empty / missing name is a silent no-op.
create or alter procedure sstr.truncate_table_should_be_noop_when_name_missing
as
begin
    exec dbo.truncate_table_setup;

    exec $(SchemaName).truncate_table @spec = N'{}';
    exec $(SchemaName).truncate_table @spec = N'{ "name": "" }';
    exec $(SchemaName).truncate_table @spec = N'{ "name": "   " }';

    declare @rows int = (select count(*) from dbo.__sstr_trunc_parent);
    exec Assert.Equals @rows, 3, 'rows untouched';

    exec dbo.truncate_table_teardown;
end
go

-- 2. Missing table is a silent no-op.
create or alter procedure sstr.truncate_table_should_be_noop_when_table_missing
as
begin
    exec dbo.truncate_table_setup;

    exec $(SchemaName).truncate_table @spec = N'{ "name": "dbo.__sstr_trunc_no_such" }';

    declare @rows int = (select count(*) from dbo.__sstr_trunc_parent);
    exec Assert.Equals @rows, 3, 'rows untouched';

    exec dbo.truncate_table_teardown;
end
go

-- 3. Truncates rows; repeated execution is safe.
create or alter procedure sstr.truncate_table_truncates_and_is_idempotent
as
begin
    exec dbo.truncate_table_setup;

    exec $(SchemaName).truncate_table @spec = N'{ "name": "dbo.__sstr_trunc_parent" }';

    declare @rows int = (select count(*) from dbo.__sstr_trunc_parent);
    exec Assert.Equals @rows, 0, 'rows truncated';

    exec $(SchemaName).truncate_table @spec = N'{ "name": "__sstr_trunc_parent" }';

    set @rows = (select count(*) from dbo.__sstr_trunc_parent);
    exec Assert.Equals @rows, 0, 'second run is a safe no-op';

    exec dbo.truncate_table_teardown;
end
go

-- 4. Dry run leaves data intact.
create or alter procedure sstr.truncate_table_dry_run
as
begin
    exec dbo.truncate_table_setup;

    exec $(SchemaName).truncate_table @spec = N'{
        "name": "dbo.__sstr_trunc_parent",
        "dryRun": true
    }';

    declare @rows int = (select count(*) from dbo.__sstr_trunc_parent);
    exec Assert.Equals @rows, 3, 'dry run did not truncate';

    exec dbo.truncate_table_teardown;
end
go

-- 5. Incoming foreign key is dropped and re-created.
create or alter procedure sstr.truncate_table_recreates_incoming_fk
as
begin
    exec dbo.truncate_table_setup;

    exec $(SchemaName).truncate_table @spec = N'{ "name": "dbo.__sstr_trunc_parent" }';

    declare @rows int = (select count(*) from dbo.__sstr_trunc_parent);
    exec Assert.Equals @rows, 0, 'parent truncated';

    declare @fk_exists bit = case when exists
    (
        select 1
        from sys.foreign_keys
        where name = N'FK___sstr_trunc_child_parent'
    ) then 1 else 0 end;
    exec Assert.Equals @fk_exists, 1, 'incoming fk re-created';

    -- Re-running must also succeed with the FK present again.
    exec $(SchemaName).truncate_table @spec = N'{ "name": "dbo.__sstr_trunc_parent" }';

    set @rows = (select count(*) from dbo.__sstr_trunc_parent);
    exec Assert.Equals @rows, 0, 'second run truncated';

    exec dbo.truncate_table_teardown;
end
go

-- 6. Schema-bound view is dropped and re-created.
create or alter procedure sstr.truncate_table_recreates_schema_bound_view
as
begin
    exec dbo.truncate_table_setup;

    exec (N'create view dbo.__sstr_trunc_vw_sb with schemabinding
            as select [Id], [Code] from dbo.__sstr_trunc_parent;');

    exec $(SchemaName).truncate_table @spec = N'{ "name": "dbo.__sstr_trunc_parent" }';

    declare @rows int = (select count(*) from dbo.__sstr_trunc_parent);
    exec Assert.Equals @rows, 0, 'table truncated';

    declare @vw_rows int = (select count(*) from dbo.__sstr_trunc_vw_sb);
    exec Assert.Equals @vw_rows, 0, 'schema-bound view re-created';

    exec dbo.truncate_table_teardown;
end
go

-- 7. Indexed view (with its index) is dropped and re-created.
create or alter procedure sstr.truncate_table_recreates_indexed_view
as
begin
    exec dbo.truncate_table_setup;

    exec (N'create view dbo.__sstr_trunc_vw_idx with schemabinding
            as select [Id], [Code] from dbo.__sstr_trunc_parent;');
    exec (N'create unique clustered index [UX___sstr_trunc_vw_idx_Id]
            on dbo.__sstr_trunc_vw_idx ([Id]);');

    exec $(SchemaName).truncate_table @spec = N'{ "name": "dbo.__sstr_trunc_parent" }';

    declare @rows int = (select count(*) from dbo.__sstr_trunc_parent);
    exec Assert.Equals @rows, 0, 'table truncated';

    declare @idx_exists bit = case when exists
    (
        select 1
        from sys.indexes
        where name = N'UX___sstr_trunc_vw_idx_Id'
          and object_id = object_id(N'dbo.__sstr_trunc_vw_idx', N'V')
    ) then 1 else 0 end;
    exec Assert.Equals @idx_exists, 1, 'indexed view index re-created';

    declare @vw_rows int = (select count(*) from dbo.__sstr_trunc_vw_idx);
    exec Assert.Equals @vw_rows, 0, 'indexed view re-created';

    exec dbo.truncate_table_teardown;
end
go

-- 8. Invalid spec raises 50000.
create or alter procedure dbo.truncate_table_invalid_json_internal
as
begin
    exec $(SchemaName).truncate_table @spec = N'{ not json }';
end
go

create or alter procedure sstr.truncate_table_should_error_for_invalid_json
as
begin
    exec dbo.truncate_table_setup;

    exec Assert.Raises 'dbo.truncate_table_invalid_json_internal', 50000;

    declare @rows int = (select count(*) from dbo.__sstr_trunc_parent);
    exec Assert.Equals @rows, 3, 'rows untouched';

    exec dbo.truncate_table_teardown;
end
go

-- 9. Temporal tables cannot be truncated.
create or alter procedure dbo.truncate_table_temporal_internal
as
begin
    exec $(SchemaName).truncate_table @spec = N'{ "name": "dbo.__sstr_trunc_temporal" }';
end
go

create or alter procedure sstr.truncate_table_should_error_for_temporal_table
as
begin
    if object_id(N'dbo.__sstr_trunc_temporal', N'U') is not null
    begin
        alter table dbo.__sstr_trunc_temporal set (system_versioning = off);
        drop table dbo.__sstr_trunc_temporal;
    end;
    if object_id(N'dbo.__sstr_trunc_temporal_hist', N'U') is not null
        drop table dbo.__sstr_trunc_temporal_hist;

    create table dbo.__sstr_trunc_temporal
    (
        [Id]        int          not null primary key,
        [ValidFrom] datetime2    generated always as row start not null,
        [ValidTo]   datetime2    generated always as row end not null,
        period for system_time ([ValidFrom], [ValidTo])
    ) with (system_versioning = on (history_table = dbo.__sstr_trunc_temporal_hist));

    insert into dbo.__sstr_trunc_temporal ([Id]) values (1);

    exec Assert.Raises 'dbo.truncate_table_temporal_internal', 50010;

    declare @rows int = (select count(*) from dbo.__sstr_trunc_temporal);
    exec Assert.Equals @rows, 1, 'temporal table untouched';

    alter table dbo.__sstr_trunc_temporal set (system_versioning = off);
    drop table dbo.__sstr_trunc_temporal;
    drop table dbo.__sstr_trunc_temporal_hist;
end
go

-- 10. Alias delegates to the main procedure.
create or alter procedure sstr.truncate_tbl_alias
as
begin
    exec dbo.truncate_table_setup;

    exec $(SchemaName).truncate_tbl @spec = N'{ "name": "dbo.__sstr_trunc_parent" }';

    declare @rows int = (select count(*) from dbo.__sstr_trunc_parent);
    exec Assert.Equals @rows, 0, 'alias truncated';

    exec dbo.truncate_table_teardown;
end
go
