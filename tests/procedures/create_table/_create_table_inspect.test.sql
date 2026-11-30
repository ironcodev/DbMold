create or alter proc sstr.create_table_inspect_existing_table
as
begin
    declare @table_name nvarchar(776) = N'$(SchemaName).create_table_inspect_existing_pk';

    if object_id(N'$(SchemaName).create_table_inspect_existing_pk', N'U') is not null
        drop table $(SchemaName).create_table_inspect_existing_pk;

    create table $(SchemaName).create_table_inspect_existing_pk
    (
        [Id] int not null,
        [Code] nvarchar(50) null,
        constraint [PK_create_table_inspect_existing_pk] primary key clustered ([Id])
    );

    create table #create_table_spec
    (
        [table_name]             nvarchar(776)  null,
        [columns_json]           nvarchar(max)  null,
        [primary_key_json]       nvarchar(max)  null,
        [primary_key_type]       int            null,
        [filegroups_json]        nvarchar(max)  null,
        [dry_run]                bit            not null,
        [timeout]                int            not null,
        [primary_key_supplied]   bit            not null,
        [filegroups_supplied]    bit            not null
    );

    create table #create_table_target
    (
        [exists]             bit             not null,
        [object_id]          int             null,
        [schema_name]        sysname         not null,
        [table_name]         sysname         not null,
        [is_partitioned]     bit             not null
    );

    create table #create_table_existing_primary_key
    (
        [is_defined]                    bit       not null,
        [name]                          sysname   null,
        [clustered]                     bit       not null,
        [pad_index]                     bit       not null,
        [ignore_dup_key]                bit       not null,
        [allow_row_locks]               bit       not null,
        [allow_page_locks]              bit       not null,
        [optimize_for_sequential_key]   bit       not null,
        [statistics_norecompute]        bit       not null,
        [filegroup]                     sysname   null
    );

    create table #create_table_existing_primary_key_columns
    (
        [ordinal]   int       not null,
        [name]      sysname   not null
    );

    create table #create_table_existing_filegroups
    (
        [data_filegroup]         sysname   null,
        [text_image_filegroup]   sysname   null
    );

    insert into #create_table_spec ([table_name], [dry_run], [timeout], [primary_key_supplied], [filegroups_supplied])
    values (@table_name, 0, -1, 0, 0);

    exec $(SchemaName)._create_table_inspect;

    declare
        @exists bit,
        @object_id int,
        @expected_object_id int,
        @schema_name sysname,
        @resolved_table_name sysname,
        @is_partitioned bit,
        @pk_defined bit,
        @pk_name sysname,
        @pk_clustered bit,
        @data_filegroup sysname,
        @text_image_filegroup sysname,
        @pk_column_count int,
        @pk_column sysname;

    set @expected_object_id = object_id(N'$(SchemaName).create_table_inspect_existing_pk');

    select
        @exists = [exists],
        @object_id = [object_id],
        @schema_name = [schema_name],
        @resolved_table_name = [table_name],
        @is_partitioned = [is_partitioned]
    from #create_table_target;

    select
        @pk_defined = [is_defined],
        @pk_name = [name],
        @pk_clustered = [clustered]
    from #create_table_existing_primary_key;

    select
        @data_filegroup = [data_filegroup],
        @text_image_filegroup = [text_image_filegroup]
    from #create_table_existing_filegroups;

    select @pk_column_count = count(*) from #create_table_existing_primary_key_columns;
    select @pk_column = [name] from #create_table_existing_primary_key_columns;

    exec Assert.Equals @exists, 1, 'existing table exists';
    exec Assert.Equals @object_id, @expected_object_id, 'object id';
    exec Assert.Equals @schema_name, N'$(SchemaName)', 'schema name';
    exec Assert.Equals @resolved_table_name, N'create_table_inspect_existing_pk', 'table name';
    exec Assert.Equals @is_partitioned, 0, 'not partitioned';
    exec Assert.Equals @pk_defined, 1, 'primary key exists';
    exec Assert.Equals @pk_name, N'PK_create_table_inspect_existing_pk', 'primary key name';
    exec Assert.Equals @pk_clustered, 1, 'primary key clustered';
    exec Assert.Equals @pk_column_count, 1, 'primary key column count';
    exec Assert.Equals @pk_column, N'Id', 'primary key column';
    exec Assert.Equals @data_filegroup, N'PRIMARY', 'data filegroup';
    exec Assert.Equals @text_image_filegroup, null, 'text image filegroup';

    drop table $(SchemaName).create_table_inspect_existing_pk;

    create table $(SchemaName).create_table_inspect_existing_heap
    (
        [Id] int not null,
        [Description] nvarchar(max) null
    );

    delete from #create_table_target;
    delete from #create_table_existing_primary_key;
    delete from #create_table_existing_primary_key_columns;
    delete from #create_table_existing_filegroups;

    update #create_table_spec
    set [table_name] = N'$(SchemaName).create_table_inspect_existing_heap';

    exec $(SchemaName)._create_table_inspect;

    select @pk_defined = [is_defined]
    from #create_table_existing_primary_key;

    select @pk_column_count = count(*)
    from #create_table_existing_primary_key_columns;

    exec Assert.Equals @pk_defined, 0, 'heap has no primary key';
    exec Assert.Equals @pk_column_count, 0, 'heap has no primary key columns';

    select @data_filegroup = [data_filegroup]
    from #create_table_existing_filegroups;

    exec Assert.Equals @data_filegroup, N'PRIMARY', 'heap data filegroup';

    drop table $(SchemaName).create_table_inspect_existing_heap;
