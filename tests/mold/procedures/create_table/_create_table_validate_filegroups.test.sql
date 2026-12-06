create or alter proc sstr.create_table_validate_filegroups_normalization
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

    create table #create_table_primary_key
    (
        [is_defined]                            bit     not null,
        [name]                                  sysname null,
        [name_supplied]                         bit     not null,
        [clustered]                             bit     not null,
        [clustered_supplied]                    bit     not null,
        [filegroup]                             sysname null,
        [filegroup_supplied]                    bit     not null,
        [pad_index]                             bit     not null,
        [pad_index_supplied]                    bit     not null,
        [ignore_dup_key]                        bit     not null,
        [ignore_dup_key_supplied]               bit     not null,
        [allow_row_locks]                       bit     not null,
        [allow_row_locks_supplied]              bit     not null,
        [allow_page_locks]                      bit     not null,
        [allow_page_locks_supplied]             bit     not null,
        [optimize_for_sequential_key]           bit     not null,
        [optimize_for_sequential_key_supplied]  bit     not null,
        [statistics_norecompute]                bit     not null,
        [statistics_norecompute_supplied]       bit     not null
    );

    create table #create_table_filegroups
    (
        [data_filegroup]                sysname  null,
        [data_filegroup_supplied]       bit      not null,
        [text_image_filegroup]          sysname  null,
        [text_image_filegroup_supplied] bit      not null
    );

    insert into #create_table_spec
    (
        [filegroups_json], [dry_run], [timeout], [primary_key_supplied], [filegroups_supplied]
    )
    values (N'{"data":"primary","textImage":"primary"}', 0, -1, 0, 1);

    insert into #create_table_primary_key
    (
        [is_defined], [name_supplied], [clustered], [clustered_supplied], [filegroup_supplied],
        [pad_index], [pad_index_supplied], [ignore_dup_key], [ignore_dup_key_supplied],
        [allow_row_locks], [allow_row_locks_supplied], [allow_page_locks], [allow_page_locks_supplied],
        [optimize_for_sequential_key], [optimize_for_sequential_key_supplied],
        [statistics_norecompute], [statistics_norecompute_supplied]
    )
    values (0, 0, 1, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0, 0, 0, 0, 0);

    exec $(SchemaName)._create_table_validate_filegroups;

    declare
        @data_filegroup sysname,
        @data_filegroup_supplied bit,
        @text_image_filegroup sysname,
        @text_image_filegroup_supplied bit;

    select
        @data_filegroup = [data_filegroup],
        @data_filegroup_supplied = [data_filegroup_supplied],
        @text_image_filegroup = [text_image_filegroup],
        @text_image_filegroup_supplied = [text_image_filegroup_supplied]
    from #create_table_filegroups;

    exec Assert.Equals @data_filegroup, N'primary', 'data filegroup';
    exec Assert.Equals @data_filegroup_supplied, 1, 'data filegroup supplied';
    exec Assert.Equals @text_image_filegroup, N'primary', 'textImage filegroup';
    exec Assert.Equals @text_image_filegroup_supplied, 1, 'textImage filegroup supplied';

    delete from #create_table_filegroups;
    update #create_table_primary_key
    set [is_defined] = 1,
        [clustered] = 0,
        [filegroup] = N'primary',
        [filegroup_supplied] = 1;

    update #create_table_spec
    set [filegroups_json] = null,
        [filegroups_supplied] = 0;

    exec $(SchemaName)._create_table_validate_filegroups;

    delete from #create_table_filegroups;
    update #create_table_primary_key
    set [is_defined] = 0,
        [clustered] = 1,
        [filegroup] = null,
        [filegroup_supplied] = 0;

    update #create_table_spec
    set [filegroups_json] = null,
        [filegroups_supplied] = 0;

    exec $(SchemaName)._create_table_validate_filegroups;

    select
        @data_filegroup = [data_filegroup],
        @data_filegroup_supplied = [data_filegroup_supplied],
        @text_image_filegroup = [text_image_filegroup],
        @text_image_filegroup_supplied = [text_image_filegroup_supplied]
    from #create_table_filegroups;

    exec Assert.Equals @data_filegroup, null, 'omitted data filegroup';
    exec Assert.Equals @data_filegroup_supplied, 0, 'omitted data filegroup not supplied';
    exec Assert.Equals @text_image_filegroup, null, 'omitted textImage filegroup';
    exec Assert.Equals @text_image_filegroup_supplied, 0, 'omitted textImage filegroup not supplied';
end
go

