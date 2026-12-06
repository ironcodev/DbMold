create or alter proc sstr.create_table_validate_primary_key_normalization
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

    create table #create_table_columns
    (
        [ordinal]                 int            not null,
        [name]                    sysname        not null,
        [type_declaration]        nvarchar(4000) null,
        [type_metadata_json]      nvarchar(max)  null,
        [is_nullable]             bit            null,
        [is_sparse]               bit            not null,
        [identity_json]           nvarchar(max)  null,
        [default_expression]      nvarchar(max)  null,
        [default_name]            sysname        null,
        [is_computed]             bit            not null,
        [computed_expression]     nvarchar(max)  null,
        [computed_persisted]      bit            null,
        [column_spec_json]        nvarchar(max)  not null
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

    insert into #create_table_columns
    (
        [ordinal], [name], [type_declaration], [type_metadata_json], [is_nullable], [is_sparse],
        [identity_json], [default_expression], [default_name], [is_computed], [computed_expression],
        [computed_persisted], [column_spec_json]
    )
    values
        (1, N'Id', N'int', null, 0, 0, null, null, null, 0, null, null, N'{"name":"Id","type":"int"}'),
        (2, N'UserId', N'int', null, 0, 0, null, null, null, 0, null, null, N'{"name":"UserId","type":"int"}'),
        (3, N'RoleId', N'int', null, 0, 0, null, null, null, 0, null, null, N'{"name":"RoleId","type":"int"}'),
        (4, N'NullableId', N'int', null, 1, 0, null, null, null, 0, null, null, N'{"name":"NullableId","type":"int","nullable":true}'),
        (5, N'ComputedId', null, null, null, 0, null, null, null, 1, N'Id + 1', 0, N'{"name":"ComputedId","computed":{"expression":"Id + 1"}}');

    insert into #create_table_spec
    (
        [primary_key_json], [primary_key_type], [dry_run], [timeout], [primary_key_supplied], [filegroups_supplied]
    )
    values (N'Id', 1, 0, -1, 1, 0);

    exec $(SchemaName)._create_table_validate_primary_key;

    declare
        @actual bit,
        @actual_name sysname,
        @actual_filegroup sysname,
        @actual_int int;

    select
        @actual = [is_defined],
        @actual_name = [name],
        @actual_filegroup = [filegroup]
    from #create_table_primary_key;

    exec Assert.Equals @actual, 1, 'string form defines primary key';
    exec Assert.Equals @actual_name, null, 'omitted name';
    exec Assert.Equals @actual_filegroup, null, 'omitted filegroup';

    select @actual_int = count(*) from #create_table_primary_key_columns;
    exec Assert.Equals @actual_int, 1, 'single key column count';

    select @actual_int = [ordinal]
    from #create_table_primary_key_columns;
    exec Assert.Equals @actual_int, 1, 'single key column ordinal';

    delete from #create_table_primary_key;
    delete from #create_table_primary_key_columns;
    update #create_table_spec
    set [primary_key_json] = N'["UserId", "RoleId"]',
        [primary_key_type] = 4;

    exec $(SchemaName)._create_table_validate_primary_key;

    select @actual_int = count(*) from #create_table_primary_key_columns;
    exec Assert.Equals @actual_int, 2, 'composite key column count';

    select @actual_int = [ordinal]
    from #create_table_primary_key_columns
    where [name] = N'UserId';
    exec Assert.Equals @actual_int, 1, 'UserId key order';

    select @actual_int = [ordinal]
    from #create_table_primary_key_columns
    where [name] = N'RoleId';
    exec Assert.Equals @actual_int, 2, 'RoleId key order';

    delete from #create_table_primary_key;
    delete from #create_table_primary_key_columns;
    update #create_table_spec
    set [primary_key_json] = N'{
        "columns": ["UserId", "RoleId"],
        "clustered": false,
        "filegroup": "INDEXES",
        "name": "PK_Users_Roles",
        "options": {
            "pad_index": "on",
            "ignore_dup_key": "on",
            "allow_row_locks": "off",
            "allow_page_locks": "off",
            "optimize_for_sequential_key": "on",
            "statistics_norecompute": "on"
        }
    }',
        [primary_key_type] = 5;

    exec $(SchemaName)._create_table_validate_primary_key;

    declare
        @name sysname,
        @filegroup sysname,
        @clustered bit,
        @pad_index bit,
        @ignore_dup_key bit,
        @allow_row_locks bit,
        @allow_page_locks bit,
        @optimize_for_sequential_key bit,
        @statistics_norecompute bit;

    select
        @name = [name],
        @filegroup = [filegroup],
        @clustered = [clustered],
        @pad_index = [pad_index],
        @ignore_dup_key = [ignore_dup_key],
        @allow_row_locks = [allow_row_locks],
        @allow_page_locks = [allow_page_locks],
        @optimize_for_sequential_key = [optimize_for_sequential_key],
        @statistics_norecompute = [statistics_norecompute]
    from #create_table_primary_key;

    exec Assert.Equals @name, N'PK_Users_Roles', 'constraint name';
    exec Assert.Equals @filegroup, N'INDEXES', 'filegroup';
    exec Assert.Equals @clustered, 0, 'clustered';
    exec Assert.Equals @pad_index, 1, 'pad_index';
    exec Assert.Equals @ignore_dup_key, 1, 'ignore_dup_key';
    exec Assert.Equals @allow_row_locks, 0, 'allow_row_locks';
    exec Assert.Equals @allow_page_locks, 0, 'allow_page_locks';
    exec Assert.Equals @optimize_for_sequential_key, 1, 'optimize_for_sequential_key';
    exec Assert.Equals @statistics_norecompute, 1, 'statistics_norecompute';

    select @actual = [name_supplied] from #create_table_primary_key;
    exec Assert.Equals @actual, 1, 'name supplied';
    select @actual = [clustered_supplied] from #create_table_primary_key;
    exec Assert.Equals @actual, 1, 'clustered supplied';
    select @actual = [filegroup_supplied] from #create_table_primary_key;
    exec Assert.Equals @actual, 1, 'filegroup supplied';
    select @actual = [pad_index_supplied] from #create_table_primary_key;
    exec Assert.Equals @actual, 1, 'pad_index supplied';
    select @actual = [ignore_dup_key_supplied] from #create_table_primary_key;
    exec Assert.Equals @actual, 1, 'ignore_dup_key supplied';
    select @actual = [allow_row_locks_supplied] from #create_table_primary_key;
    exec Assert.Equals @actual, 1, 'allow_row_locks supplied';
    select @actual = [allow_page_locks_supplied] from #create_table_primary_key;
    exec Assert.Equals @actual, 1, 'allow_page_locks supplied';
    select @actual = [optimize_for_sequential_key_supplied] from #create_table_primary_key;
    exec Assert.Equals @actual, 1, 'optimize_for_sequential_key supplied';
    select @actual = [statistics_norecompute_supplied] from #create_table_primary_key;
    exec Assert.Equals @actual, 1, 'statistics_norecompute supplied';

    delete from #create_table_primary_key;
    delete from #create_table_primary_key_columns;
    update #create_table_spec
    set [primary_key_json] = N'{"columns":["Id"]}',
        [primary_key_type] = 5;

    exec $(SchemaName)._create_table_validate_primary_key;

    select
        @clustered = [clustered],
        @pad_index = [pad_index],
        @ignore_dup_key = [ignore_dup_key],
        @allow_row_locks = [allow_row_locks],
        @allow_page_locks = [allow_page_locks],
        @optimize_for_sequential_key = [optimize_for_sequential_key],
        @statistics_norecompute = [statistics_norecompute]
    from #create_table_primary_key;

    exec Assert.Equals @clustered, 1, 'default clustered';
    exec Assert.Equals @pad_index, 0, 'default pad_index';
    exec Assert.Equals @ignore_dup_key, 0, 'default ignore_dup_key';
    exec Assert.Equals @allow_row_locks, 1, 'default allow_row_locks';
    exec Assert.Equals @allow_page_locks, 1, 'default allow_page_locks';
    exec Assert.Equals @optimize_for_sequential_key, 0, 'default optimize_for_sequential_key';
    exec Assert.Equals @statistics_norecompute, 0, 'default statistics_norecompute';

    select @actual = [clustered_supplied] from #create_table_primary_key;
    exec Assert.Equals @actual, 0, 'default clustered not supplied';
    select @actual = [pad_index_supplied] from #create_table_primary_key;
    exec Assert.Equals @actual, 0, 'default pad_index not supplied';

    delete from #create_table_primary_key;
    delete from #create_table_primary_key_columns;
    update #create_table_spec
    set [primary_key_json] = null,
        [primary_key_type] = null,
        [primary_key_supplied] = 0;

    exec $(SchemaName)._create_table_validate_primary_key;

    select @actual = [is_defined] from #create_table_primary_key;
    exec Assert.Equals @actual, 0, 'missing primaryKey is normalized';

    select @actual_int = count(*) from #create_table_primary_key_columns;
    exec Assert.Equals @actual_int, 0, 'missing primaryKey has no key columns';