end
GO

create or alter proc sstr.create_table_inspect_missing_table
as
begin
    create table #create_table_spec
    (
        [table_name]             nvarchar(776)  null,
        [columns_json]           nvarchar(max)  null,
        [primary_key_json]       nvarchar(max)  null,
        [primary_key_type]       int            null,
        [filegroups_json]        nvarchar(max)  null,
        [dry_run]                bit            not null,
        [timeout]                int            not null,
        [primary_key_supplied]   bit            not null,
        [filegroups_supplied]    bit            not null
    );

    create table #create_table_target
    (
        [exists]             bit             not null,
        [object_id]          int             null,
        [schema_name]        sysname         not null,
        [table_name]         sysname         not null,
        [is_partitioned]     bit             not null
    );

    create table #create_table_existing_primary_key
    (
        [is_defined]                    bit       not null,
        [name]                          sysname   null,
        [clustered]                     bit       not null,
        [pad_index]                     bit       not null,
        [ignore_dup_key]                bit       not null,
        [allow_row_locks]               bit       not null,
        [allow_page_locks]              bit       not null,
        [optimize_for_sequential_key]   bit       not null,
        [statistics_norecompute]        bit       not null,
        [filegroup]                     sysname   null
    );

    create table #create_table_existing_primary_key_columns
    (
        [ordinal]   int       not null,
        [name]      sysname   not null
    );

    create table #create_table_existing_filegroups
    (
        [data_filegroup]         sysname   null,
        [text_image_filegroup]   sysname   null
    );

    insert into #create_table_spec ([table_name], [dry_run], [timeout], [primary_key_supplied], [filegroups_supplied])
    values (N'$(SchemaName).create_table_inspect_does_not_exist', 0, -1, 0, 0);

    exec $(SchemaName)._create_table_inspect;

    declare @exists bit, @object_id int, @pk_count int, @filegroup_count int;

    select @exists = [exists], @object_id = [object_id]
    from #create_table_target;
    select @pk_count = count(*) from #create_table_existing_primary_key;
    select @filegroup_count = count(*) from #create_table_existing_filegroups;

    exec Assert.Equals @exists, 0, 'missing table does not exist';
    exec Assert.Equals @object_id, null, 'missing table object id';
    exec Assert.Equals @pk_count, 0, 'no existing primary key row';
    exec Assert.Equals @filegroup_count, 0, 'no existing filegroup row';
    declare @target_count int;
    select @target_count = count(*) from #create_table_target;
    exec Assert.Equals @target_count, 1, 'target row exists';
end
GO

create or alter proc dbo.create_table_inspect_test_case
    @table_name nvarchar(776)
as
begin
    create table #create_table_spec
    (
        [table_name]             nvarchar(776)  null,
        [columns_json]           nvarchar(max)  null,
        [primary_key_json]       nvarchar(max)  null,
        [primary_key_type]       int            null,
        [filegroups_json]        nvarchar(max)  null,
        [dry_run]                bit            not null,
        [timeout]                int            not null,
        [primary_key_supplied]   bit            not null,
        [filegroups_supplied]    bit            not null
    );

    create table #create_table_target
    (
        [exists]             bit             not null,
        [object_id]          int             null,
        [schema_name]        sysname         not null,
        [table_name]         sysname         not null,
        [is_partitioned]     bit             not null
    );

    create table #create_table_existing_primary_key
    (
        [is_defined]                    bit       not null,
        [name]                          sysname   null,
        [clustered]                     bit       not null,
        [pad_index]                     bit       not null,
        [ignore_dup_key]                bit       not null,
        [allow_row_locks]               bit       not null,
        [allow_page_locks]              bit       not null,
        [optimize_for_sequential_key]   bit       not null,
        [statistics_norecompute]        bit       not null,
        [filegroup]                     sysname   null
    );

    create table #create_table_existing_primary_key_columns
    (
        [ordinal]   int       not null,
        [name]      sysname   not null
    );

    create table #create_table_existing_filegroups
    (
        [data_filegroup]         sysname   null,
        [text_image_filegroup]   sysname   null
    );

    insert into #create_table_spec ([table_name], [dry_run], [timeout], [primary_key_supplied], [filegroups_supplied])
    values (@table_name, 0, -1, 0, 0);

    exec $(SchemaName)._create_table_inspect;
end
GO

create or alter proc dbo.create_table_inspect_invalid_name_internal
as
begin
    exec dbo.create_table_inspect_test_case N'not-a-two-part-name';
end
GO

create or alter proc sstr.create_table_inspect_invalid_name
as
begin
    exec Assert.Raises 'dbo.create_table_inspect_invalid_name_internal', 50000;
end
GO

create or alter proc dbo.create_table_inspect_missing_schema_internal
as
begin
    exec dbo.create_table_inspect_test_case N'create_table_inspect_missing_schema.Table1';
end
GO

create or alter proc sstr.create_table_inspect_missing_schema
as
begin
    exec Assert.Raises 'dbo.create_table_inspect_missing_schema_internal', 50000;
end
GO
