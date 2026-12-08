-- Depends on: nothing
create or alter procedure $(SchemaName)._create_table_validate_existing
as
begin
    set nocount on;

    declare
        @target_exists bit,
        @is_partitioned bit,
        @requested_primary_key_defined bit,
        @requested_primary_key_name sysname,
        @requested_primary_key_name_supplied bit,
        @requested_primary_key_clustered bit,
        @requested_primary_key_clustered_supplied bit,
        @requested_primary_key_filegroup sysname,
        @requested_primary_key_filegroup_supplied bit,
        @requested_pad_index bit,
        @requested_pad_index_supplied bit,
        @requested_ignore_dup_key bit,
        @requested_ignore_dup_key_supplied bit,
        @requested_allow_row_locks bit,
        @requested_allow_row_locks_supplied bit,
        @requested_allow_page_locks bit,
        @requested_allow_page_locks_supplied bit,
        @requested_optimize_for_sequential_key bit,
        @requested_optimize_for_sequential_key_supplied bit,
        @requested_statistics_norecompute bit,
        @requested_statistics_norecompute_supplied bit,
        @existing_primary_key_defined bit,
        @existing_primary_key_name sysname,
        @existing_primary_key_clustered bit,
        @existing_primary_key_filegroup sysname,
        @existing_pad_index bit,
        @existing_ignore_dup_key bit,
        @existing_allow_row_locks bit,
        @existing_allow_page_locks bit,
        @existing_optimize_for_sequential_key bit,
        @existing_statistics_norecompute bit,
        @requested_data_filegroup sysname,
        @requested_data_filegroup_supplied bit,
        @requested_text_image_filegroup sysname,
        @requested_text_image_filegroup_supplied bit,
        @existing_data_filegroup sysname,
        @existing_text_image_filegroup sysname;

    if object_id(N'tempdb..#create_table_spec') is null
        throw 50000, N'_create_table_validate_existing: #create_table_spec does not exist.', 1;

    if object_id(N'tempdb..#create_table_target') is null
        throw 50000, N'_create_table_validate_existing: #create_table_target does not exist.', 1;

    if object_id(N'tempdb..#create_table_primary_key') is null
        throw 50000, N'_create_table_validate_existing: #create_table_primary_key does not exist.', 1;

    if object_id(N'tempdb..#create_table_primary_key_columns') is null
        throw 50000, N'_create_table_validate_existing: #create_table_primary_key_columns does not exist.', 1;

    if object_id(N'tempdb..#create_table_filegroups') is null
        throw 50000, N'_create_table_validate_existing: #create_table_filegroups does not exist.', 1;

    if object_id(N'tempdb..#create_table_existing_primary_key') is null
        throw 50000, N'_create_table_validate_existing: #create_table_existing_primary_key does not exist.', 1;

    if object_id(N'tempdb..#create_table_existing_primary_key_columns') is null
        throw 50000, N'_create_table_validate_existing: #create_table_existing_primary_key_columns does not exist.', 1;

    if object_id(N'tempdb..#create_table_existing_filegroups') is null
        throw 50000, N'_create_table_validate_existing: #create_table_existing_filegroups does not exist.', 1;

    if (select count(*) from #create_table_spec) <> 1
        throw 50000, N'_create_table_validate_existing: #create_table_spec must contain exactly one row.', 1;

    if (select count(*) from #create_table_target) <> 1
        throw 50000, N'_create_table_validate_existing: #create_table_target must contain exactly one row.', 1;

    if (select count(*) from #create_table_primary_key) <> 1
        throw 50000, N'_create_table_validate_existing: #create_table_primary_key must contain exactly one row.', 1;

    if (select count(*) from #create_table_filegroups) <> 1
        throw 50000, N'_create_table_validate_existing: #create_table_filegroups must contain exactly one row.', 1;

    if (select count(*) from #create_table_existing_primary_key) <> 1
        throw 50000, N'_create_table_validate_existing: #create_table_existing_primary_key must contain exactly one row.', 1;

    if (select count(*) from #create_table_existing_filegroups) <> 1
        throw 50000, N'_create_table_validate_existing: #create_table_existing_filegroups must contain exactly one row.', 1;

    select
        @target_exists = [exists],
        @is_partitioned = [is_partitioned]
    from #create_table_target;

    if @target_exists <> 1
        throw 50000, N'_create_table_validate_existing: target table does not exist.', 1;

    if @is_partitioned = 1
        throw 50000, N'_create_table_validate_existing: partitioned tables are not supported.', 1;

    select
        @requested_primary_key_defined = [is_defined],
        @requested_primary_key_name = [name],
        @requested_primary_key_name_supplied = [name_supplied],
        @requested_primary_key_clustered = [clustered],
        @requested_primary_key_clustered_supplied = [clustered_supplied],
        @requested_primary_key_filegroup = [filegroup],
        @requested_primary_key_filegroup_supplied = [filegroup_supplied],
        @requested_pad_index = [pad_index],
        @requested_pad_index_supplied = [pad_index_supplied],
        @requested_ignore_dup_key = [ignore_dup_key],
        @requested_ignore_dup_key_supplied = [ignore_dup_key_supplied],
        @requested_allow_row_locks = [allow_row_locks],
        @requested_allow_row_locks_supplied = [allow_row_locks_supplied],
        @requested_allow_page_locks = [allow_page_locks],
        @requested_allow_page_locks_supplied = [allow_page_locks_supplied],
        @requested_optimize_for_sequential_key = [optimize_for_sequential_key],
        @requested_optimize_for_sequential_key_supplied = [optimize_for_sequential_key_supplied],
        @requested_statistics_norecompute = [statistics_norecompute],
        @requested_statistics_norecompute_supplied = [statistics_norecompute_supplied]
    from #create_table_primary_key;

    select
        @existing_primary_key_defined = [is_defined],
        @existing_primary_key_name = [name],
        @existing_primary_key_clustered = [clustered],
        @existing_primary_key_filegroup = [filegroup],
        @existing_pad_index = [pad_index],
        @existing_ignore_dup_key = [ignore_dup_key],
        @existing_allow_row_locks = [allow_row_locks],
        @existing_allow_page_locks = [allow_page_locks],
        @existing_optimize_for_sequential_key = [optimize_for_sequential_key],
        @existing_statistics_norecompute = [statistics_norecompute]
    from #create_table_existing_primary_key;

    select
        @requested_data_filegroup = [data_filegroup],
        @requested_data_filegroup_supplied = [data_filegroup_supplied],
        @requested_text_image_filegroup = [text_image_filegroup],
        @requested_text_image_filegroup_supplied = [text_image_filegroup_supplied]
    from #create_table_filegroups;

    select
        @existing_data_filegroup = [data_filegroup],
        @existing_text_image_filegroup = [text_image_filegroup]
    from #create_table_existing_filegroups;

    if @requested_primary_key_defined = 1
    begin
        if @existing_primary_key_defined = 0
            throw 50000, N'_create_table_validate_existing: primary key was requested but the existing table has no primary key.', 1;

        if (select count(*) from #create_table_primary_key_columns)
            <> (select count(*) from #create_table_existing_primary_key_columns)
            or exists
            (
                select 1
                from #create_table_primary_key_columns requested
                    full outer join #create_table_existing_primary_key_columns existing
                        on existing.[ordinal] = requested.[ordinal]
                where requested.[ordinal] is null
                    or existing.[ordinal] is null
                    or requested.[name] <> existing.[name]
            )
            throw 50000, N'_create_table_validate_existing: primary-key columns do not match the existing primary key.', 1;

        if @requested_primary_key_name_supplied = 1
            and (@requested_primary_key_name is null or @existing_primary_key_name is null or @requested_primary_key_name <> @existing_primary_key_name)
            throw 50000, N'_create_table_validate_existing: primary-key name does not match the existing primary key.', 1;

        if @requested_primary_key_clustered_supplied = 1
            and @requested_primary_key_clustered <> @existing_primary_key_clustered
            throw 50000, N'_create_table_validate_existing: primary-key clustered setting does not match the existing primary key.', 1;

        if @requested_pad_index_supplied = 1
            and @requested_pad_index <> @existing_pad_index
            throw 50000, N'_create_table_validate_existing: primary-key pad_index option does not match the existing primary key.', 1;

        if @requested_ignore_dup_key_supplied = 1
            and @requested_ignore_dup_key <> @existing_ignore_dup_key
            throw 50000, N'_create_table_validate_existing: primary-key ignore_dup_key option does not match the existing primary key.', 1;

        if @requested_allow_row_locks_supplied = 1
            and @requested_allow_row_locks <> @existing_allow_row_locks
            throw 50000, N'_create_table_validate_existing: primary-key allow_row_locks option does not match the existing primary key.', 1;

        if @requested_allow_page_locks_supplied = 1
            and @requested_allow_page_locks <> @existing_allow_page_locks
            throw 50000, N'_create_table_validate_existing: primary-key allow_page_locks option does not match the existing primary key.', 1;

        if @requested_optimize_for_sequential_key_supplied = 1
            and @requested_optimize_for_sequential_key <> @existing_optimize_for_sequential_key
            throw 50000, N'_create_table_validate_existing: primary-key optimize_for_sequential_key option does not match the existing primary key.', 1;

        if @requested_statistics_norecompute_supplied = 1
            and @requested_statistics_norecompute <> @existing_statistics_norecompute
            throw 50000, N'_create_table_validate_existing: primary-key statistics_norecompute option does not match the existing primary key.', 1;

        if @requested_primary_key_filegroup_supplied = 1
            and
            (
                @requested_primary_key_filegroup is null
                or @existing_primary_key_filegroup is null
                or @requested_primary_key_filegroup <> @existing_primary_key_filegroup
            )
            throw 50000, N'_create_table_validate_existing: primary-key filegroup does not match the existing primary key.', 1;
    end;

    if @requested_data_filegroup_supplied = 1
        and
        (
            @requested_data_filegroup is null
            or @existing_data_filegroup is null
            or @requested_data_filegroup <> @existing_data_filegroup
        )
        throw 50000, N'_create_table_validate_existing: data filegroup does not match the existing table.', 1;

    if @requested_text_image_filegroup_supplied = 1
        and
        (
            @requested_text_image_filegroup is null
            or @existing_text_image_filegroup is null
            or @requested_text_image_filegroup <> @existing_text_image_filegroup
        )
        throw 50000, N'_create_table_validate_existing: textImage filegroup does not match the existing table.', 1;
end;
go