end
go


create or alter proc dbo.create_table_validate_primary_key_test_case
    @primary_key_json nvarchar(max),
    @primary_key_type int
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

    create table #create_table_columns
    (
        [ordinal]                 int            not null,
        [name]                    sysname        not null,
        [type_declaration]        nvarchar(4000) null,
        [type_metadata_json]      nvarchar(max)  null,
        [is_nullable]             bit            null,
        [is_sparse]               bit            not null,
        [identity_json]           nvarchar(max)  null,
        [default_expression]      nvarchar(max)  null,
        [default_name]            sysname        null,
        [is_computed]             bit            not null,
        [computed_expression]     nvarchar(max)  null,
        [computed_persisted]      bit            null,
        [column_spec_json]        nvarchar(max)  not null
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

    insert into #create_table_columns
    (
        [ordinal], [name], [type_declaration], [type_metadata_json], [is_nullable], [is_sparse],
        [identity_json], [default_expression], [default_name], [is_computed], [computed_expression],
        [computed_persisted], [column_spec_json]
    )
    values
        (1, N'Id', N'int', null, 0, 0, null, null, null, 0, null, null, N'{"name":"Id","type":"int"}'),
        (2, N'UserId', N'int', null, 0, 0, null, null, null, 0, null, null, N'{"name":"UserId","type":"int"}'),
        (3, N'RoleId', N'int', null, 0, 0, null, null, null, 0, null, null, N'{"name":"RoleId","type":"int"}'),
        (4, N'NullableId', N'int', null, 1, 0, null, null, null, 0, null, null, N'{"name":"NullableId","type":"int","nullable":true}'),
        (5, N'ComputedId', null, null, null, 0, null, null, null, 1, N'Id + 1', 0, N'{"name":"ComputedId","computed":{"expression":"Id + 1"}}');

    insert into #create_table_spec
    (
        [primary_key_json], [primary_key_type], [dry_run], [timeout], [primary_key_supplied], [filegroups_supplied]
    )
    values (@primary_key_json, @primary_key_type, 0, -1, 1, 0);

    exec $(SchemaName)._create_table_validate_primary_key;
end
go

create or alter proc dbo.create_table_validate_primary_key_invalid_type_internal
as
begin
    exec dbo.create_table_validate_primary_key_test_case null, 2;
end
go

create or alter proc sstr.create_table_validate_primary_key_invalid_type
as
begin
    exec Assert.Raises 'dbo.create_table_validate_primary_key_invalid_type_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_primary_key_null_definition_internal
as
begin
    exec dbo.create_table_validate_primary_key_test_case null, 0;
end
go

create or alter proc sstr.create_table_validate_primary_key_null_definition
as
begin
    exec Assert.Raises 'dbo.create_table_validate_primary_key_null_definition_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_primary_key_empty_array_internal
as
begin
    exec dbo.create_table_validate_primary_key_test_case N'[]', 4;
end
go

create or alter proc sstr.create_table_validate_primary_key_empty_array
as
begin
    exec Assert.Raises 'dbo.create_table_validate_primary_key_empty_array_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_primary_key_non_string_column_internal
as
begin
    exec dbo.create_table_validate_primary_key_test_case N'[1]', 4;
end
go

create or alter proc sstr.create_table_validate_primary_key_non_string_column
as
begin
    exec Assert.Raises 'dbo.create_table_validate_primary_key_non_string_column_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_primary_key_missing_columns_internal
as
begin
    exec dbo.create_table_validate_primary_key_test_case N'{}', 5;
end
go

create or alter proc sstr.create_table_validate_primary_key_missing_columns
as
begin
    exec Assert.Raises 'dbo.create_table_validate_primary_key_missing_columns_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_primary_key_columns_not_array_internal
as
begin
    exec dbo.create_table_validate_primary_key_test_case N'{"columns":"Id"}', 5;
end
go

create or alter proc sstr.create_table_validate_primary_key_columns_not_array
as
begin
    exec Assert.Raises 'dbo.create_table_validate_primary_key_columns_not_array_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_primary_key_unknown_property_internal
as
begin
    exec dbo.create_table_validate_primary_key_test_case N'{"columns":["Id"],"unknown":true}', 5;
end
go

create or alter proc sstr.create_table_validate_primary_key_unknown_property
as
begin
    exec Assert.Raises 'dbo.create_table_validate_primary_key_unknown_property_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_primary_key_duplicate_property_internal
as
begin
    exec dbo.create_table_validate_primary_key_test_case N'{"columns":["Id"],"columns":["UserId"]}', 5;
end
go

create or alter proc sstr.create_table_validate_primary_key_duplicate_property
as
begin
    exec Assert.Raises 'dbo.create_table_validate_primary_key_duplicate_property_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_primary_key_duplicate_column_internal
as
begin
    exec dbo.create_table_validate_primary_key_test_case N'["Id","Id"]', 4;
end
go

create or alter proc sstr.create_table_validate_primary_key_duplicate_column
as
begin
    exec Assert.Raises 'dbo.create_table_validate_primary_key_duplicate_column_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_primary_key_unknown_column_internal
as
begin
    exec dbo.create_table_validate_primary_key_test_case N'"Missing"', 1;
end
go

create or alter proc sstr.create_table_validate_primary_key_unknown_column
as
begin
    exec Assert.Raises 'dbo.create_table_validate_primary_key_unknown_column_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_primary_key_nullable_column_internal
as
begin
    exec dbo.create_table_validate_primary_key_test_case N'"NullableId"', 1;
end
go

create or alter proc sstr.create_table_validate_primary_key_nullable_column
as
begin
    exec Assert.Raises 'dbo.create_table_validate_primary_key_nullable_column_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_primary_key_computed_column_internal
as
begin
    exec dbo.create_table_validate_primary_key_test_case N'"ComputedId"', 1;
end
go

create or alter proc sstr.create_table_validate_primary_key_computed_column
as
begin
    exec Assert.Raises 'dbo.create_table_validate_primary_key_computed_column_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_primary_key_invalid_clustered_internal
as
begin
    exec dbo.create_table_validate_primary_key_test_case N'{"columns":["Id"],"clustered":"true"}', 5;
end
go

create or alter proc sstr.create_table_validate_primary_key_invalid_clustered
as
begin
    exec Assert.Raises 'dbo.create_table_validate_primary_key_invalid_clustered_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_primary_key_invalid_filegroup_type_internal
as
begin
    exec dbo.create_table_validate_primary_key_test_case N'{"columns":["Id"],"filegroup":true}', 5;
end
go

create or alter proc sstr.create_table_validate_primary_key_invalid_filegroup_type
as
begin
    exec Assert.Raises 'dbo.create_table_validate_primary_key_invalid_filegroup_type_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_primary_key_empty_filegroup_internal
as
begin
    exec dbo.create_table_validate_primary_key_test_case N'{"columns":["Id"],"filegroup":"  "}', 5;
end
go

create or alter proc sstr.create_table_validate_primary_key_empty_filegroup
as
begin
    exec Assert.Raises 'dbo.create_table_validate_primary_key_empty_filegroup_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_primary_key_invalid_name_internal
as
begin
    exec dbo.create_table_validate_primary_key_test_case N'{"columns":["Id"],"name":"  "}', 5;
end
go

create or alter proc sstr.create_table_validate_primary_key_invalid_name
as
begin
    exec Assert.Raises 'dbo.create_table_validate_primary_key_invalid_name_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_primary_key_options_not_object_internal
as
begin
    exec dbo.create_table_validate_primary_key_test_case N'{"columns":["Id"],"options":[]}', 5;
end
go

create or alter proc sstr.create_table_validate_primary_key_options_not_object
as
begin
    exec Assert.Raises 'dbo.create_table_validate_primary_key_options_not_object_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_primary_key_unknown_option_internal
as
begin
    exec dbo.create_table_validate_primary_key_test_case N'{"columns":["Id"],"options":{"fill_factor":"90"}}', 5;
end
go

create or alter proc sstr.create_table_validate_primary_key_unknown_option
as
begin
    exec Assert.Raises 'dbo.create_table_validate_primary_key_unknown_option_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_primary_key_duplicate_option_internal
as
begin
    exec dbo.create_table_validate_primary_key_test_case N'{"columns":["Id"],"options":{"pad_index":"on","pad_index":"off"}}', 5;
end
go

create or alter proc sstr.create_table_validate_primary_key_duplicate_option
as
begin
    exec Assert.Raises 'dbo.create_table_validate_primary_key_duplicate_option_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_primary_key_invalid_option_value_internal
as
begin
    exec dbo.create_table_validate_primary_key_test_case N'{"columns":["Id"],"options":{"pad_index":"yes"}}', 5;
end
go

create or alter proc sstr.create_table_validate_primary_key_invalid_option_value
as
begin
    exec Assert.Raises 'dbo.create_table_validate_primary_key_invalid_option_value_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_primary_key_invalid_option_type_internal
as
begin
    exec dbo.create_table_validate_primary_key_test_case N'{"columns":["Id"],"options":{"pad_index":true}}', 5;
end
go

create or alter proc sstr.create_table_validate_primary_key_invalid_option_type
as
begin
    exec Assert.Raises 'dbo.create_table_validate_primary_key_invalid_option_type_internal', 50000;
end
go

create or alter proc dbo.create_table_validate_primary_key_empty_object_columns_internal
as
begin
    exec dbo.create_table_validate_primary_key_test_case N'{"columns":[]}', 5;
end
go

create or alter proc sstr.create_table_validate_primary_key_empty_object_columns
as
begin
    exec Assert.Raises 'dbo.create_table_validate_primary_key_empty_object_columns_internal', 50000;
end
go
