-- =============================================
-- $(SchemaName)._create_table_build_sql
-- =============================================
-- SQL-generation helper for create_table (new / absent-table path).
--
-- Reads the normalized staging tables #create_table_spec,
-- #create_table_target, #create_table_columns, #create_table_primary_key,
-- #create_table_primary_key_columns, and #create_table_filegroups, then writes
-- exactly one complete create table statement (columns, primary key, and
-- applicable on / TEXTIMAGE_ON clauses) into #create_table_sql ([sql]).
--
-- It does not execute the generated statement, start or commit a transaction,
-- or acquire locks; those belong to the public create_table orchestrator.
--
-- Placement: data and text/image filegroups default to primary. TEXTIMAGE_ON
-- is emitted only when a column requires LOB storage (byte_length = -1,
-- system_type_id 34/35/99/241, or is_assembly_type = 1). A clustered primary
-- key shares the data filegroup; a nonclustered primary key is placed on its
-- explicit filegroup, or primary when omitted.
--
-- Depends on: nothing
-- =============================================
create or alter procedure $(SchemaName)._create_table_build_sql
as
begin
    set nocount on;

    declare
        @schema_name sysname,
        @table_name sysname,
        @target_exists bit,
        @pk_defined bit,
        @pk_name sysname,
        @pk_name_supplied bit,
        @pk_clustered bit,
        @pk_filegroup sysname,
        @pk_pad_index bit,
        @pk_ignore_dup_key bit,
        @pk_allow_row_locks bit,
        @pk_allow_page_locks bit,
        @pk_optimize_for_sequential_key bit,
        @pk_statistics_norecompute bit,
        @data_filegroup sysname,
        @text_image_filegroup sysname,
        @effective_data_filegroup sysname,
        @effective_text_image_filegroup sysname,
        @has_lob bit,
        @columns_list nvarchar(max),
        @pk_columns_list nvarchar(max),
        @pk_clause nvarchar(max),
        @textimage_clause nvarchar(max),
        @sql nvarchar(max);

    if object_id(N'tempdb..#create_table_spec') is null
        throw 50000, N'_create_table_build_sql: #create_table_spec does not exist.', 1;

    if object_id(N'tempdb..#create_table_target') is null
        throw 50000, N'_create_table_build_sql: #create_table_target does not exist.', 1;

    if object_id(N'tempdb..#create_table_columns') is null
        throw 50000, N'_create_table_build_sql: #create_table_columns does not exist.', 1;

    if object_id(N'tempdb..#create_table_primary_key') is null
        throw 50000, N'_create_table_build_sql: #create_table_primary_key does not exist.', 1;

    if object_id(N'tempdb..#create_table_primary_key_columns') is null
        throw 50000, N'_create_table_build_sql: #create_table_primary_key_columns does not exist.', 1;

    if object_id(N'tempdb..#create_table_filegroups') is null
        throw 50000, N'_create_table_build_sql: #create_table_filegroups does not exist.', 1;

    if object_id(N'tempdb..#create_table_sql') is null
        throw 50000, N'_create_table_build_sql: #create_table_sql does not exist.', 1;

    if (select count(*) from #create_table_spec) <> 1
        throw 50000, N'_create_table_build_sql: #create_table_spec must contain exactly one row.', 1;

    if (select count(*) from #create_table_target) <> 1
        throw 50000, N'_create_table_build_sql: #create_table_target must contain exactly one row.', 1;

    if (select count(*) from #create_table_primary_key) <> 1
        throw 50000, N'_create_table_build_sql: #create_table_primary_key must contain exactly one row.', 1;

    if (select count(*) from #create_table_filegroups) <> 1
        throw 50000, N'_create_table_build_sql: #create_table_filegroups must contain exactly one row.', 1;

    if not exists (select 1 from #create_table_columns)
        throw 50000, N'_create_table_build_sql: #create_table_columns must not be empty.', 1;

    if exists (select 1 from #create_table_sql)
        throw 50000, N'_create_table_build_sql: #create_table_sql must be empty.', 1;

    select
        @schema_name = [schema_name],
        @table_name = [table_name],
        @target_exists = [exists]
    from #create_table_target;

    if @target_exists = 1
        throw 50000, N'_create_table_build_sql: the target table already exists.', 1;

    select
        @pk_defined = [is_defined],
        @pk_name = [name],
        @pk_name_supplied = [name_supplied],
        @pk_clustered = [clustered],
        @pk_filegroup = [filegroup],
        @pk_pad_index = [pad_index],
        @pk_ignore_dup_key = [ignore_dup_key],
        @pk_allow_row_locks = [allow_row_locks],
        @pk_allow_page_locks = [allow_page_locks],
        @pk_optimize_for_sequential_key = [optimize_for_sequential_key],
        @pk_statistics_norecompute = [statistics_norecompute]
    from #create_table_primary_key;

    select
        @data_filegroup = [data_filegroup],
        @text_image_filegroup = [text_image_filegroup]
    from #create_table_filegroups;

    set @effective_data_filegroup = isnull(@data_filegroup, N'primary');
    set @effective_text_image_filegroup = isnull(@text_image_filegroup, N'primary');

    select @has_lob = case when exists
    (
        select 1
        from #create_table_columns
        where json_value([type_metadata_json], N'$.byte_length') = N'-1'
            or json_value([type_metadata_json], N'$.system_type_id') in (N'34', N'35', N'99', N'241')
            or json_value([type_metadata_json], N'$.is_assembly_type') = N'1'
    ) then 1 else 0 end;

    select
        @columns_list = string_agg([column_definition], N',' + char(13) + char(10) + N'    ') within group (order by [ordinal])
    from
    (
        select
            [ordinal],
            [column_definition] =
                convert(nvarchar(max),
                    quotename([name])
                    + case
                    when [is_computed] = 1 then
                        N' as (' + [computed_expression] + N')'
                        + case when [computed_persisted] = 1 then N' PERSISTED' else N'' end
                    else
                        N' ' + json_value([type_metadata_json], N'$.normalized_type')
                        + case
                            when [identity_json] is not null then
                                N' IDENTITY('
                                + convert(nvarchar(20), isnull(try_cast(json_value([identity_json], N'$.seed') as bigint), 1))
                                + N','
                                + convert(nvarchar(20), isnull(try_cast(json_value([identity_json], N'$.increment') as bigint), 1))
                                + N')'
                            else N''
                          end
                        + case when [is_sparse] = 1 then N' SPARSE' else N'' end
                        + case when [is_nullable] = 1 then N' null' else N' not null' end
                        + case
                            when [default_expression] is not null then
                                case
                                    when [default_name] is not null
                                        then N' constraint ' + quotename([default_name]) + N' DEFAULT ' + [default_expression]
                                    else N' DEFAULT ' + [default_expression]
                                end
                            else N''
                          end
                  end
                )
        from #create_table_columns
    ) d;

    set @pk_clause = N'';

    if @pk_defined = 1
    begin
        if not exists (select 1 from #create_table_primary_key_columns)
            throw 50000, N'_create_table_build_sql: primary key is defined but no key columns are present.', 1;

        select
            @pk_columns_list = string_agg(convert(nvarchar(max), quotename([name])), N', ') within group (order by [ordinal])
        from #create_table_primary_key_columns;

        set @pk_clause =
            N',' + char(13) + char(10) + N'    '
            + case when @pk_name_supplied = 1 then N'constraint ' + quotename(@pk_name) + N' ' else N'' end
            + N'primary key '
            + case when @pk_clustered = 1 then N'CLUSTERED' else N'NONCLUSTERED' end
            + N' (' + @pk_columns_list + N')'
            + N' with ('
            + N'PAD_INDEX = ' + case when @pk_pad_index = 1 then N'on' else N'off' end
            + N', IGNORE_DUP_KEY = ' + case when @pk_ignore_dup_key = 1 then N'on' else N'off' end
            + N', ALLOW_ROW_LOCKS = ' + case when @pk_allow_row_locks = 1 then N'on' else N'off' end
            + N', ALLOW_PAGE_LOCKS = ' + case when @pk_allow_page_locks = 1 then N'on' else N'off' end
            + case when $(SchemaName)._is_minimum_supported_server() = 1 then
            N', OPTIMIZE_FOR_SEQUENTIAL_KEY = ' + case when @pk_optimize_for_sequential_key = 1 then N'on' else N'off' end
            else '' end
            + N', STATISTICS_NORECOMPUTE = ' + case when @pk_statistics_norecompute = 1 then N'on' else N'off' end
            + N')'
            + case when @pk_clustered = 0 then N' on ' + quotename(isnull(@pk_filegroup, N'primary')) else N'' end;
    end;

    set @textimage_clause =
        case
            when @has_lob = 1
                then char(13) + char(10) + N'TEXTIMAGE_ON ' + quotename(@effective_text_image_filegroup)
            else N''
        end;

    set @sql =
        N'create table ' + quotename(@schema_name) + N'.' + quotename(@table_name)
        + char(13) + char(10) + N'('
        + char(13) + char(10) + N'    ' + @columns_list
        + @pk_clause
        + char(13) + char(10) + N')'
        + char(13) + char(10) + N'on ' + quotename(@effective_data_filegroup)
        + @textimage_clause
        + N';';

    insert into #create_table_sql ([sql])
    values (@sql);
end;
go
