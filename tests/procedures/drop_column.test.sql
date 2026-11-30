SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

create or alter proc sstr.drop_column_drops
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).drop_col_basic_test', N'U') is not null
        drop table $(SchemaName).drop_col_basic_test;

    create table $(SchemaName).drop_col_basic_test
    (
        [Id] int not null,
        [OldPrice] int null
    );

    exec $(SchemaName).drop_column @spec = N'{
        "name": "$(SchemaName).drop_col_basic_test.OldPrice"
    }';

    declare @exists bit = $(SchemaName).column_exists(N'$(SchemaName).drop_col_basic_test.OldPrice');

    exec Assert.Equals @exists, 0, 'column dropped';

    drop table $(SchemaName).drop_col_basic_test;
end
GO

create or alter proc sstr.drop_column_missing_column
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).drop_col_missing_test', N'U') is not null
        drop table $(SchemaName).drop_col_missing_test;

    create table $(SchemaName).drop_col_missing_test ([Id] int not null);

    exec $(SchemaName).drop_column @spec = N'{
        "name": "$(SchemaName).drop_col_missing_test.NoSuchColumn"
    }';

    declare @table_exists bit = $(SchemaName).table_exists(N'$(SchemaName).drop_col_missing_test');

    exec Assert.Equals @table_exists, 1, 'table untouched';

    drop table $(SchemaName).drop_col_missing_test;
end
GO

create or alter proc sstr.drop_column_missing_table
as
begin
    set nocount on;

    exec $(SchemaName).drop_column @spec = N'{
        "name": "$(SchemaName).no_such_drop_col_table.Col"
    }';

    declare @exists bit = $(SchemaName).table_exists(N'$(SchemaName).no_such_drop_col_table');

    exec Assert.Equals @exists, 0, 'table not created';
end
GO

create or alter proc sstr.drop_column_drops_default
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).drop_col_default_test', N'U') is not null
        drop table $(SchemaName).drop_col_default_test;

    create table $(SchemaName).drop_col_default_test
    (
        [Id] int not null,
        [WithDefault] int not null constraint [DF_drop_col_default_test_WithDefault] default (0)
    );

    exec $(SchemaName).drop_column @spec = N'{
        "name": "$(SchemaName).drop_col_default_test.WithDefault"
    }';

    declare @exists bit = $(SchemaName).column_exists(N'$(SchemaName).drop_col_default_test.WithDefault');

    exec Assert.Equals @exists, 0, 'column with default dropped';

    drop table $(SchemaName).drop_col_default_test;
end
GO

create or alter proc sstr.drop_column_protects_data
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).drop_col_data_test', N'U') is not null
        drop table $(SchemaName).drop_col_data_test;

    create table $(SchemaName).drop_col_data_test
    (
        [Id] int not null,
        [WithData] int null
    );

    insert into $(SchemaName).drop_col_data_test ([Id], [WithData]) values (1, 42);

    declare @error int = 0;

    begin try
        exec $(SchemaName).drop_column @spec = N'{
            "name": "$(SchemaName).drop_col_data_test.WithData"
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000, 'data protected';

    declare @exists bit = $(SchemaName).column_exists(N'$(SchemaName).drop_col_data_test.WithData');

    exec Assert.Equals @exists, 1, 'column still exists';

    drop table $(SchemaName).drop_col_data_test;
end
GO

create or alter proc sstr.drop_column_drops_data
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).drop_col_data2_test', N'U') is not null
        drop table $(SchemaName).drop_col_data2_test;

    create table $(SchemaName).drop_col_data2_test
    (
        [Id] int not null,
        [WithData] int null
    );

    insert into $(SchemaName).drop_col_data2_test ([Id], [WithData]) values (1, 42);

    exec $(SchemaName).drop_column @spec = N'{
        "name": "$(SchemaName).drop_col_data2_test.WithData",
        "dropData": true
    }';

    declare @exists bit = $(SchemaName).column_exists(N'$(SchemaName).drop_col_data2_test.WithData');

    exec Assert.Equals @exists, 0, 'column with data dropped';

    drop table $(SchemaName).drop_col_data2_test;
end
GO

