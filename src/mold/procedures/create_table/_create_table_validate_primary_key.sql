-- Depends on: nothing
create or alter procedure $(SchemaName)._create_table_validate_primary_key
as
begin
    set nocount on;

    declare
        @primary_key_json nvarchar(max),
        @primary_key_type int,
        @primary_key_supplied bit,
        @columns_json nvarchar(max),
        @error_message nvarchar(2048),
        @is_defined bit = 0,
        @name sysname,
        @name_supplied bit = 0,
        @clustered bit = 1,
        @clustered_supplied bit = 0,
        @filegroup sysname,
        @filegroup_supplied bit = 0,
        @pad_index bit = 0,
        @pad_index_supplied bit = 0,
        @ignore_dup_key bit = 0,
        @ignore_dup_key_supplied bit = 0,
        @allow_row_locks bit = 1,
        @allow_row_locks_supplied bit = 0,
        @allow_page_locks bit = 1,
        @allow_page_locks_supplied bit = 0,
        @optimize_for_sequential_key bit = 0,
        @optimize_for_sequential_key_supplied bit = 0,
        @statistics_norecompute bit = 0,
        @statistics_norecompute_supplied bit = 0;

    if object_id(N'tempdb..#create_table_spec') is null
        throw 50000, N'_create_table_validate_primary_key: #create_table_spec does not exist.', 1;

    if object_id(N'tempdb..#create_table_columns') is null
        throw 50000, N'_create_table_validate_primary_key: #create_table_columns does not exist.', 1;

    if object_id(N'tempdb..#create_table_primary_key') is null
        throw 50000, N'_create_table_validate_primary_key: #create_table_primary_key does not exist.', 1;

    if object_id(N'tempdb..#create_table_primary_key_columns') is null
        throw 50000, N'_create_table_validate_primary_key: #create_table_primary_key_columns does not exist.', 1;

    if (select count(*) from #create_table_spec) <> 1
        throw 50000, N'_create_table_validate_primary_key: #create_table_spec must contain exactly one row.', 1;

    if exists (select 1 from #create_table_primary_key)
        throw 50000, N'_create_table_validate_primary_key: #create_table_primary_key must be empty.', 1;

    if exists (select 1 from #create_table_primary_key_columns)
        throw 50000, N'_create_table_validate_primary_key: #create_table_primary_key_columns must be empty.', 1;

    select
        @primary_key_json = [primary_key_json],
        @primary_key_type = [primary_key_type],
        @primary_key_supplied = [primary_key_supplied]
    from #create_table_spec;

    create table #create_table_primary_key_items
    (
        [ordinal]       int            not null,
        [name]          nvarchar(max)  null,
        [json_type]     int            not null
    );

    create table #create_table_primary_key_properties
    (
        [property_name]     nvarchar(4000)  not null,
        [property_value]   nvarchar(max)   null,
        [json_type]        int             not null
    );

    create table #create_table_primary_key_options
    (
        [property_name]     nvarchar(4000)  not null,
        [property_value]   nvarchar(max)   null,
        [json_type]        int             not null
    );

    if @primary_key_supplied = 1
    begin
        set @is_defined = 1;

        if @primary_key_json is null or @primary_key_type is null or @primary_key_type not in (1, 4, 5)
            throw 50000, N'_create_table_validate_primary_key: primaryKey must be a string, an array, or an object.', 1;

        if @primary_key_type = 1
        begin
            insert into #create_table_primary_key_items
            (
                [ordinal],
                [name],
                [json_type]
            )
            values
            (
                1,
                @primary_key_json,
                1
            );
        end;
        else if @primary_key_type = 4
        begin
            insert into #create_table_primary_key_items
            (
                [ordinal],
                [name],
                [json_type]
            )
            select
                convert(int, [key]) + 1,
                [value],
                [type]
            from openjson(@primary_key_json);
        end;
        else
        begin
            insert into #create_table_primary_key_properties
            (
                [property_name],
                [property_value],
                [json_type]
            )
            select
                [key],
                [value],
                [type]
            from openjson(@primary_key_json);

            if exists
            (
                select 1
                from #create_table_primary_key_properties
                group by [property_name] collate Latin1_General_100_BIN2
                having count(*) > 1
            )
                throw 50000, N'_create_table_validate_primary_key: duplicate primaryKey property.', 1;

            if exists
            (
                select 1
                from #create_table_primary_key_properties
                where [property_name] collate Latin1_General_100_BIN2 not in
                (
                    N'columns',
                    N'clustered',
                    N'filegroup',
                    N'name',
                    N'options'
                )
            )
                throw 50000, N'_create_table_validate_primary_key: unknown primaryKey property.', 1;

            if not exists
            (
                select 1
                from #create_table_primary_key_properties
                where [property_name] collate Latin1_General_100_BIN2 = N'columns'
            )
                throw 50000, N'_create_table_validate_primary_key: primaryKey.columns is required.', 1;

            if exists
            (
                select 1
                from #create_table_primary_key_properties
                where [property_name] collate Latin1_General_100_BIN2 = N'columns'
                    and [json_type] <> 4
            )
                throw 50000, N'_create_table_validate_primary_key: primaryKey.columns must be an array.', 1;

            declare @key_columns_json nvarchar(max);

            select @key_columns_json = [property_value]
            from #create_table_primary_key_properties
            where [property_name] collate Latin1_General_100_BIN2 = N'columns';

            insert into #create_table_primary_key_items
            (
                [ordinal],
                [name],
                [json_type]
            )
            select
                convert(int, [key]) + 1,
                [value],
                [type]
            from openjson(@key_columns_json);

            if exists
            (
                select 1
                from #create_table_primary_key_properties
                where [property_name] collate Latin1_General_100_BIN2 = N'clustered'
            )
            begin
                if exists
                (
                    select 1
                    from #create_table_primary_key_properties
                    where [property_name] collate Latin1_General_100_BIN2 = N'clustered'
                        and ([json_type] <> 3 or [property_value] not in (N'true', N'false'))
                )
                    throw 50000, N'_create_table_validate_primary_key: primaryKey.clustered must be a JSON boolean.', 1;

                select
                    @clustered = case when [property_value] = N'true' then 1 else 0 end,
                    @clustered_supplied = 1
                from #create_table_primary_key_properties
                where [property_name] collate Latin1_General_100_BIN2 = N'clustered';
            end;

            if exists
            (
                select 1
                from #create_table_primary_key_properties
                where [property_name] collate Latin1_General_100_BIN2 = N'filegroup'
            )
            begin
                if exists
                (
                    select 1
                    from #create_table_primary_key_properties
                    where [property_name] collate Latin1_General_100_BIN2 = N'filegroup'
                        and
                        (
                            [json_type] <> 1
                            or nullif(ltrim(rtrim([property_value])), N'') is null
                            or datalength([property_value]) > 256
                        )
                )
                    throw 50000, N'_create_table_validate_primary_key: primaryKey.filegroup must be a nonempty string of at most 128 characters.', 1;

                select
                    @filegroup = convert(sysname, [property_value]),
                    @filegroup_supplied = 1
                from #create_table_primary_key_properties
                where [property_name] collate Latin1_General_100_BIN2 = N'filegroup';
            end;

            if exists
            (
                select 1
                from #create_table_primary_key_properties
                where [property_name] collate Latin1_General_100_BIN2 = N'name'
            )
            begin
                if exists
                (
                    select 1
                    from #create_table_primary_key_properties
                    where [property_name] collate Latin1_General_100_BIN2 = N'name'
                        and
                        (
                            [json_type] <> 1
                            or nullif(ltrim(rtrim([property_value])), N'') is null
                            or datalength([property_value]) > 256
                        )
                )
                    throw 50000, N'_create_table_validate_primary_key: primaryKey.name must be a nonempty string of at most 128 characters.', 1;

                select
                    @name = convert(sysname, [property_value]),
                    @name_supplied = 1
                from #create_table_primary_key_properties
                where [property_name] collate Latin1_General_100_BIN2 = N'name';
            end;

            if exists
            (
                select 1
                from #create_table_primary_key_properties
                where [property_name] collate Latin1_General_100_BIN2 = N'options'
            )
            begin
                if exists
                (
                    select 1
                    from #create_table_primary_key_properties
                    where [property_name] collate Latin1_General_100_BIN2 = N'options'
                        and [json_type] <> 5
                )
                    throw 50000, N'_create_table_validate_primary_key: primaryKey.options must be an object.', 1;

                declare @options_json nvarchar(max);

                select @options_json = [property_value]
                from #create_table_primary_key_properties
                where [property_name] collate Latin1_General_100_BIN2 = N'options';

                insert into #create_table_primary_key_options
                (
                    [property_name],
                    [property_value],
                    [json_type]
                )
                select
                    [key],
                    [value],
                    [type]
                from openjson(@options_json);

                if exists
                (
                    select 1
                    from #create_table_primary_key_options
                    group by [property_name] collate Latin1_General_100_BIN2
                    having count(*) > 1
                )
                    throw 50000, N'_create_table_validate_primary_key: duplicate primaryKey option.', 1;

                if exists
                (
                    select 1
                    from #create_table_primary_key_options
                    where [property_name] collate Latin1_General_100_BIN2 not in
                    (
                        N'pad_index',
                        N'ignore_dup_key',
                        N'allow_row_locks',
                        N'allow_page_locks',
                        N'optimize_for_sequential_key',
                        N'statistics_norecompute'
                    )
                )
                    throw 50000, N'_create_table_validate_primary_key: unknown primaryKey option.', 1;

                if exists
                (
                    select 1
                    from #create_table_primary_key_options
                    where [json_type] <> 1
                        or lower([property_value]) not in (N'on', N'off')
                )
                    throw 50000, N'_create_table_validate_primary_key: primaryKey option values must be the strings "on" or "off".', 1;

                select @pad_index = case when lower([property_value]) in (N'on', N'true', N'1') then 1 else 0 end,
                    @pad_index_supplied = 1
                from #create_table_primary_key_options
                where [property_name] collate Latin1_General_100_BIN2 = N'pad_index';

                select @ignore_dup_key = case when lower([property_value]) in (N'on', N'true', N'1') then 1 else 0 end,
                    @ignore_dup_key_supplied = 1
                from #create_table_primary_key_options
                where [property_name] collate Latin1_General_100_BIN2 = N'ignore_dup_key';

                select @allow_row_locks = case when lower([property_value]) in (N'on', N'true', N'1') then 1 else 0 end,
                    @allow_row_locks_supplied = 1
                from #create_table_primary_key_options
                where [property_name] collate Latin1_General_100_BIN2 = N'allow_row_locks';

                select @allow_page_locks = case when lower([property_value]) in (N'on', N'true', N'1') then 1 else 0 end,
                    @allow_page_locks_supplied = 1
                from #create_table_primary_key_options
                where [property_name] collate Latin1_General_100_BIN2 = N'allow_page_locks';

                select @optimize_for_sequential_key = case when lower([property_value]) in (N'on', N'true', N'1') then 1 else 0 end,
                    @optimize_for_sequential_key_supplied = 1
                from #create_table_primary_key_options
                where [property_name] collate Latin1_General_100_BIN2 = N'optimize_for_sequential_key';

                select @statistics_norecompute = case when lower([property_value]) in (N'on', N'true', N'1') then 1 else 0 end,
                    @statistics_norecompute_supplied = 1
                from #create_table_primary_key_options
                where [property_name] collate Latin1_General_100_BIN2 = N'statistics_norecompute';
            end;
        end;

        if not exists (select 1 from #create_table_primary_key_items)
            throw 50000, N'_create_table_validate_primary_key: primaryKey columns must not be empty.', 1;

        if exists
        (
            select 1
            from #create_table_primary_key_items
            where [json_type] <> 1
                or nullif(ltrim(rtrim([name])), N'') is null
                or datalength([name]) > 256
        )
            throw 50000, N'_create_table_validate_primary_key: every primaryKey column reference must be a nonempty string of at most 128 characters.', 1;

        if exists
        (
            select 1
            from #create_table_primary_key_items
            group by [name]
            having count(*) > 1
        )
            throw 50000, N'_create_table_validate_primary_key: duplicate primaryKey column reference.', 1;

        if exists
        (
            select 1
            from #create_table_primary_key_items i
                left join #create_table_columns c
                    on c.[name] = i.[name]
            where c.[ordinal] is null
        )
            throw 50000, N'_create_table_validate_primary_key: a primaryKey column does not exist in columns.', 1;

        if exists
        (
            select 1
            from #create_table_primary_key_items i
                inner join #create_table_columns c
                    on c.[name] = i.[name]
            where c.[is_nullable] is null
                or c.[is_nullable] <> 0
        )
            throw 50000, N'_create_table_validate_primary_key: primaryKey columns must be non-nullable.', 1;
    end;

    insert into #create_table_primary_key
    (
        [is_defined],
        [name],
        [name_supplied],
        [clustered],
        [clustered_supplied],
        [filegroup],
        [filegroup_supplied],
        [pad_index],
        [pad_index_supplied],
        [ignore_dup_key],
        [ignore_dup_key_supplied],
        [allow_row_locks],
        [allow_row_locks_supplied],
        [allow_page_locks],
        [allow_page_locks_supplied],
        [optimize_for_sequential_key],
        [optimize_for_sequential_key_supplied],
        [statistics_norecompute],
        [statistics_norecompute_supplied]
    )
    values
    (
        @is_defined,
        @name,
        @name_supplied,
        @clustered,
        @clustered_supplied,
        @filegroup,
        @filegroup_supplied,
        @pad_index,
        @pad_index_supplied,
        @ignore_dup_key,
        @ignore_dup_key_supplied,
        @allow_row_locks,
        @allow_row_locks_supplied,
        @allow_page_locks,
        @allow_page_locks_supplied,
        @optimize_for_sequential_key,
        @optimize_for_sequential_key_supplied,
        @statistics_norecompute,
        @statistics_norecompute_supplied
    );

    insert into #create_table_primary_key_columns
    (
        [ordinal],
        [name]
    )
    select
        [ordinal],
        convert(sysname, [name])
    from #create_table_primary_key_items
    order by [ordinal];
end;
go
