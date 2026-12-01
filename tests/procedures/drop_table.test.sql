SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
-- =============================================
-- Tests for $(SchemaName).drop_table
-- =============================================

create or alter proc sstr.drop_table_drops
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).drop_tbl_basic_test', N'U') is not null
        drop table $(SchemaName).drop_tbl_basic_test;

    create table $(SchemaName).drop_tbl_basic_test ([Id] int not null);

    exec $(SchemaName).drop_table @spec = N'{ "name": "$(SchemaName).drop_tbl_basic_test" }';

    declare @exists bit = $(SchemaName).table_exists(N'$(SchemaName).drop_tbl_basic_test');
    exec Assert.Equals @exists, 0, 'table dropped';
end
GO

create or alter proc sstr.drop_table_missing
as
begin
    set nocount on;

    exec $(SchemaName).drop_table @spec = N'{ "name": "$(SchemaName).no_such_drop_tbl" }';

    exec Assert.Equals 1, 1, 'silent no-op';
end
GO

create or alter proc sstr.drop_table_missing_name
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).drop_table @spec = N'{}';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000, 'missing name';
end
GO

create or alter proc sstr.drop_table_protects_data
as
begin
    set nocount on;

    exec sp_executesql N'
        if object_id(N''$(SchemaName).drop_tbl_data_test'', N''U'') is not null
            drop table $(SchemaName).drop_tbl_data_test;

        create table $(SchemaName).drop_tbl_data_test ([Id] int not null);
        insert into $(SchemaName).drop_tbl_data_test ([Id]) values (1);
    ';

    declare @error int = 0;
    begin try
        exec $(SchemaName).drop_table @spec = N'{ "name": "$(SchemaName).drop_tbl_data_test" }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000, 'data protected';

    declare @exists bit = $(SchemaName).table_exists(N'$(SchemaName).drop_tbl_data_test');
    exec Assert.Equals @exists, 1, 'table still exists';

    drop table $(SchemaName).drop_tbl_data_test;
end
GO

create or alter proc sstr.drop_table_drops_data
as
begin
    set nocount on;

    exec sp_executesql N'
        if object_id(N''$(SchemaName).drop_tbl_data2_test'', N''U'') is not null
            drop table $(SchemaName).drop_tbl_data2_test;

        create table $(SchemaName).drop_tbl_data2_test ([Id] int not null);
        insert into $(SchemaName).drop_tbl_data2_test ([Id]) values (1);
    ';
    
    exec $(SchemaName).drop_table @spec = N'{
        "name": "$(SchemaName).drop_tbl_data2_test",
        "dropData": true
    }';

    declare @exists bit = $(SchemaName).table_exists(N'$(SchemaName).drop_tbl_data2_test');
    exec Assert.Equals @exists, 0, 'table with data dropped';
end
GO

create or alter proc sstr.drop_table_protects_incoming_fk
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).drop_tbl_fk_child_test', N'U') is not null
        drop table $(SchemaName).drop_tbl_fk_child_test;
    if object_id(N'$(SchemaName).drop_tbl_fk_parent_test', N'U') is not null
        drop table $(SchemaName).drop_tbl_fk_parent_test;

    create table $(SchemaName).drop_tbl_fk_parent_test
    (
        [Id] int not null constraint [PK_drop_tbl_fk_parent_test] primary key
    );

    create table $(SchemaName).drop_tbl_fk_child_test
    (
        [Id] int not null,
        [ParentId] int null,
        constraint [FK_drop_tbl_fk_test] foreign key ([ParentId]) references $(SchemaName).drop_tbl_fk_parent_test([Id])
    );

    declare @error int = 0;
    begin try
        exec $(SchemaName).drop_table @spec = N'{
            "name": "$(SchemaName).drop_tbl_fk_parent_test",
            "dropFk": false
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000, 'incoming fk protected';

    declare @exists bit = $(SchemaName).table_exists(N'$(SchemaName).drop_tbl_fk_parent_test');
    exec Assert.Equals @exists, 1, 'parent table still exists';

    drop table $(SchemaName).drop_tbl_fk_child_test;
    drop table $(SchemaName).drop_tbl_fk_parent_test;
end
GO

create or alter proc sstr.drop_table_drops_incoming_fk
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).drop_tbl_fk2_child_test', N'U') is not null
        drop table $(SchemaName).drop_tbl_fk2_child_test;
    if object_id(N'$(SchemaName).drop_tbl_fk2_parent_test', N'U') is not null
        drop table $(SchemaName).drop_tbl_fk2_parent_test;

    create table $(SchemaName).drop_tbl_fk2_parent_test
    (
        [Id] int not null constraint [PK_drop_tbl_fk2_parent_test] primary key
    );

    create table $(SchemaName).drop_tbl_fk2_child_test
    (
        [Id] int not null,
        [ParentId] int null,
        constraint [FK_drop_tbl_fk2_test] foreign key ([ParentId]) references $(SchemaName).drop_tbl_fk2_parent_test([Id])
    );

    -- dropFk defaults to true
    exec $(SchemaName).drop_table @spec = N'{ "name": "$(SchemaName).drop_tbl_fk2_parent_test" }';

    declare @parent_exists bit = $(SchemaName).table_exists(N'$(SchemaName).drop_tbl_fk2_parent_test');
    declare @child_exists bit = $(SchemaName).table_exists(N'$(SchemaName).drop_tbl_fk2_child_test');
    exec Assert.Equals @parent_exists, 0, 'parent dropped';
    exec Assert.Equals @child_exists, 1, 'child survives';

    drop table $(SchemaName).drop_tbl_fk2_child_test;
