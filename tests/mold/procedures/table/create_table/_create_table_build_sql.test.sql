create or alter proc dbo.create_table_build_sql_test_case
    @scenario sysname
as
begin
    set nocount on;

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
        [is_defined]                            bit         not null,
        [name]                                  sysname         null,
        [name_supplied]                         bit         not null,
        [clustered]                             bit         not null,
        [clustered_supplied]                    bit         not null,
        [filegroup]                             sysname         null,
        [filegroup_supplied]                    bit         not null,
        [pad_index]                             bit         not null,
        [pad_index_supplied]                    bit         not null,
        [ignore_dup_key]                        bit         not null,
        [ignore_dup_key_supplied]               bit         not null,
        [allow_row_locks]                       bit         not null,
        [allow_row_locks_supplied]              bit         not null,
        [allow_page_locks]                      bit         not null,
        [allow_page_locks_supplied]             bit         not null,
        [optimize_for_sequential_key]           bit         not null,
        [optimize_for_sequential_key_supplied]  bit         not null,
        [statistics_norecompute]                bit         not null,
        [statistics_norecompute_supplied]       bit         not null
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

    create table #create_table_sql
    (
        [sql]   nvarchar(max)   not null
    );

    -- Base scenario: a single int column, no primary key, default placement.
    insert into #create_table_spec
    (
        [dry_run], [timeout], [primary_key_supplied], [filegroups_supplied]
    )
    values (0, -1, 0, 0);

    insert into #create_table_target
    (
        [exists], [object_id], [schema_name], [table_name], [is_partitioned]
    )
    values (0, null, N'dbo', N'Widgets', 0);

    insert into #create_table_columns
    (
        [ordinal], [name], [type_declaration], [type_metadata_json], [is_nullable],
        [is_sparse], [identity_json], [default_expression], [default_name],
        [is_computed], [computed_expression], [computed_persisted], [column_spec_json]
    )
    values
    (
        1, N'Id', N'int', N'{"normalized_type":"int","byte_length":4,"system_type_id":56,"is_assembly_type":0}', 0,
        0, null, null, null,
        0, null, null, N'{}'
    );

    insert into #create_table_primary_key
    (
        [is_defined], [name], [name_supplied], [clustered], [clustered_supplied], [filegroup], [filegroup_supplied],
        [pad_index], [pad_index_supplied], [ignore_dup_key], [ignore_dup_key_supplied],
        [allow_row_locks], [allow_row_locks_supplied], [allow_page_locks], [allow_page_locks_supplied],
        [optimize_for_sequential_key], [optimize_for_sequential_key_supplied],
        [statistics_norecompute], [statistics_norecompute_supplied]
    )
    values
    (
        0, null, 0, 1, 0, null, 0,
        0, 0, 0, 0,
        1, 0, 1, 0,
        0, 0,
        0, 0
    );

    insert into #create_table_filegroups
    (
        [data_filegroup], [data_filegroup_supplied], [text_image_filegroup], [text_image_filegroup_supplied]
    )
    values (null, 0, null, 0);

    if @scenario = N'ordinary_attributes'
    begin
        update #create_table_target set [table_name] = N'Things';

        delete from #create_table_columns;

        insert into #create_table_columns
        (
            [ordinal], [name], [type_declaration], [type_metadata_json], [is_nullable],
            [is_sparse], [identity_json], [default_expression], [default_name],
            [is_computed], [computed_expression], [computed_persisted], [column_spec_json]
        )
        values
        (
            1, N'Id', N'int', N'{"normalized_type":"int","byte_length":4,"system_type_id":56,"is_assembly_type":0}', 0,
            0, N'{"seed":1,"increment":1}', null, null,
            0, null, null, N'{}'
        ),
        (
            2, N'Price', N'decimal(18,2)', N'{"normalized_type":"decimal(18,2)","byte_length":9,"system_type_id":106,"is_assembly_type":0}', 1,
            0, null, N'(0)', N'DF_Things_Price',
            0, null, null, N'{}'
        ),
        (
            3, N'Active', N'bit', N'{"normalized_type":"bit","byte_length":1,"system_type_id":104,"is_assembly_type":0}', 0,
            0, null, N'(1)', null,
            0, null, null, N'{}'
        ),
        (
            4, N'Qty', N'int', N'{"normalized_type":"int","byte_length":4,"system_type_id":56,"is_assembly_type":0}', 1,
            1, null, null, null,
            0, null, null, N'{}'
        ),
        (
            5, N'Total', null, null, null,
            0, null, null, null,
            1, N'[Price] * [Qty]', 1, N'{}'
        );
    end
    else if @scenario = N'primary_key_clustered'
    begin
        update #create_table_target
        set [schema_name] = N'sales',
            [table_name] = N'Products';

        delete from #create_table_columns;

        insert into #create_table_columns
        (
            [ordinal], [name], [type_declaration], [type_metadata_json], [is_nullable],
            [is_sparse], [identity_json], [default_expression], [default_name],
            [is_computed], [computed_expression], [computed_persisted], [column_spec_json]
        )
        values
        (
            1, N'Id', N'int', N'{"normalized_type":"int","byte_length":4,"system_type_id":56,"is_assembly_type":0}', 0,
            0, null, null, null,
            0, null, null, N'{}'
        ),
        (
            2, N'Notes', N'nvarchar(max)', N'{"normalized_type":"nvarchar(max)","byte_length":-1,"system_type_id":231,"is_assembly_type":0}', 1,
            0, null, null, null,
            0, null, null, N'{}'
        );

        update #create_table_primary_key
        set [is_defined] = 1,
            [name] = N'PK_Products',
            [name_supplied] = 1,
            [clustered] = 1,
            [clustered_supplied] = 1;

        insert into #create_table_primary_key_columns ([ordinal], [name])
        values (1, N'Id');

        update #create_table_filegroups
        set [data_filegroup] = N'FG_DATA',
            [data_filegroup_supplied] = 1,
            [text_image_filegroup] = N'FG_LOB',
            [text_image_filegroup_supplied] = 1;
    end
    else if @scenario = N'primary_key_nonclustered'
    begin
        update #create_table_target set [table_name] = N'Users';

        delete from #create_table_columns;

        insert into #create_table_columns
        (
            [ordinal], [name], [type_declaration], [type_metadata_json], [is_nullable],
            [is_sparse], [identity_json], [default_expression], [default_name],
            [is_computed], [computed_expression], [computed_persisted], [column_spec_json]
        )
        values
        (
            1, N'UserId', N'int', N'{"normalized_type":"int","byte_length":4,"system_type_id":56,"is_assembly_type":0}', 0,
            0, null, null, null,
            0, null, null, N'{}'
        ),
        (
            2, N'RoleId', N'int', N'{"normalized_type":"int","byte_length":4,"system_type_id":56,"is_assembly_type":0}', 0,
            0, null, null, null,
            0, null, null, N'{}'
        );

        update #create_table_primary_key
        set [is_defined] = 1,
            [clustered] = 0,
            [clustered_supplied] = 1;

        insert into #create_table_primary_key_columns ([ordinal], [name])
        values (1, N'UserId'), (2, N'RoleId');
    end
    else if @scenario = N'xml_lob'
    begin
        update #create_table_target set [table_name] = N'Docs';

        delete from #create_table_columns;

        insert into #create_table_columns
        (
            [ordinal], [name], [type_declaration], [type_metadata_json], [is_nullable],
            [is_sparse], [identity_json], [default_expression], [default_name],
            [is_computed], [computed_expression], [computed_persisted], [column_spec_json]
        )
        values
        (
            1, N'Id', N'int', N'{"normalized_type":"int","byte_length":4,"system_type_id":56,"is_assembly_type":0}', 0,
            0, null, null, null,
            0, null, null, N'{}'
        ),
        (
            2, N'Content', N'xml', N'{"normalized_type":"xml","byte_length":-1,"system_type_id":241,"is_assembly_type":0}', 1,
            0, null, null, null,
            0, null, null, N'{}'
        );
    end
    else if @scenario = N'spec_zero_rows'
    begin
        delete from #create_table_spec;
    end
    else if @scenario = N'columns_empty'
    begin
        delete from #create_table_columns;
    end
    else if @scenario = N'target_exists'
    begin
        update #create_table_target set [exists] = 1;
    end
    else if @scenario = N'pk_no_columns'
    begin
        update #create_table_primary_key set [is_defined] = 1;
    end
    else if @scenario = N'sql_not_empty'
    begin
        insert into #create_table_sql ([sql]) values (N'select 1;');
    end;

    exec $(SchemaName)._create_table_build_sql;

    declare @nl nvarchar(2) = char(13) + char(10);

    declare
        @actual nvarchar(max),
        @expected nvarchar(max),
        @equal bit;

    select @actual = [sql]
    from #create_table_sql;

    set @expected =
        case @scenario
            when N'single_column' then
                N'create table [dbo].[Widgets]' + @nl
              + N'(' + @nl
              + N'    [Id] int not null' + @nl
              + N')' + @nl
              + N'on [primary];'

            when N'ordinary_attributes' then
                N'create table [dbo].[Things]' + @nl
              + N'(' + @nl
              + N'    [Id] int IDENTITY(1,1) not null,' + @nl
              + N'    [Price] decimal(18,2) null constraint [DF_Things_Price] DEFAULT (0),' + @nl
              + N'    [Active] bit not null DEFAULT (1),' + @nl
              + N'    [Qty] int SPARSE null,' + @nl
              + N'    [Total] as ([Price] * [Qty]) PERSISTED' + @nl
              + N')' + @nl
              + N'on [primary];'

            when N'primary_key_clustered' then
                N'create table [sales].[Products]' + @nl
              + N'(' + @nl
              + N'    [Id] int not null,' + @nl
              + N'    [Notes] nvarchar(max) null,' + @nl
              + N'    constraint [PK_Products] primary key CLUSTERED ([Id]) with (PAD_INDEX = off, IGNORE_DUP_KEY = off, ALLOW_ROW_LOCKS = on, ALLOW_PAGE_LOCKS = on'
              + (case when $(SchemaName)._is_minimum_supported_server() = 1 then N', OPTIMIZE_FOR_SEQUENTIAL_KEY = off' else '' end)
              + ', STATISTICS_NORECOMPUTE = off)' + @nl
              + N')' + @nl
              + N'on [FG_DATA]' + @nl
              + N'TEXTIMAGE_ON [FG_LOB];'

            when N'primary_key_nonclustered' then
                N'create table [dbo].[Users]' + @nl
              + N'(' + @nl
              + N'    [UserId] int not null,' + @nl
              + N'    [RoleId] int not null,' + @nl
              + N'    primary key NONCLUSTERED ([UserId], [RoleId]) with (PAD_INDEX = off, IGNORE_DUP_KEY = off, ALLOW_ROW_LOCKS = on, ALLOW_PAGE_LOCKS = on'
              + (case when $(SchemaName)._is_minimum_supported_server() = 1 then N', OPTIMIZE_FOR_SEQUENTIAL_KEY = off' else '' end)
              + ', STATISTICS_NORECOMPUTE = off) on [primary]' + @nl
              + N')' + @nl
              + N'on [primary];'

            when N'xml_lob' then
                N'create table [dbo].[Docs]' + @nl
              + N'(' + @nl
              + N'    [Id] int not null,' + @nl
              + N'    [Content] xml null' + @nl
              + N')' + @nl
              + N'on [primary]' + @nl
              + N'TEXTIMAGE_ON [primary];'
        end;

    set @equal = $(SchemaName).string_equals(@actual, @expected, 1, '');

    exec Assert.Equals @equal, 1, 'generated SQL';
