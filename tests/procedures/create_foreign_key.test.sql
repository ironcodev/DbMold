SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

create or alter proc dbo.create_foreign_key_setup
as
begin
    if object_id(N'$(SchemaName).create_fk_child_test', N'U') is not null
        drop table $(SchemaName).create_fk_child_test;

    if object_id(N'$(SchemaName).create_fk_parent_test', N'U') is not null
        drop table $(SchemaName).create_fk_parent_test;

    create table $(SchemaName).create_fk_parent_test
    (
        [Id] int not null constraint [PK_create_fk_parent_test] primary key
    );

    create table $(SchemaName).create_fk_child_test
    (
        [Id] int not null,
        [ParentId] int null
    );
end
GO

create or alter proc dbo.create_foreign_key_teardown
as
begin
    if object_id(N'$(SchemaName).create_fk_child_test', N'U') is not null
        drop table $(SchemaName).create_fk_child_test;

    if object_id(N'$(SchemaName).create_fk_parent_test', N'U') is not null
        drop table $(SchemaName).create_fk_parent_test;
end
GO

create or alter proc sstr.create_foreign_key_creates
as
begin
    exec dbo.create_foreign_key_setup;

    exec $(SchemaName).create_foreign_key @spec = N'{
        "child": "$(SchemaName).create_fk_child_test.ParentId",
        "parent": "$(SchemaName).create_fk_parent_test.Id"
    }';

    declare @exists bit = $(SchemaName).foreign_key_exists(
        N'$(SchemaName).create_fk_child_test.ParentId',
        N'$(SchemaName).create_fk_parent_test.Id');

    exec Assert.Equals @exists, 1, 'foreign key created';

    exec dbo.create_foreign_key_teardown;
end
GO

create or alter proc sstr.create_foreign_key_idempotent
as
begin
    exec dbo.create_foreign_key_setup;

    exec $(SchemaName).create_foreign_key @spec = N'{
        "child": "$(SchemaName).create_fk_child_test.ParentId",
        "parent": "$(SchemaName).create_fk_parent_test.Id"
    }';

    exec $(SchemaName).create_foreign_key @spec = N'{
        "child": "$(SchemaName).create_fk_child_test.ParentId",
        "parent": "$(SchemaName).create_fk_parent_test.Id"
    }';

    declare @count int;

    select @count = count(*)
    from sys.foreign_keys
    where parent_object_id = object_id(N'$(SchemaName).create_fk_child_test');

    exec Assert.Equals @count, 1, 'exactly one foreign key';

    exec dbo.create_foreign_key_teardown;
end
GO

create or alter proc sstr.create_foreign_key_custom_name
as
begin
    exec dbo.create_foreign_key_setup;

    exec $(SchemaName).create_foreign_key @spec = N'{
        "name": "FK_Custom",
        "child": "$(SchemaName).create_fk_child_test.ParentId",
        "parent": "$(SchemaName).create_fk_parent_test.Id"
    }';

    declare @name sysname;

    select @name = [name]
    from sys.foreign_keys
    where parent_object_id = object_id(N'$(SchemaName).create_fk_child_test');

    exec Assert.Equals @name, N'FK_Custom', 'custom constraint name';

    exec dbo.create_foreign_key_teardown;
end
GO

create or alter proc sstr.create_foreign_key_converge_rule
as
begin
    exec dbo.create_foreign_key_setup;

    exec $(SchemaName).create_foreign_key @spec = N'{
        "child": "$(SchemaName).create_fk_child_test.ParentId",
        "parent": "$(SchemaName).create_fk_parent_test.Id",
        "deleteRule": "cascade"
    }';

    exec $(SchemaName).create_foreign_key @spec = N'{
        "child": "$(SchemaName).create_fk_child_test.ParentId",
        "parent": "$(SchemaName).create_fk_parent_test.Id",
        "deleteRule": "noaction"
    }';

    declare @rule nvarchar(60);

    select @rule = delete_referential_action_desc
    from sys.foreign_keys
    where parent_object_id = object_id(N'$(SchemaName).create_fk_child_test');

    exec Assert.Equals @rule, N'NO_ACTION', 'delete rule converged';

    exec dbo.create_foreign_key_teardown;