end
GO

create or alter proc sstr.drop_table_self_referencing_fk
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).drop_tbl_self_test', N'U') is not null
        drop table $(SchemaName).drop_tbl_self_test;

    create table $(SchemaName).drop_tbl_self_test
    (
        [Id] int not null constraint [PK_drop_tbl_self_test] primary key,
        [ParentId] int null,
        constraint [FK_drop_tbl_self_test] foreign key ([ParentId]) references $(SchemaName).drop_tbl_self_test([Id])
    );

    exec $(SchemaName).drop_table @spec = N'{ "name": "$(SchemaName).drop_tbl_self_test" }';

    declare @exists bit = $(SchemaName).table_exists(N'$(SchemaName).drop_tbl_self_test');
    exec Assert.Equals @exists, 0, 'self-referencing table dropped';
end
GO

create or alter proc sstr.drop_table_schema_bound_view
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).drop_tbl_sb_vw', N'V') is not null
        drop view $(SchemaName).drop_tbl_sb_vw;
    if object_id(N'$(SchemaName).drop_tbl_sb_test', N'U') is not null
        drop table $(SchemaName).drop_tbl_sb_test;

    create table $(SchemaName).drop_tbl_sb_test ([Id] int not null);

    exec (N'CREATE VIEW $(SchemaName).drop_tbl_sb_vw WITH SCHEMABINDING
            AS SELECT Id FROM $(SchemaName).drop_tbl_sb_test;');

    declare @error int = 0;
    begin try
        exec $(SchemaName).drop_table @spec = N'{ "name": "$(SchemaName).drop_tbl_sb_test" }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000, 'schema-bound view blocks drop';

    declare @exists bit = $(SchemaName).table_exists(N'$(SchemaName).drop_tbl_sb_test');
    exec Assert.Equals @exists, 1, 'table still exists';

    drop view $(SchemaName).drop_tbl_sb_vw;
    drop table $(SchemaName).drop_tbl_sb_test;
end
GO

create or alter proc sstr.drop_table_logical_dependency
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).drop_tbl_log_vw', N'V') is not null
        drop view $(SchemaName).drop_tbl_log_vw;
    if object_id(N'$(SchemaName).drop_tbl_log_test', N'U') is not null
        drop table $(SchemaName).drop_tbl_log_test;

    create table $(SchemaName).drop_tbl_log_test ([Id] int not null);

    exec (N'CREATE VIEW $(SchemaName).drop_tbl_log_vw
            AS SELECT Id FROM $(SchemaName).drop_tbl_log_test;');

    declare @error int = 0;
    begin try
        exec $(SchemaName).drop_table @spec = N'{ "name": "$(SchemaName).drop_tbl_log_test" }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000, 'logical dependency blocks drop';

    declare @exists bit = $(SchemaName).table_exists(N'$(SchemaName).drop_tbl_log_test');
    exec Assert.Equals @exists, 1, 'table still exists';

    drop view $(SchemaName).drop_tbl_log_vw;
    drop table $(SchemaName).drop_tbl_log_test;
end
GO

create or alter proc sstr.drop_table_allow_logical
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).drop_tbl_log2_vw', N'V') is not null
        drop view $(SchemaName).drop_tbl_log2_vw;
    if object_id(N'$(SchemaName).drop_tbl_log2_test', N'U') is not null
        drop table $(SchemaName).drop_tbl_log2_test;

    create table $(SchemaName).drop_tbl_log2_test ([Id] int not null);

    exec (N'CREATE VIEW $(SchemaName).drop_tbl_log2_vw
            AS SELECT Id FROM $(SchemaName).drop_tbl_log2_test;');

    exec $(SchemaName).drop_table @spec = N'{
        "name": "$(SchemaName).drop_tbl_log2_test",
        "allowLogicalDependencies": true
    }';

    declare @exists bit = $(SchemaName).table_exists(N'$(SchemaName).drop_tbl_log2_test');
    exec Assert.Equals @exists, 0, 'table dropped with allowLogicalDependencies';

    -- The plain view is now invalid (referenced a dropped table); drop it.
    drop view $(SchemaName).drop_tbl_log2_vw;
end
GO

create or alter proc sstr.drop_table_dry_run
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).drop_tbl_dry_test', N'U') is not null
        drop table $(SchemaName).drop_tbl_dry_test;

    create table $(SchemaName).drop_tbl_dry_test ([Id] int not null);

    exec $(SchemaName).drop_table @spec = N'{
        "name": "$(SchemaName).drop_tbl_dry_test",
        "dryRun": true
    }';

    declare @exists bit = $(SchemaName).table_exists(N'$(SchemaName).drop_tbl_dry_test');
    exec Assert.Equals @exists, 1, 'table not dropped in dry run';

    drop table $(SchemaName).drop_tbl_dry_test;
end
GO
