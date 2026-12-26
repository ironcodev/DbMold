set ansi_nulls on;
set quoted_identifier on;
go

create or alter proc dbo.disable_foreign_key_setup
as
begin
    if object_id(N'sstr.disable_fk_child_test', N'U') is not null
        drop table sstr.disable_fk_child_test;
    if object_id(N'sstr.disable_fk_parent_test', N'U') is not null
        drop table sstr.disable_fk_parent_test;

    create table sstr.disable_fk_parent_test
    (
        [Id] int not null constraint [PK_disable_fk_parent_test] primary key
    );

    create table sstr.disable_fk_child_test
    (
        [Id] int not null,
        [ParentId] int null,
        constraint [FK_disable_fk_test] foreign key ([ParentId]) references sstr.disable_fk_parent_test([Id])
    );
end
go

create or alter proc dbo.disable_foreign_key_teardown
as
begin
    if object_id(N'sstr.disable_fk_child_test', N'U') is not null
        drop table sstr.disable_fk_child_test;
    if object_id(N'sstr.disable_fk_parent_test', N'U') is not null
        drop table sstr.disable_fk_parent_test;
end
go

create or alter proc sstr.disable_foreign_key_by_name
as
begin
    exec dbo.disable_foreign_key_setup;

    exec $(SchemaName).disable_foreign_key @spec = N'{
        "name": "FK_disable_fk_test"
    }';

    declare @disabled bit;
    select @disabled = is_disabled
    from sys.foreign_keys
    where name = N'FK_disable_fk_test';
    exec Assert.Equals @disabled, 1, 'fk disabled by name';

    exec dbo.disable_foreign_key_teardown;
end
go

create or alter proc sstr.disable_foreign_key_by_column
as
begin
    exec dbo.disable_foreign_key_setup;

    exec $(SchemaName).disable_foreign_key @spec = N'{
        "name": "sstr.disable_fk_child_test.ParentId"
    }';

    declare @disabled bit;
    select @disabled = is_disabled
    from sys.foreign_keys
    where name = N'FK_disable_fk_test';
    exec Assert.Equals @disabled, 1, 'fk disabled by column ref';

    exec dbo.disable_foreign_key_teardown;
end
go

create or alter proc sstr.disable_foreign_key_idempotent
as
begin
    exec dbo.disable_foreign_key_setup;

    exec $(SchemaName).disable_foreign_key @spec = N'{
        "name": "FK_disable_fk_test"
    }';
    exec $(SchemaName).disable_foreign_key @spec = N'{
        "name": "FK_disable_fk_test"
    }';

    declare @disabled bit;
    select @disabled = is_disabled
    from sys.foreign_keys
    where name = N'FK_disable_fk_test';
    exec Assert.Equals @disabled, 1, 'fk remains disabled';

    exec dbo.disable_foreign_key_teardown;
end
go

create or alter proc sstr.disable_foreign_key_missing_no_error
as
begin
    set nocount on;

    exec $(SchemaName).disable_foreign_key @spec = N'{
        "name": "FK_no_such_disable_fk_xyz"
    }';

    exec Assert.Equals 1, 1, 'missing fk is no-op';
end
go

create or alter proc sstr.disable_foreign_key_dry_run
as
begin
    exec dbo.disable_foreign_key_setup;

    exec $(SchemaName).disable_foreign_key @spec = N'{
        "name": "FK_disable_fk_test",
        "dryRun": true
    }';

    declare @disabled bit;
    select @disabled = is_disabled
    from sys.foreign_keys
    where name = N'FK_disable_fk_test';
    exec Assert.Equals @disabled, 0, 'dry run did not disable fk';

    exec dbo.disable_foreign_key_teardown;
end
go

create or alter proc sstr.disable_fk_alias
as
begin
    exec dbo.disable_foreign_key_setup;

    exec $(SchemaName).disable_fk @spec = N'{
        "name": "FK_disable_fk_test"
    }';

    declare @disabled bit;
    select @disabled = is_disabled
    from sys.foreign_keys
    where name = N'FK_disable_fk_test';
    exec Assert.Equals @disabled, 1, 'alias disabled fk';

    exec dbo.disable_foreign_key_teardown;
end
go
