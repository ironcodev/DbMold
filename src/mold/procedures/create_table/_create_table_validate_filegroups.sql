-- Depends on: nothing
create or alter procedure $(SchemaName)._create_table_validate_filegroups
as
begin
    set nocount on;

    declare
        @filegroups_json nvarchar(max),
        @filegroups_supplied bit,
        @data_filegroup sysname,
        @data_filegroup_supplied bit = 0,
        @text_image_filegroup sysname,
        @text_image_filegroup_supplied bit = 0,
        @primary_key_defined bit,
        @primary_key_clustered bit,
        @primary_key_filegroup sysname,
        @primary_key_filegroup_supplied bit;

    if object_id(N'tempdb..#create_table_spec') is null
        throw 50000, N'_create_table_validate_filegroups: #create_table_spec does not exist.', 1;

    if object_id(N'tempdb..#create_table_primary_key') is null
        throw 50000, N'_create_table_validate_filegroups: #create_table_primary_key does not exist.', 1;

    if object_id(N'tempdb..#create_table_filegroups') is null
        throw 50000, N'_create_table_validate_filegroups: #create_table_filegroups does not exist.', 1;

    if (select count(*) from #create_table_spec) <> 1
        throw 50000, N'_create_table_validate_filegroups: #create_table_spec must contain exactly one row.', 1;

    if (select count(*) from #create_table_primary_key) <> 1
        throw 50000, N'_create_table_validate_filegroups: #create_table_primary_key must contain exactly one row.', 1;

    if exists (select 1 from #create_table_filegroups)
        throw 50000, N'_create_table_validate_filegroups: #create_table_filegroups must be empty.', 1;

    select
        @filegroups_json = [filegroups_json],
        @filegroups_supplied = [filegroups_supplied]
    from #create_table_spec;

    select
        @primary_key_defined = [is_defined],
        @primary_key_clustered = [clustered],
        @primary_key_filegroup = [filegroup],
        @primary_key_filegroup_supplied = [filegroup_supplied]
    from #create_table_primary_key;

    create table #create_table_filegroup_properties
    (
        [property_name]     nvarchar(4000)  not null,
        [property_value]    nvarchar(max)   null,
        [json_type]         int             not null
    );

    if @filegroups_supplied = 1
    begin
        if @filegroups_json is null
            throw 50000, N'_create_table_validate_filegroups: filegroups must be a JSON object.', 1;

        if isjson(@filegroups_json) <> 1 or substring(ltrim(replace(replace(replace(@filegroups_json, nchar(9), N' '), nchar(10), N' '), nchar(13), N' ')), 1, 1) <> N'{'
            throw 50000, N'_create_table_validate_filegroups: filegroups must be a JSON object.', 1;

        insert into #create_table_filegroup_properties
        (
            [property_name],
            [property_value],
            [json_type]
        )
        select
            [key],
            [value],
            [type]
        from openjson(@filegroups_json);

        if exists
        (
            select 1
            from #create_table_filegroup_properties
            group by [property_name] collate Latin1_General_100_BIN2
            having count(*) > 1
        )
            throw 50000, N'_create_table_validate_filegroups: duplicate filegroups property.', 1;

        if exists
        (
            select 1
            from #create_table_filegroup_properties
            where [property_name] collate Latin1_General_100_BIN2 not in
            (
                N'data',
                N'textImage'
            )
        )
            throw 50000, N'_create_table_validate_filegroups: unknown filegroups property.', 1;

        if exists
        (
            select 1
            from #create_table_filegroup_properties
            where [json_type] <> 1
                or nullif(ltrim(rtrim([property_value])), N'') is null
                or datalength([property_value]) > 256
        )
            throw 50000, N'_create_table_validate_filegroups: filegroups.data and filegroups.textImage must be nonempty strings of at most 128 characters.', 1;

        select
            @data_filegroup = convert(sysname, [property_value]),
            @data_filegroup_supplied = 1
        from #create_table_filegroup_properties
        where [property_name] collate Latin1_General_100_BIN2 = N'data';

        select
            @text_image_filegroup = convert(sysname, [property_value]),
            @text_image_filegroup_supplied = 1
        from #create_table_filegroup_properties
        where [property_name] collate Latin1_General_100_BIN2 = N'textImage';
    end;
    else if @filegroups_json is not null
        throw 50000, N'_create_table_validate_filegroups: filegroups JSON is present but filegroups was not supplied.', 1;

    if @data_filegroup_supplied = 1
        and not exists
        (
            select 1
            from sys.filegroups
            where [name] = @data_filegroup
        )
        throw 50000, N'_create_table_validate_filegroups: unknown data filegroup.', 1;

    if @text_image_filegroup_supplied = 1
        and not exists
        (
            select 1
            from sys.filegroups
            where [name] = @text_image_filegroup
        )
        throw 50000, N'_create_table_validate_filegroups: unknown textImage filegroup.', 1;

    if @primary_key_defined = 1 and @primary_key_filegroup_supplied = 1
    begin
        if @primary_key_filegroup is null
            throw 50000, N'_create_table_validate_filegroups: primary-key filegroup is marked as supplied but is null.', 1;

        if not exists
        (
            select 1
            from sys.filegroups
            where [name] = @primary_key_filegroup
        )
            throw 50000, N'_create_table_validate_filegroups: unknown primary-key filegroup.', 1;
    end;

    if @primary_key_defined = 1
        and @primary_key_clustered = 1
        and @primary_key_filegroup_supplied = 1
        and @data_filegroup_supplied = 1
        and @primary_key_filegroup <> @data_filegroup
        throw 50000, N'_create_table_validate_filegroups: clustered primary-key filegroup must match the data filegroup when both are explicitly supplied.', 1;

    insert into #create_table_filegroups
    (
        [data_filegroup],
        [data_filegroup_supplied],
        [text_image_filegroup],
        [text_image_filegroup_supplied]
    )
    values
    (
        @data_filegroup,
        @data_filegroup_supplied,
        @text_image_filegroup,
        @text_image_filegroup_supplied
    );
end;
go
