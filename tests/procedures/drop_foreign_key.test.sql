SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

create or alter proc dbo.drop_foreign_key_setup
as
begin
    if object_id(N'$(SchemaName).drop_fk_child_test', N'U') is not null
        drop table $(SchemaName).drop_fk_child_test;
    if object_id(N'$(SchemaName).drop_fk_parent_test', N'U') is not null
        drop table $(SchemaName).drop_fk_parent_test;

    create table $(SchemaName).drop_fk_parent_test
    (
        [Id] int not null constraint [PK_drop_fk_parent_test] primary key
    );

    create table $(SchemaName).drop_fk_child_test
    (
        [Id] int not null,
        [ParentId] int null,
        constraint [FK_drop_fk_test] foreign key ([ParentId]) references $(SchemaName).drop_fk_parent_test([Id])
    );
end
GO

create or alter proc dbo.drop_foreign_key_teardown
as
begin
    if object_id(N'$(SchemaName).drop_fk_child_test', N'U') is not null
        drop table $(SchemaName).drop_fk_child_test;
    if object_id(N'$(SchemaName).drop_fk_parent_test', N'U') is not null
        drop table $(SchemaName).drop_fk_parent_test;
end
GO

create or alter proc sstr.drop_foreign_key_by_name
as
begin
    exec dbo.drop_foreign_key_setup;

    exec $(SchemaName).drop_foreign_key @spec = N'{
        "name": "FK_drop_fk_test"
    }';

    declare @count int;
    select @count = count(*) from sys.foreign_keys where name = N'FK_drop_fk_test';
    exec Assert.Equals @count, 0, 'fk dropped by name';

    exec dbo.drop_foreign_key_teardown;
end
GO

create or alter proc sstr.drop_foreign_key_by_column_child
as
begin
    exec dbo.drop_foreign_key_setup;

    exec $(SchemaName).drop_foreign_key @spec = N'{
        "column": "$(SchemaName).drop_fk_child_test.ParentId"
    }';

    declare @count int;
    select @count = count(*) from sys.foreign_keys where parent_object_id = object_id(N'$(SchemaName).drop_fk_child_test');
    exec Assert.Equals @count, 0, 'child-side fk dropped';

    exec dbo.drop_foreign_key_teardown;
end
GO

create or alter proc sstr.drop_foreign_key_by_column_parent
as
begin
    exec dbo.drop_foreign_key_setup;

    exec $(SchemaName).drop_foreign_key @spec = N'{
        "column": "$(SchemaName).drop_fk_parent_test.Id"
    }';

    declare @count int;
    select @count = count(*) from sys.foreign_keys where parent_object_id = object_id(N'$(SchemaName).drop_fk_child_test');
    exec Assert.Equals @count, 0, 'parent-side fk dropped';

    exec dbo.drop_foreign_key_teardown;
end
GO

create or alter proc sstr.drop_foreign_key_missing
as
begin
    set nocount on;

    exec $(SchemaName).drop_foreign_key @spec = N'{
        "name": "FK_no_such_fk_xyz"
    }';

    declare @count int;
    select @count = count(*) from sys.foreign_keys where name = N'FK_no_such_fk_xyz';
    exec Assert.Equals @count, 0, 'silent no-op';
end
GO

create or alter proc sstr.drop_foreign_key_missing_column
as
begin
    set nocount on;

    exec $(SchemaName).drop_foreign_key @spec = N'{
        "column": "$(SchemaName).no_such_drop_fk_table.NoSuchCol"
    }';

    exec Assert.Equals 1, 1, 'silent no-op';
end
GO

