set ansi_nulls on;
set quoted_identifier on;
go

create or alter proc dbo.enable_foreign_key_setup
as
begin
    if object_id(N'sstr.enable_fk_child_test', N'U') is not null
        drop table sstr.enable_fk_child_test;
    if object_id(N'sstr.enable_fk_parent_test', N'U') is not null
        drop table sstr.enable_fk_parent_test;

    create table sstr.enable_fk_parent_test
    (
        [Id] int not null constraint [PK_enable_fk_parent_test] primary key
    );

    create table sstr.enable_fk_child_test
    (
        [Id] int not null,
        [ParentId] int null,
        constraint [FK_enable_fk_test] foreign key ([ParentId]) references sstr.enable_fk_parent_test([Id])
    );

    alter table sstr.enable_fk_child_test nocheck constraint [FK_enable_fk_test];
end
go

create or alter proc dbo.enable_foreign_key_teardown
as
begin
    if object_id(N'sstr.enable_fk_child_test', N'U') is not null
        drop table sstr.enable_fk_child_test;
    if object_id(N'sstr.enable_fk_parent_test', N'U') is not null
        drop table sstr.enable_fk_parent_test;
end
go

create or alter proc sstr.enable_foreign_key_by_name
as
begin
    exec dbo.enable_foreign_key_setup;

    exec $(SchemaName).enable_foreign_key @spec = N'{
        "name": "FK_enable_fk_test"
    }';

    declare @disabled bit;
    select @disabled = is_disabled
    from sys.foreign_keys
    where name = N'FK_enable_fk_test';
    exec Assert.Equals @disabled, 0, 'fk enabled by name';

    exec dbo.enable_foreign_key_teardown;
end
go

create or alter proc sstr.enable_foreign_key_by_column
as
begin
    exec dbo.enable_foreign_key_setup;

    exec $(SchemaName).enable_foreign_key @spec = N'{
        "name": "sstr.enable_fk_child_test.ParentId"
    }';

    declare @disabled bit;
    select @disabled = is_disabled
    from sys.foreign_keys
    where name = N'FK_enable_fk_test';
    exec Assert.Equals @disabled, 0, 'fk enabled by column ref';

    exec dbo.enable_foreign_key_teardown;
end
go

create or alter proc sstr.enable_foreign_key_idempotent
as
begin
    exec dbo.enable_foreign_key_setup;

    exec $(SchemaName).enable_foreign_key @spec = N'{
        "name": "FK_enable_fk_test"
    }';
    exec $(SchemaName).enable_foreign_key @spec = N'{
        "name": "FK_enable_fk_test"
    }';

    declare @disabled bit;
    select @disabled = is_disabled
    from sys.foreign_keys
    where name = N'FK_enable_fk_test';
    exec Assert.Equals @disabled, 0, 'fk remains enabled';

    exec dbo.enable_foreign_key_teardown;
end
go

create or alter proc sstr.enable_foreign_key_missing_no_error
as
begin
    set nocount on;

    exec $(SchemaName).enable_foreign_key @spec = N'{
        "name": "FK_no_such_enable_fk_xyz"
    }';

    exec Assert.Equals 1, 1, 'missing fk is no-op';
end
go

create or alter proc sstr.enable_foreign_key_dry_run
as
begin
    exec dbo.enable_foreign_key_setup;

    exec $(SchemaName).enable_foreign_key @spec = N'{
        "name": "FK_enable_fk_test",
        "dryRun": true
    }';

    declare @disabled bit;
    select @disabled = is_disabled
    from sys.foreign_keys
    where name = N'FK_enable_fk_test';
    exec Assert.Equals @disabled, 1, 'dry run did not enable fk';

    exec dbo.enable_foreign_key_teardown;
end
go

create or alter proc sstr.enable_fk_alias
as
begin
    exec dbo.enable_foreign_key_setup;

    exec $(SchemaName).enable_fk @spec = N'{
        "name": "FK_enable_fk_test"
    }';

    declare @disabled bit;
    select @disabled = is_disabled
    from sys.foreign_keys
    where name = N'FK_enable_fk_test';
    exec Assert.Equals @disabled, 0, 'alias enabled fk';

    exec dbo.enable_foreign_key_teardown;
end
go