end
go

create or alter proc sstr.create_table_build_sql_single_column
as
begin
    exec dbo.create_table_build_sql_test_case N'single_column';
end
go

create or alter proc sstr.create_table_build_sql_ordinary_attributes
as
begin
    exec dbo.create_table_build_sql_test_case N'ordinary_attributes';
end
go

create or alter proc sstr.create_table_build_sql_primary_key_clustered
as
begin
    exec dbo.create_table_build_sql_test_case N'primary_key_clustered';
end
go

create or alter proc sstr.create_table_build_sql_primary_key_nonclustered
as
begin
    exec dbo.create_table_build_sql_test_case N'primary_key_nonclustered';
end
go

create or alter proc sstr.create_table_build_sql_xml_lob
as
begin
    exec dbo.create_table_build_sql_test_case N'xml_lob';
end
go

create or alter proc sstr.create_table_build_sql_missing_spec
as
begin
    declare @error int = 0;

    begin try
        exec $(SchemaName)._create_table_build_sql;
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000;
end
go

create or alter proc dbo.create_table_build_sql_spec_zero_rows_internal
as
begin
    exec dbo.create_table_build_sql_test_case N'spec_zero_rows';
end
go

create or alter proc sstr.create_table_build_sql_spec_zero_rows
as
begin
    exec Assert.Raises 'dbo.create_table_build_sql_spec_zero_rows_internal', 50000;