create or alter proc sstr.drop_foreign_key_composite_subset
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).drop_fk_comp_child_test', N'U') is not null
        drop table $(SchemaName).drop_fk_comp_child_test;
    if object_id(N'$(SchemaName).drop_fk_comp_parent_test', N'U') is not null
        drop table $(SchemaName).drop_fk_comp_parent_test;

    create table $(SchemaName).drop_fk_comp_parent_test
    (
        [A] int not null,
        [B] int not null,
        constraint [PK_drop_fk_comp_parent_test] primary key ([A], [B])
    );

    create table $(SchemaName).drop_fk_comp_child_test
    (
        [Id] int not null,
        [PA] int null,
        [PB] int null,
        constraint [FK_drop_fk_comp_test] foreign key ([PA], [PB]) references $(SchemaName).drop_fk_comp_parent_test([A], [B])
    );

    declare @error int = 0;
    begin try
        exec $(SchemaName).drop_foreign_key @spec = N'{
            "column": "$(SchemaName).drop_fk_comp_child_test.PA"
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000, 'composite subset raises';

    drop table $(SchemaName).drop_fk_comp_child_test;
    drop table $(SchemaName).drop_fk_comp_parent_test;
end
GO

create or alter proc sstr.drop_foreign_key_composite_full
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).drop_fk_comp2_child_test', N'U') is not null
        drop table $(SchemaName).drop_fk_comp2_child_test;
    if object_id(N'$(SchemaName).drop_fk_comp2_parent_test', N'U') is not null
        drop table $(SchemaName).drop_fk_comp2_parent_test;

    create table $(SchemaName).drop_fk_comp2_parent_test
    (
        [A] int not null,
        [B] int not null,
        constraint [PK_drop_fk_comp2_parent_test] primary key ([A], [B])
    );

    create table $(SchemaName).drop_fk_comp2_child_test
    (
        [Id] int not null,
        [PA] int null,
        [PB] int null,
        constraint [FK_drop_fk_comp2_test] foreign key ([PA], [PB]) references $(SchemaName).drop_fk_comp2_parent_test([A], [B])
    );

    exec $(SchemaName).drop_foreign_key @spec = N'{
        "column": "$(SchemaName).drop_fk_comp2_child_test(PA,PB)"
    }';

    declare @count int;
    select @count = count(*) from sys.foreign_keys where parent_object_id = object_id(N'$(SchemaName).drop_fk_comp2_child_test');
    exec Assert.Equals @count, 0, 'composite fk dropped';

    drop table $(SchemaName).drop_fk_comp2_child_test;
    drop table $(SchemaName).drop_fk_comp2_parent_test;
end
GO

create or alter proc sstr.drop_foreign_key_name_column_match
as
begin
    exec dbo.drop_foreign_key_setup;

    exec $(SchemaName).drop_foreign_key @spec = N'{
        "name": "FK_drop_fk_test",
        "column": "$(SchemaName).drop_fk_child_test.ParentId"
    }';

    declare @count int;
    select @count = count(*) from sys.foreign_keys where name = N'FK_drop_fk_test';
    exec Assert.Equals @count, 0, 'matching name and column drops fk';

    exec dbo.drop_foreign_key_teardown;
end
GO

create or alter proc sstr.drop_foreign_key_name_column_mismatch
as
begin
    exec dbo.drop_foreign_key_setup;

    declare @error int = 0;
    begin try
        exec $(SchemaName).drop_foreign_key @spec = N'{
            "name": "FK_WrongName",
            "column": "$(SchemaName).drop_fk_child_test.ParentId"
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000, 'mismatch raises';

    exec dbo.drop_foreign_key_teardown;
end
GO

create or alter proc sstr.drop_foreign_key_dry_run
as
begin
    exec dbo.drop_foreign_key_setup;

    exec $(SchemaName).drop_foreign_key @spec = N'{
        "name": "FK_drop_fk_test",
        "dryRun": true
    }';

    declare @count int;
    select @count = count(*) from sys.foreign_keys where name = N'FK_drop_fk_test';
    exec Assert.Equals @count, 1, 'fk not dropped in dry run';

    exec dbo.drop_foreign_key_teardown;
end
GO

create or alter proc sstr.drop_foreign_key_missing_both
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).drop_foreign_key @spec = N'{}';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000, 'name or column required';
end
GO
