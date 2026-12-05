set ansi_nulls on;
set quoted_identifier on;
go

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
go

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
go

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
go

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
go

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
go

create or alter proc sstr.create_table_primary_key_array
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).create_table_pk_array_test', N'U') is not null
        drop table $(SchemaName).create_table_pk_array_test;

    exec $(SchemaName).create_table @spec = N'{
        "name": "$(SchemaName).create_table_pk_array_test",
        "columns": [
            { "name": "UserId", "type": "int" },
            { "name": "RoleId", "type": "int" }
        ],
        "primaryKey": ["UserId", "RoleId"]
    }';

    declare @pk_exists bit;

    set @pk_exists = $(SchemaName).primary_key_exists(N'$(SchemaName).create_table_pk_array_test(UserId,RoleId)');

    exec Assert.Equals @pk_exists, 1, 'composite primary key exists';

    drop table $(SchemaName).create_table_pk_array_test;
end
go

create or alter proc sstr.create_table_primary_key_object
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).create_table_pk_object_test', N'U') is not null
        drop table $(SchemaName).create_table_pk_object_test;

    exec $(SchemaName).create_table @spec = N'{
        "name": "$(SchemaName).create_table_pk_object_test",
        "columns": [
            { "name": "UserId", "type": "int" },
            { "name": "RoleId", "type": "int" }
        ],
        "primaryKey": {
            "columns": ["UserId", "RoleId"],
            "clustered": false,
            "name": "PK_UserRoles_nonclustered"
        }
    }';

    declare
        @pk_exists bit,
        @pk_name sysname,
        @pk_clustered bit;

    set @pk_exists = $(SchemaName).primary_key_exists(N'$(SchemaName).create_table_pk_object_test(UserId,RoleId)');

    select
        @pk_name = kc.name,
        @pk_clustered = case when i.type = 1 then 1 else 0 end
    from sys.key_constraints kc
        inner join sys.indexes i
            on i.object_id = kc.parent_object_id
            and i.index_id = kc.unique_index_id
    where kc.parent_object_id = object_id(N'$(SchemaName).create_table_pk_object_test')
        and kc.type = N'PK';

    exec Assert.Equals @pk_exists, 1, 'composite primary key exists';
    exec Assert.Equals @pk_name, N'PK_UserRoles_nonclustered', 'pk name';
    exec Assert.Equals @pk_clustered, 0, 'pk nonclustered';

    drop table $(SchemaName).create_table_pk_object_test;
end
go

create or alter proc sstr.create_table_no_primary_key
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).create_table_no_pk_test', N'U') is not null
        drop table $(SchemaName).create_table_no_pk_test;

    exec $(SchemaName).create_table @spec = N'{
        "name": "$(SchemaName).create_table_no_pk_test",
        "columns": [
            { "name": "Id", "type": "int" },
            { "name": "Name", "type": "nvarchar(100)", "nullable": true }
        ]
    }';

    declare @table_exists bit, @pk_count int;

    set @table_exists = $(SchemaName).table_exists(N'$(SchemaName).create_table_no_pk_test');

    select @pk_count = count(*)
    from sys.key_constraints
    where parent_object_id = object_id(N'$(SchemaName).create_table_no_pk_test')
        and type = N'PK';

    exec Assert.Equals @table_exists, 1, 'table exists';
    exec Assert.Equals @pk_count, 0, 'no primary key';

    drop table $(SchemaName).create_table_no_pk_test;
end
go

