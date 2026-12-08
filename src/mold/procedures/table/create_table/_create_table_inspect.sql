--
-- Depends on: nothing
create or alter procedure $(SchemaName)._create_table_inspect
as
begin
    set nocount on;

    declare
        @table_name nvarchar(776),
        @schema_name sysname,
        @resolved_table_name sysname,
        @schema_id int,
        @object_id int,
        @is_partitioned bit = 0,
        @data_space_id int,
        @lob_data_space_id int,
        @primary_key_index_id int;

    if object_id(N'tempdb..#create_table_spec') is null
        throw 50000, N'_create_table_inspect: #create_table_spec does not exist.', 1;

    if object_id(N'tempdb..#create_table_target') is null
        throw 50000, N'_create_table_inspect: #create_table_target does not exist.', 1;

    if object_id(N'tempdb..#create_table_existing_primary_key') is null
        throw 50000, N'_create_table_inspect: #create_table_existing_primary_key does not exist.', 1;

    if object_id(N'tempdb..#create_table_existing_primary_key_columns') is null
        throw 50000, N'_create_table_inspect: #create_table_existing_primary_key_columns does not exist.', 1;

    if object_id(N'tempdb..#create_table_existing_filegroups') is null
        throw 50000, N'_create_table_inspect: #create_table_existing_filegroups does not exist.', 1;

    if (select count(*) from #create_table_spec) <> 1
        throw 50000, N'_create_table_inspect: #create_table_spec must contain exactly one row.', 1;

    if exists (select 1 from #create_table_target)
        throw 50000, N'_create_table_inspect: #create_table_target must be empty.', 1;

    if exists (select 1 from #create_table_existing_primary_key)
        throw 50000, N'_create_table_inspect: #create_table_existing_primary_key must be empty.', 1;

    if exists (select 1 from #create_table_existing_primary_key_columns)
        throw 50000, N'_create_table_inspect: #create_table_existing_primary_key_columns must be empty.', 1;

    if exists (select 1 from #create_table_existing_filegroups)
        throw 50000, N'_create_table_inspect: #create_table_existing_filegroups must be empty.', 1;

    select @table_name = [table_name]
    from #create_table_spec;

    set @schema_name = parsename(@table_name, 2);
    set @resolved_table_name = parsename(@table_name, 1);

    if @table_name is null
        or @schema_name is null
        or @resolved_table_name is null
        or parsename(@table_name, 3) is not null
        or parsename(@table_name, 4) is not null
        throw 50000, N'_create_table_inspect: table name must be a valid two-part schema.table identifier.', 1;

    select @schema_id = [schema_id]
    from sys.schemas
    where [name] = @schema_name;

    if @schema_id is null
        throw 50000, N'_create_table_inspect: target schema does not exist.', 1;

    select @object_id = [object_id]
    from sys.tables
    where [schema_id] = @schema_id
        and [name] = @resolved_table_name;

    insert into #create_table_target
    (
        [exists],
        [object_id],
        [schema_name],
        [table_name],
        [is_partitioned]
    )
    values
    (
        case when @object_id is null then 0 else 1 end,
        @object_id,
        @schema_name,
        @resolved_table_name,
        0
    );

    if @object_id is null
        return;

    select
        @data_space_id = i.[data_space_id],
        @lob_data_space_id = t.[lob_data_space_id]
    from sys.tables t
        left join sys.indexes i
            on i.[object_id] = t.[object_id]
            and i.[index_id] in (0, 1)
    where t.[object_id] = @object_id;

    if exists
    (
        select 1
        from sys.indexes i
            inner join sys.data_spaces ds
                on ds.[data_space_id] = i.[data_space_id]
        where i.[object_id] = @object_id
            and ds.[type] = N'PS'
    )
        or exists
        (
            select 1
            from sys.data_spaces ds
            where ds.[data_space_id] = @lob_data_space_id
                and ds.[type] = N'PS'
        )
        set @is_partitioned = 1;

    update #create_table_target
    set [is_partitioned] = @is_partitioned;

    insert into #create_table_existing_filegroups
    (
        [data_filegroup],
        [text_image_filegroup]
    )
    select
        data_ds.[name],
        lob_ds.[name]
    from sys.tables t
        left join sys.data_spaces data_ds
            on data_ds.[data_space_id] = @data_space_id
            and data_ds.[type] = N'FG'
        left join sys.data_spaces lob_ds
            on lob_ds.[data_space_id] = t.[lob_data_space_id]
            and lob_ds.[type] = N'FG'
    where t.[object_id] = @object_id;

    select @primary_key_index_id = kc.[unique_index_id]
    from sys.key_constraints kc
    where kc.[parent_object_id] = @object_id
        and kc.[type] = N'PK';

    if @primary_key_index_id is null
    begin
        insert into #create_table_existing_primary_key
        (
            [is_defined],
            [name],
            [clustered],
            [pad_index],
            [ignore_dup_key],
            [allow_row_locks],
            [allow_page_locks],
            [optimize_for_sequential_key],
            [statistics_norecompute],
            [filegroup]
        )
        values (0, null, 1, 0, 0, 1, 1, 0, 0, null);

        return;
    end;

    declare @create_table_existing_primary_key_query nvarchar(max)

    set @create_table_existing_primary_key_query = N'
    insert into #create_table_existing_primary_key
        (
            [is_defined],
            [name],
            [clustered],
            [pad_index],
            [ignore_dup_key],
            [allow_row_locks],
            [allow_page_locks],
            [optimize_for_sequential_key],
            [statistics_norecompute],
            [filegroup]
        )
        select
            1,
            kc.[name],
            case when i.[type] = 1 then 1 else 0 end,
            i.[is_padded],
            i.[ignore_dup_key],
            i.[allow_row_locks],
            i.[allow_page_locks],
            ' + (case when $(SchemaName)._is_minimum_supported_server() = 1 then N'i.[optimize_for_sequential_key],' else N'0,' end) + N'
            coalesce(s.[no_recompute], 0),
            case when ds.[type] = N''FG'' then ds.[name] end
        from            sys.key_constraints kc
            inner join  sys.indexes         i   on i.[object_id] = kc.[parent_object_id] and i.[index_id] = kc.[unique_index_id]
            left  join  sys.stats           s   on s.[object_id] = i.[object_id] and s.[stats_id] = i.[index_id]
            left  join  sys.data_spaces     ds  on ds.[data_space_id] = i.[data_space_id]
        where kc.[parent_object_id] = @object_id and kc.[type] = N''PK''';

    exec sp_executesql @create_table_existing_primary_key_query, N'@object_id int', @object_id = @object_id;

    insert into #create_table_existing_primary_key_columns
    (
        [ordinal],
        [name]
    )
    select
        ic.[key_ordinal],
        c.[name]
    from sys.index_columns ic
        inner join sys.columns c
            on c.[object_id] = ic.[object_id]
            and c.[column_id] = ic.[column_id]
    where ic.[object_id] = @object_id
        and ic.[index_id] = @primary_key_index_id
        and ic.[key_ordinal] > 0;
end;
go
