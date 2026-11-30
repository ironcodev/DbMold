create or alter proc sstr.create_table_creates_new_table
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).create_table_new_test', N'U') is not null
        drop table $(SchemaName).create_table_new_test;

    exec $(SchemaName).create_table @spec = N'{
        "name": "$(SchemaName).create_table_new_test",
        "columns": [
            { "name": "Id", "type": "int" },
            { "name": "Name", "type": "nvarchar(100)", "nullable": true }
        ],
        "primaryKey": "Id"
    }';

    declare
        @table_exists bit,
        @id_exists bit,
        @name_exists bit,
        @pk_exists bit;

    set @table_exists = $(SchemaName).table_exists(N'$(SchemaName).create_table_new_test');
    set @id_exists = $(SchemaName).column_exists(N'$(SchemaName).create_table_new_test.Id');
    set @name_exists = $(SchemaName).column_exists(N'$(SchemaName).create_table_new_test.Name');
    set @pk_exists = $(SchemaName).primary_key_exists(N'$(SchemaName).create_table_new_test.Id');

    exec Assert.Equals @table_exists, 1, 'table exists';
    exec Assert.Equals @id_exists, 1, 'Id column exists';
    exec Assert.Equals @name_exists, 1, 'Name column exists';
    exec Assert.Equals @pk_exists, 1, 'primary key exists';

    drop table $(SchemaName).create_table_new_test;
end
GO

create or alter proc sstr.create_table_dry_run
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).create_table_dry_test', N'U') is not null
        drop table $(SchemaName).create_table_dry_test;

    exec $(SchemaName).create_table @spec = N'{
        "name": "$(SchemaName).create_table_dry_test",
        "columns": [{ "name": "Id", "type": "int" }],
        "primaryKey": "Id",
        "dryRun": true
    }';

    declare @table_exists bit;

    set @table_exists = $(SchemaName).table_exists(N'$(SchemaName).create_table_dry_test');

    exec Assert.Equals @table_exists, 0, 'table not created in dry run';
end
GO

create or alter proc sstr.create_table_converges_existing
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).create_table_existing_test', N'U') is not null
        drop table $(SchemaName).create_table_existing_test;

    create table $(SchemaName).create_table_existing_test
    (
        [Id] int not null
    );

    exec $(SchemaName).create_table @spec = N'{
        "name": "$(SchemaName).create_table_existing_test",
        "columns": [
            { "name": "Id", "type": "int" },
            { "name": "Name", "type": "nvarchar(100)", "nullable": true }
        ]
    }';

    declare @name_exists bit;

    set @name_exists = $(SchemaName).column_exists(N'$(SchemaName).create_table_existing_test.Name');

    exec Assert.Equals @name_exists, 1, 'Name column added';

    drop table $(SchemaName).create_table_existing_test;
end
GO

create or alter proc sstr.create_table_invalid_spec
as
begin
    set nocount on;

    declare @error int = 0;

    begin try
        exec $(SchemaName).create_table @spec = N'{ "columns": [] }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000;
end
GO

create or alter proc sstr.create_table_pk_mismatch
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).create_table_pk_mismatch_test', N'U') is not null
        drop table $(SchemaName).create_table_pk_mismatch_test;

    create table $(SchemaName).create_table_pk_mismatch_test
    (
        [Id] int not null,
        [Code] nvarchar(50) not null,
        constraint [PK_create_table_pk_mismatch_test] primary key clustered ([Id])
    );

    declare @error int = 0;

    begin try
        exec $(SchemaName).create_table @spec = N'{
            "name": "$(SchemaName).create_table_pk_mismatch_test",
            "columns": [
                { "name": "Id", "type": "int" },
                { "name": "Code", "type": "nvarchar(50)", "nullable": false }
            ],
            "primaryKey": "Code"
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000;

    drop table $(SchemaName).create_table_pk_mismatch_test;
end
GO