end
go

create or alter proc dbo.create_table_build_sql_columns_empty_internal
as
begin
    exec dbo.create_table_build_sql_test_case N'columns_empty';
end
go

create or alter proc sstr.create_table_build_sql_columns_empty
as
begin
    exec Assert.Raises 'dbo.create_table_build_sql_columns_empty_internal', 50000;
end
go

create or alter proc dbo.create_table_build_sql_target_exists_internal
as
begin
    exec dbo.create_table_build_sql_test_case N'target_exists';
end
go

create or alter proc sstr.create_table_build_sql_target_exists
as
begin
    exec Assert.Raises 'dbo.create_table_build_sql_target_exists_internal', 50000;
end
go

create or alter proc dbo.create_table_build_sql_pk_no_columns_internal
as
begin
    exec dbo.create_table_build_sql_test_case N'pk_no_columns';
end
go

create or alter proc sstr.create_table_build_sql_pk_no_columns
as
begin
    exec Assert.Raises 'dbo.create_table_build_sql_pk_no_columns_internal', 50000;
end
go

create or alter proc dbo.create_table_build_sql_sql_not_empty_internal
as
begin
    exec dbo.create_table_build_sql_test_case N'sql_not_empty';
end
go

create or alter proc sstr.create_table_build_sql_sql_not_empty
as
begin
    exec Assert.Raises 'dbo.create_table_build_sql_sql_not_empty_internal', 50000;
end
go
