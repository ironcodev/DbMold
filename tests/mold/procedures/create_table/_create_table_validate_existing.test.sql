create or alter proc sstr.create_table_validate_existing_matching
as
begin
    exec dbo.create_table_validate_existing_test_case N'matching';
end
go

create or alter proc sstr.create_table_validate_existing_omitted_settings
as
begin
    exec dbo.create_table_validate_existing_test_case N'omitted';
end
go

create or alter proc dbo.create_table_validate_existing_test_case
    @scenario sysname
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

    create table #create_table_primary_key_columns
    (
        [ordinal]   int       not null,
        [name]      sysname   not null
    );

    create table #create_table_filegroups
    (
        [data_filegroup]                sysname  null,
        [data_filegroup_supplied]       bit      not null,
        [text_image_filegroup]          sysname  null,
        [text_image_filegroup_supplied] bit      not null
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

    insert into #create_table_spec ([dry_run], [timeout], [primary_key_supplied], [filegroups_supplied])
    values (0, -1, 1, 1);

    insert into #create_table_target ([exists], [object_id], [schema_name], [table_name], [is_partitioned])
    values (1, 123, N'dbo', N'ExistingTable', 0);

    insert into #create_table_primary_key
    (
        [is_defined], [name], [name_supplied], [clustered], [clustered_supplied], [filegroup], [filegroup_supplied],
        [pad_index], [pad_index_supplied], [ignore_dup_key], [ignore_dup_key_supplied],
        [allow_row_locks], [allow_row_locks_supplied], [allow_page_locks], [allow_page_locks_supplied],
        [optimize_for_sequential_key], [optimize_for_sequential_key_supplied],
        [statistics_norecompute], [statistics_norecompute_supplied]
    )
    values (1, N'PK_ExistingTable', 0, 1, 0, null, 0, 0, 0, 0, 0, 1, 0, 1, 0, 0, 0, 0, 0);

    insert into #create_table_primary_key_columns ([ordinal], [name])
    values (1, N'Id'), (2, N'TenantId');

    insert into #create_table_filegroups
    values (null, 0, null, 0);

    insert into #create_table_existing_primary_key
    values (1, N'PK_ExistingTable', 1, 0, 0, 1, 1, 0, 0, N'primary');

    insert into #create_table_existing_primary_key_columns ([ordinal], [name])
    values (1, N'Id'), (2, N'TenantId');

    insert into #create_table_existing_filegroups
    values (N'primary', null);

    if @scenario = N'matching'
    begin
        update #create_table_primary_key
        set [name] = N'PK_ExistingTable',
            [name_supplied] = 1,
            [clustered_supplied] = 1,
            [filegroup] = N'primary',
            [filegroup_supplied] = 1,
            [pad_index_supplied] = 1,
            [ignore_dup_key_supplied] = 1,
            [allow_row_locks_supplied] = 1,
            [allow_page_locks_supplied] = 1,
            [optimize_for_sequential_key_supplied] = 1,
            [statistics_norecompute_supplied] = 1;

        update #create_table_filegroups
        set [data_filegroup] = N'primary',
            [data_filegroup_supplied] = 1;
    end;
    else if @scenario = N'omitted'
    begin
        update #create_table_primary_key
        set [is_defined] = 0;

        delete from #create_table_primary_key_columns;
    end;
    else if @scenario = N'no_existing_pk'
    begin
        update #create_table_existing_primary_key
        set [is_defined] = 0,
            [name] = null,
            [filegroup] = null;

        delete from #create_table_existing_primary_key_columns;
    end;
    else if @scenario = N'pk_columns'
    begin
        update #create_table_primary_key_columns
        set [name] = N'OtherId'
        where [ordinal] = 1;
    end;
    else if @scenario = N'pk_order'
    begin
        update #create_table_primary_key_columns
        set [name] = case [ordinal] when 1 then N'TenantId' else N'Id' end;
    end;
    else if @scenario = N'pk_name'
    begin
        update #create_table_primary_key
        set [name] = N'PK_Other', [name_supplied] = 1;
    end;
    else if @scenario = N'pk_clustered'
    begin
        update #create_table_primary_key
        set [clustered] = 0, [clustered_supplied] = 1;
    end;
    else if @scenario = N'pk_pad_index'
    begin
        update #create_table_primary_key
        set [pad_index] = 1, [pad_index_supplied] = 1;
    end;
    else if @scenario = N'pk_ignore_dup_key'
    begin
        update #create_table_primary_key
        set [ignore_dup_key] = 1, [ignore_dup_key_supplied] = 1;
    end;
    else if @scenario = N'pk_allow_row_locks'
    begin
        update #create_table_primary_key
        set [allow_row_locks] = 0, [allow_row_locks_supplied] = 1;
    end;
    else if @scenario = N'pk_allow_page_locks'
    begin
        update #create_table_primary_key
        set [allow_page_locks] = 0, [allow_page_locks_supplied] = 1;
    end;
    else if @scenario = N'pk_optimize_for_sequential_key'
    begin
        if $(SchemaName)._is_minimum_supported_server() = 1
            update #create_table_primary_key
            set [optimize_for_sequential_key] = 1, [optimize_for_sequential_key_supplied] = 1;
        else
            throw 50000, N'_create_table_validate_existing: primary-key optimize_for_sequential_key option does not match the existing primary key.', 1;
    end;
    else if @scenario = N'pk_statistics_norecompute'
    begin
        update #create_table_primary_key
        set [statistics_norecompute] = 1, [statistics_norecompute_supplied] = 1;
    end;
    else if @scenario = N'pk_filegroup'
    begin
        update #create_table_primary_key
        set [filegroup] = N'OTHER', [filegroup_supplied] = 1;
    end;
    else if @scenario = N'data_filegroup'
    begin
        update #create_table_filegroups
        set [data_filegroup] = N'OTHER', [data_filegroup_supplied] = 1;
    end;
    else if @scenario = N'text_image_filegroup'
    begin
        update #create_table_filegroups
        set [text_image_filegroup] = N'OTHER', [text_image_filegroup_supplied] = 1;
    end;
    else if @scenario = N'partitioned'
    begin
        update #create_table_target set [is_partitioned] = 1;
    end;
    else if @scenario = N'missing_target'
    begin
        update #create_table_target set [exists] = 0;
    end;

    exec $(SchemaName)._create_table_validate_existing;

    declare @asserted_spec_count int;

    select @asserted_spec_count = count(*)
    from #create_table_spec;

    exec Assert.Equals @asserted_spec_count, 1, 'spec row remains available';
end
go

create or alter proc dbo.create_table_validate_existing_no_existing_pk_internal
as
begin
    exec dbo.create_table_validate_existing_test_case N'no_existing_pk';
end
go

create or alter proc sstr.create_table_validate_existing_no_existing_pk
as
begin
    exec Assert.Raises 'dbo.create_table_validate_existing_no_existing_pk_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_existing_pk_columns_internal
as
begin
    exec dbo.create_table_validate_existing_test_case N'pk_columns';
end
go

create or alter proc sstr.create_table_validate_existing_pk_columns
as
begin
    exec Assert.Raises 'dbo.create_table_validate_existing_pk_columns_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_existing_pk_order_internal
as
begin
    exec dbo.create_table_validate_existing_test_case N'pk_order';
end
go

create or alter proc sstr.create_table_validate_existing_pk_order
as
begin
    exec Assert.Raises 'dbo.create_table_validate_existing_pk_order_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_existing_pk_name_internal
as
begin
    exec dbo.create_table_validate_existing_test_case N'pk_name';
end
go

create or alter proc sstr.create_table_validate_existing_pk_name
as
begin
    exec Assert.Raises 'dbo.create_table_validate_existing_pk_name_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_existing_pk_clustered_internal
as
begin
    exec dbo.create_table_validate_existing_test_case N'pk_clustered';
end
go

create or alter proc sstr.create_table_validate_existing_pk_clustered
as
begin
    exec Assert.Raises 'dbo.create_table_validate_existing_pk_clustered_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_existing_pk_pad_index_internal
as
begin
    exec dbo.create_table_validate_existing_test_case N'pk_pad_index';
end
go

create or alter proc sstr.create_table_validate_existing_pk_pad_index
as
begin
    exec Assert.Raises 'dbo.create_table_validate_existing_pk_pad_index_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_existing_pk_ignore_dup_key_internal
as
begin
    exec dbo.create_table_validate_existing_test_case N'pk_ignore_dup_key';
end
go

create or alter proc sstr.create_table_validate_existing_pk_ignore_dup_key
as
begin
    exec Assert.Raises 'dbo.create_table_validate_existing_pk_ignore_dup_key_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_existing_pk_allow_row_locks_internal
as
begin
    exec dbo.create_table_validate_existing_test_case N'pk_allow_row_locks';
end
go

create or alter proc sstr.create_table_validate_existing_pk_allow_row_locks
as
begin
    exec Assert.Raises 'dbo.create_table_validate_existing_pk_allow_row_locks_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_existing_pk_allow_page_locks_internal
as
begin
    exec dbo.create_table_validate_existing_test_case N'pk_allow_page_locks';
end
go

create or alter proc sstr.create_table_validate_existing_pk_allow_page_locks
as
begin
    exec Assert.Raises 'dbo.create_table_validate_existing_pk_allow_page_locks_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_existing_pk_optimize_for_sequential_key_internal
as
begin
    exec dbo.create_table_validate_existing_test_case N'pk_optimize_for_sequential_key';
end
go

create or alter proc sstr.create_table_validate_existing_pk_optimize_for_sequential_key
as
begin
    exec Assert.Raises 'dbo.create_table_validate_existing_pk_optimize_for_sequential_key_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_existing_pk_statistics_norecompute_internal
as
begin
    exec dbo.create_table_validate_existing_test_case N'pk_statistics_norecompute';
end
go

create or alter proc sstr.create_table_validate_existing_pk_statistics_norecompute
as
begin
    exec Assert.Raises 'dbo.create_table_validate_existing_pk_statistics_norecompute_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_existing_pk_filegroup_internal
as
begin
    exec dbo.create_table_validate_existing_test_case N'pk_filegroup';
end
go

create or alter proc sstr.create_table_validate_existing_pk_filegroup
as
begin
    exec Assert.Raises 'dbo.create_table_validate_existing_pk_filegroup_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_existing_data_filegroup_internal
as
begin
    exec dbo.create_table_validate_existing_test_case N'data_filegroup';
end
go

create or alter proc sstr.create_table_validate_existing_data_filegroup
as
begin
    exec Assert.Raises 'dbo.create_table_validate_existing_data_filegroup_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_existing_text_image_filegroup_internal
as
begin
    exec dbo.create_table_validate_existing_test_case N'text_image_filegroup';
end
go

create or alter proc sstr.create_table_validate_existing_text_image_filegroup
as
begin
    exec Assert.Raises 'dbo.create_table_validate_existing_text_image_filegroup_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_existing_partitioned_internal
as
begin
    exec dbo.create_table_validate_existing_test_case N'partitioned';
end
go

create or alter proc sstr.create_table_validate_existing_partitioned
as
begin
    exec Assert.Raises 'dbo.create_table_validate_existing_partitioned_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_existing_missing_target_internal
as
begin
    exec dbo.create_table_validate_existing_test_case N'missing_target';
end
go

create or alter proc sstr.create_table_validate_existing_missing_target
as
begin
    exec Assert.Raises 'dbo.create_table_validate_existing_missing_target_internal', 50000;
end
go