create or alter proc sstr.drop_column_protects_fk
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).drop_col_fk_child_test', N'U') is not null
        drop table $(SchemaName).drop_col_fk_child_test;
    if object_id(N'$(SchemaName).drop_col_fk_parent_test', N'U') is not null
        drop table $(SchemaName).drop_col_fk_parent_test;

    create table $(SchemaName).drop_col_fk_parent_test
    (
        [Id] int not null constraint [PK_drop_col_fk_parent_test] primary key
    );

    create table $(SchemaName).drop_col_fk_child_test
    (
        [Id] int not null,
        [ParentId] int null,
        constraint [FK_drop_col_fk_child_test] foreign key ([ParentId]) references $(SchemaName).drop_col_fk_parent_test([Id])
    );

    declare @error int = 0;

    begin try
        exec $(SchemaName).drop_column @spec = N'{
            "name": "$(SchemaName).drop_col_fk_child_test.ParentId",
            "dropFk": false
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000, 'fk protected';

    declare @exists bit = $(SchemaName).column_exists(N'$(SchemaName).drop_col_fk_child_test.ParentId');

    exec Assert.Equals @exists, 1, 'column still exists';

    drop table $(SchemaName).drop_col_fk_child_test;
    drop table $(SchemaName).drop_col_fk_parent_test;
end
GO

create or alter proc sstr.drop_column_drops_fk
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).drop_col_fk2_child_test', N'U') is not null
        drop table $(SchemaName).drop_col_fk2_child_test;
    if object_id(N'$(SchemaName).drop_col_fk2_parent_test', N'U') is not null
        drop table $(SchemaName).drop_col_fk2_parent_test;

    create table $(SchemaName).drop_col_fk2_parent_test
    (
        [Id] int not null constraint [PK_drop_col_fk2_parent_test] primary key
    );

    create table $(SchemaName).drop_col_fk2_child_test
    (
        [Id] int not null,
        [ParentId] int null,
        constraint [FK_drop_col_fk2_child_test] foreign key ([ParentId]) references $(SchemaName).drop_col_fk2_parent_test([Id])
    );

    exec $(SchemaName).drop_column @spec = N'{
        "name": "$(SchemaName).drop_col_fk2_child_test.ParentId"
    }';

    declare @exists bit = $(SchemaName).column_exists(N'$(SchemaName).drop_col_fk2_child_test.ParentId');

    exec Assert.Equals @exists, 0, 'column with outgoing fk dropped';

    drop table $(SchemaName).drop_col_fk2_child_test;
    drop table $(SchemaName).drop_col_fk2_parent_test;
end
GO

create or alter proc sstr.drop_column_protects_incoming_fk
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).drop_col_infk_child_test', N'U') is not null
        drop table $(SchemaName).drop_col_infk_child_test;
    if object_id(N'$(SchemaName).drop_col_infk_parent_test', N'U') is not null
        drop table $(SchemaName).drop_col_infk_parent_test;

    create table $(SchemaName).drop_col_infk_parent_test
    (
        [Id] int not null constraint [PK_drop_col_infk_parent_test] primary key
    );

    create table $(SchemaName).drop_col_infk_child_test
    (
        [Id] int not null,
        [ParentId] int null,
        constraint [FK_drop_col_infk_child_test] foreign key ([ParentId]) references $(SchemaName).drop_col_infk_parent_test([Id])
    );

    declare @error int = 0;

    begin try
        exec $(SchemaName).drop_column @spec = N'{
            "name": "$(SchemaName).drop_col_infk_parent_test.Id",
            "dropFk": false
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000, 'incoming fk protected';

    drop table $(SchemaName).drop_col_infk_child_test;
    drop table $(SchemaName).drop_col_infk_parent_test;
end
GO

create or alter proc sstr.drop_column_dry_run
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).drop_col_dry_test', N'U') is not null
        drop table $(SchemaName).drop_col_dry_test;

    create table $(SchemaName).drop_col_dry_test
    (
        [Id] int not null,
        [OldPrice] int null
    );

    exec $(SchemaName).drop_column @spec = N'{
        "name": "$(SchemaName).drop_col_dry_test.OldPrice",
        "dryRun": true
    }';

    declare @exists bit = $(SchemaName).column_exists(N'$(SchemaName).drop_col_dry_test.OldPrice');

    exec Assert.Equals @exists, 1, 'column not dropped in dry run';

    drop table $(SchemaName).drop_col_dry_test;
end
GO

create or alter proc sstr.drop_column_missing_name
as
begin
    set nocount on;

    declare @error int = 0;

    begin try
        exec $(SchemaName).drop_column @spec = N'{}';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000, 'missing name';
end
GO