create or alter proc dbo.create_table_validate_filegroups_test_case
    @filegroups_json nvarchar(max),
    @filegroups_supplied bit = 1,
    @primary_key_defined bit = 0,
    @primary_key_clustered bit = 1,
    @primary_key_filegroup sysname = null,
    @primary_key_filegroup_supplied bit = 0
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

    create table #create_table_primary_key
    (
        [is_defined]                            bit     not null,
        [name]                                  sysname null,
        [name_supplied]                         bit     not null,
        [clustered]                             bit     not null,
        [clustered_supplied]                    bit     not null,
        [filegroup]                             sysname null,
        [filegroup_supplied]                    bit     not null,
        [pad_index]                             bit     not null,
        [pad_index_supplied]                    bit     not null,
        [ignore_dup_key]                        bit     not null,
        [ignore_dup_key_supplied]               bit     not null,
        [allow_row_locks]                       bit     not null,
        [allow_row_locks_supplied]              bit     not null,
        [allow_page_locks]                      bit     not null,
        [allow_page_locks_supplied]             bit     not null,
        [optimize_for_sequential_key]           bit     not null,
        [optimize_for_sequential_key_supplied]  bit     not null,
        [statistics_norecompute]                bit     not null,
        [statistics_norecompute_supplied]       bit     not null
    );

    create table #create_table_filegroups
    (
        [data_filegroup]                sysname  null,
        [data_filegroup_supplied]       bit      not null,
        [text_image_filegroup]          sysname  null,
        [text_image_filegroup_supplied] bit      not null
    );

    insert into #create_table_spec
    (
        [filegroups_json], [dry_run], [timeout], [primary_key_supplied], [filegroups_supplied]
    )
    values (@filegroups_json, 0, -1, 0, @filegroups_supplied);

    insert into #create_table_primary_key
    (
        [is_defined], [name_supplied], [clustered], [clustered_supplied], [filegroup], [filegroup_supplied],
        [pad_index], [pad_index_supplied], [ignore_dup_key], [ignore_dup_key_supplied],
        [allow_row_locks], [allow_row_locks_supplied], [allow_page_locks], [allow_page_locks_supplied],
        [optimize_for_sequential_key], [optimize_for_sequential_key_supplied],
        [statistics_norecompute], [statistics_norecompute_supplied]
    )
    values
    (
        @primary_key_defined, 0, @primary_key_clustered, 0, @primary_key_filegroup, @primary_key_filegroup_supplied,
        0, 0, 0, 0, 1, 0, 1, 0, 0, 0, 0, 0
    );

    exec $(SchemaName)._create_table_validate_filegroups;
end
go

create or alter proc dbo.create_table_validate_filegroups_invalid_json_internal
as
begin
    exec dbo.create_table_validate_filegroups_test_case N'not json';
end
go

create or alter proc sstr.create_table_validate_filegroups_invalid_json
as
begin
    exec Assert.Raises 'dbo.create_table_validate_filegroups_invalid_json_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_filegroups_not_object_internal
as
begin
    exec dbo.create_table_validate_filegroups_test_case N'[]';
end
go

create or alter proc sstr.create_table_validate_filegroups_not_object
as
begin
    exec Assert.Raises 'dbo.create_table_validate_filegroups_not_object_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_filegroups_unknown_property_internal
as
begin
    exec dbo.create_table_validate_filegroups_test_case N'{"data":"primary","unknown":"primary"}';
end
go

create or alter proc sstr.create_table_validate_filegroups_unknown_property
as
begin
    exec Assert.Raises 'dbo.create_table_validate_filegroups_unknown_property_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_filegroups_duplicate_property_internal
as
begin
    exec dbo.create_table_validate_filegroups_test_case N'{"data":"primary","data":"primary"}';
end
go

create or alter proc sstr.create_table_validate_filegroups_duplicate_property
as
begin
    exec Assert.Raises 'dbo.create_table_validate_filegroups_duplicate_property_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_filegroups_invalid_value_internal
as
begin
    exec dbo.create_table_validate_filegroups_test_case N'{"data":true}';
end
go

create or alter proc sstr.create_table_validate_filegroups_invalid_value
as
begin
    exec Assert.Raises 'dbo.create_table_validate_filegroups_invalid_value_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_filegroups_empty_value_internal
as
begin
    exec dbo.create_table_validate_filegroups_test_case N'{"textImage":"  "}';
end
go

create or alter proc sstr.create_table_validate_filegroups_empty_value
as
begin
    exec Assert.Raises 'dbo.create_table_validate_filegroups_empty_value_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_filegroups_unknown_data_internal
as
begin
    exec dbo.create_table_validate_filegroups_test_case N'{"data":"__dbmold_missing_filegroup__"}';
end
go

create or alter proc sstr.create_table_validate_filegroups_unknown_data
as
begin
    exec Assert.Raises 'dbo.create_table_validate_filegroups_unknown_data_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_filegroups_unknown_text_image_internal
as
begin
    exec dbo.create_table_validate_filegroups_test_case N'{"textImage":"__dbmold_missing_filegroup__"}';
end
go

create or alter proc sstr.create_table_validate_filegroups_unknown_text_image
as
begin
    exec Assert.Raises 'dbo.create_table_validate_filegroups_unknown_text_image_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_filegroups_unknown_primary_key_internal
as
begin
    exec dbo.create_table_validate_filegroups_test_case
        null, 0, 1, 0, N'__dbmold_missing_filegroup__', 1;
end
go

create or alter proc sstr.create_table_validate_filegroups_unknown_primary_key
as
begin
    exec Assert.Raises 'dbo.create_table_validate_filegroups_unknown_primary_key_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_filegroups_clustered_conflict_internal
as
begin
    declare @other_filegroup sysname;

    select top (1) @other_filegroup = [name]
    from sys.filegroups
    where [name] <> N'primary'
    order by [name];

    exec dbo.create_table_validate_filegroups_test_case
        N'{"data":"primary"}', 1, 1, 1, @other_filegroup, 1;
end
go

create or alter proc sstr.create_table_validate_filegroups_clustered_conflict
as
begin
    if exists
    (
        select 1
        from sys.filegroups
        where [name] <> N'primary'
    )
        exec Assert.Raises 'dbo.create_table_validate_filegroups_clustered_conflict_internal', 50000;
end
go