create or alter proc sstr.create_table_identity_default_computed
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).create_table_attrs_test', N'U') is not null
        drop table $(SchemaName).create_table_attrs_test;

    exec $(SchemaName).create_table @spec = N'{
        "name": "$(SchemaName).create_table_attrs_test",
        "columns": [
            { "name": "Id", "type": "int", "identity": { "seed": 1, "increment": 1 } },
            { "name": "Qty", "type": "int", "nullable": true, "default": "0", "default_name": "DF_attrs_Qty" },
            { "name": "Total", "computed": { "expression": "[Qty] * 2", "persisted": true } }
        ]
    }';

    declare
        @id_identity bit,
        @qty_default_name sysname,
        @total_computed bit,
        @total_persisted bit;

    select @id_identity = [is_identity] from $(SchemaName).column_info(N'$(SchemaName).create_table_attrs_test.Id');
    select @qty_default_name = [default_name] from $(SchemaName).column_info(N'$(SchemaName).create_table_attrs_test.Qty');
    select @total_computed = [is_computed] from $(SchemaName).column_info(N'$(SchemaName).create_table_attrs_test.Total');
    select @total_persisted = [is_persisted] from $(SchemaName).column_info(N'$(SchemaName).create_table_attrs_test.Total');

    exec Assert.Equals @id_identity, 1, 'Id is identity';
    exec Assert.Equals @qty_default_name, N'DF_attrs_Qty', 'Qty default name';
    exec Assert.Equals @total_computed, 1, 'Total is computed';
    exec Assert.Equals @total_persisted, 1, 'Total is persisted';

    drop table $(SchemaName).create_table_attrs_test;
end
go

create or alter proc sstr.create_table_dry_run_existing
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).create_table_dry_existing_test', N'U') is not null
        drop table $(SchemaName).create_table_dry_existing_test;

    create table $(SchemaName).create_table_dry_existing_test
    (
        [Id] int not null
    );

    exec $(SchemaName).create_table @spec = N'{
        "name": "$(SchemaName).create_table_dry_existing_test",
        "columns": [
            { "name": "Id", "type": "int" },
            { "name": "Name", "type": "nvarchar(100)", "nullable": true }
        ],
        "dryRun": true
    }';

    declare @name_exists bit;

    set @name_exists = $(SchemaName).column_exists(N'$(SchemaName).create_table_dry_existing_test.Name');

    exec Assert.Equals @name_exists, 0, 'Name column not added in dry run';

    drop table $(SchemaName).create_table_dry_existing_test;
end
go

create or alter proc sstr.create_table_duplicate_columns
as
begin
    set nocount on;

    declare @error int = 0;

    begin try
        exec $(SchemaName).create_table @spec = N'{
            "name": "$(SchemaName).create_table_dup_test",
            "columns": [
                { "name": "Id", "type": "int" },
                { "name": "Id", "type": "int" }
            ]
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000;
end
go

create or alter proc sstr.create_table_unknown_property
as
begin
    set nocount on;

    declare @error int = 0;

    begin try
        exec $(SchemaName).create_table @spec = N'{
            "name": "$(SchemaName).create_table_unknown_test",
            "columns": [{ "name": "Id", "type": "int" }],
            "unknownOption": true
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000;
end
go

create or alter proc sstr.create_table_nonexistent_schema
as
begin
    set nocount on;

    declare @error int = 0;

    begin try
        exec $(SchemaName).create_table @spec = N'{
            "name": "nonexistent_schema_xyz.Table1",
            "columns": [{ "name": "Id", "type": "int" }]
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000;
end
go

create or alter proc sstr.create_table_primary_key_clustered_mismatch
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).create_table_pk_cluster_mismatch_test', N'U') is not null
        drop table $(SchemaName).create_table_pk_cluster_mismatch_test;

    create table $(SchemaName).create_table_pk_cluster_mismatch_test
    (
        [Id] int not null,
        constraint [PK_cluster_mismatch_test] primary key clustered ([Id])
    );

    declare @error int = 0;

    begin try
        exec $(SchemaName).create_table @spec = N'{
            "name": "$(SchemaName).create_table_pk_cluster_mismatch_test",
            "columns": [{ "name": "Id", "type": "int" }],
            "primaryKey": {
                "columns": ["Id"],
                "clustered": false
            }
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000;

    drop table $(SchemaName).create_table_pk_cluster_mismatch_test;
end
go