end
GO

create or alter proc sstr.create_foreign_key_dry_run
as
begin
    exec dbo.create_foreign_key_setup;

    exec $(SchemaName).create_foreign_key @spec = N'{
        "child": "$(SchemaName).create_fk_child_test.ParentId",
        "parent": "$(SchemaName).create_fk_parent_test.Id",
        "dryRun": true
    }';

    declare @exists bit = $(SchemaName).foreign_key_exists(
        N'$(SchemaName).create_fk_child_test.ParentId',
        N'$(SchemaName).create_fk_parent_test.Id');

    exec Assert.Equals @exists, 0, 'foreign key not created in dry run';

    exec dbo.create_foreign_key_teardown;
end
GO

create or alter proc sstr.create_foreign_key_composite
as
begin
    if object_id(N'$(SchemaName).create_fk_comp_child_test', N'U') is not null
        drop table $(SchemaName).create_fk_comp_child_test;

    if object_id(N'$(SchemaName).create_fk_comp_parent_test', N'U') is not null
        drop table $(SchemaName).create_fk_comp_parent_test;

    create table $(SchemaName).create_fk_comp_parent_test
    (
        [A] int not null,
        [B] int not null,
        constraint [PK_create_fk_comp_parent_test] primary key ([A], [B])
    );

    create table $(SchemaName).create_fk_comp_child_test
    (
        [Id] int not null,
        [PA] int null,
        [PB] int null
    );

    exec $(SchemaName).create_foreign_key @spec = N'{
        "child": "$(SchemaName).create_fk_comp_child_test(PA,PB)",
        "parent": "$(SchemaName).create_fk_comp_parent_test(A,B)"
    }';

    declare @exists bit = $(SchemaName).foreign_key_exists(
        N'$(SchemaName).create_fk_comp_child_test(PA,PB)',
        N'$(SchemaName).create_fk_comp_parent_test(A,B)');

    exec Assert.Equals @exists, 1, 'composite foreign key created';

    drop table $(SchemaName).create_fk_comp_child_test;
    drop table $(SchemaName).create_fk_comp_parent_test;
end
GO

create or alter proc sstr.create_foreign_key_parent_not_unique
as
begin
    if object_id(N'$(SchemaName).create_fk_child_test2', N'U') is not null
        drop table $(SchemaName).create_fk_child_test2;

    if object_id(N'$(SchemaName).create_fk_parent_nonunique_test', N'U') is not null
        drop table $(SchemaName).create_fk_parent_nonunique_test;

    create table $(SchemaName).create_fk_parent_nonunique_test
    (
        [Id] int not null
    );

    create table $(SchemaName).create_fk_child_test2
    (
        [Id] int not null,
        [ParentId] int null
    );

    declare @error int = 0;

    begin try
        exec $(SchemaName).create_foreign_key @spec = N'{
            "child": "$(SchemaName).create_fk_child_test2.ParentId",
            "parent": "$(SchemaName).create_fk_parent_nonunique_test.Id"
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000, 'parent must be unique';

    drop table $(SchemaName).create_fk_child_test2;
    drop table $(SchemaName).create_fk_parent_nonunique_test;
end
GO

create or alter proc sstr.create_foreign_key_missing_child_table
as
begin
    declare @error int = 0;

    begin try
        exec $(SchemaName).create_foreign_key @spec = N'{
            "child": "$(SchemaName).no_such_fk_child.ParentId",
            "parent": "$(SchemaName).no_such_fk_parent.Id"
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50001, 'missing child table';
end
GO

create or alter proc sstr.create_foreign_key_missing_child_property
as
begin
    declare @error int = 0;

    begin try
        exec $(SchemaName).create_foreign_key @spec = N'{
            "parent": "$(SchemaName).create_fk_parent_test.Id"
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000, 'missing child property';
end
GO
