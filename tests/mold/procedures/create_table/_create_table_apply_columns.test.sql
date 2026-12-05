create or alter proc sstr.create_table_apply_columns_add_and_match
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).create_table_apply_columns_add_match', N'U') is not null
        drop table $(SchemaName).create_table_apply_columns_add_match;

    create table $(SchemaName).create_table_apply_columns_add_match
    (
        [Id] int not null,
        [Name] nvarchar(100) null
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

    create table #create_table_apply_results
    (
        [ordinal]   int            not null,
        [status]    nvarchar(20)   not null,
        [detail]    nvarchar(max)  null
    );

    insert into #create_table_spec ([dry_run], [timeout], [primary_key_supplied], [filegroups_supplied])
    values (0, -1, 0, 0);

    insert into #create_table_target ([exists], [object_id], [schema_name], [table_name], [is_partitioned])
    values (1, null, N'$(SchemaName)', N'create_table_apply_columns_add_match', 0);

    insert into #create_table_columns ([ordinal], [name], [is_sparse], [is_computed], [column_spec_json])
    values
    (1, N'Id', 0, 0, N'{"name":"Id","type":"int"}'),
    (2, N'Name', 0, 0, N'{"name":"Name","type":"nvarchar(100)","nullable":true}'),
    (3, N'Price', 0, 0, N'{"name":"Price","type":"decimal(18,2)","nullable":true}');

    exec $(SchemaName)._create_table_apply_columns;

    declare
        @result_count int,
        @status1 nvarchar(20),
        @status2 nvarchar(20),
        @status3 nvarchar(20),
        @price_exists bit;

    select @result_count = count(*) from #create_table_apply_results;
    select @status1 = [status] from #create_table_apply_results where [ordinal] = 1;
    select @status2 = [status] from #create_table_apply_results where [ordinal] = 2;
    select @status3 = [status] from #create_table_apply_results where [ordinal] = 3;

    exec Assert.Equals @result_count, 3, 'result count';
    exec Assert.Equals @status1, N'ALTERED', 'Id status';
    exec Assert.Equals @status2, N'ALTERED', 'Name status';
    exec Assert.Equals @status3, N'CREATED', 'Price status';

    set @price_exists = $(SchemaName).column_exists(N'$(SchemaName).create_table_apply_columns_add_match.Price');

    exec Assert.Equals @price_exists, 1, 'Price column added';

    drop table $(SchemaName).create_table_apply_columns_add_match;
end
GO

create or alter proc sstr.create_table_apply_columns_dry_run
as
begin
    set nocount on;

    if object_id(N'$(SchemaName).create_table_apply_columns_dry_run', N'U') is not null
        drop table $(SchemaName).create_table_apply_columns_dry_run;

    create table $(SchemaName).create_table_apply_columns_dry_run
    (
        [Id] int not null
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

    create table #create_table_apply_results
    (
        [ordinal]   int            not null,
        [status]    nvarchar(20)   not null,
        [detail]    nvarchar(max)  null
    );

    insert into #create_table_spec ([dry_run], [timeout], [primary_key_supplied], [filegroups_supplied])
    values (1, -1, 0, 0);

    insert into #create_table_target ([exists], [object_id], [schema_name], [table_name], [is_partitioned])
    values (1, null, N'$(SchemaName)', N'create_table_apply_columns_dry_run', 0);

    insert into #create_table_columns ([ordinal], [name], [is_sparse], [is_computed], [column_spec_json])
    values (1, N'Price', 0, 0, N'{"name":"Price","type":"decimal(18,2)","nullable":true}');

    exec $(SchemaName)._create_table_apply_columns;

    declare
        @result_count int,
        @status nvarchar(20),
        @price_exists bit;

    select @result_count = count(*) from #create_table_apply_results;
    select @status = [status] from #create_table_apply_results;

    exec Assert.Equals @result_count, 1, 'result count';
    exec Assert.Equals @status, N'DRY RUN', 'dry run status';

    set @price_exists = $(SchemaName).column_exists(N'$(SchemaName).create_table_apply_columns_dry_run.Price');

    exec Assert.Equals @price_exists, 0, 'Price column not added in dry run';

    drop table $(SchemaName).create_table_apply_columns_dry_run;
end
GO

create or alter proc dbo.create_table_apply_columns_test_case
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

    create table #create_table_apply_results
    (
        [ordinal]   int            not null,
        [status]    nvarchar(20)   not null,
        [detail]    nvarchar(max)  null
    );

    insert into #create_table_spec ([dry_run], [timeout], [primary_key_supplied], [filegroups_supplied])
    values (0, -1, 0, 0);

    insert into #create_table_target ([exists], [object_id], [schema_name], [table_name], [is_partitioned])
    values (1, null, N'$(SchemaName)', N'create_table_apply_columns_negative', 0);

    insert into #create_table_columns ([ordinal], [name], [is_sparse], [is_computed], [column_spec_json])
    values (1, N'X', 0, 0, N'{"name":"X","type":"int"}');

    if @scenario = N'columns_empty'
    begin
        delete from #create_table_columns;
    end
    else if @scenario = N'target_missing'
    begin
        update #create_table_target set [exists] = 0;
    end
    else if @scenario = N'results_not_empty'
    begin
        insert into #create_table_apply_results ([ordinal], [status], [detail])
        values (1, N'CREATED', N'x');
    end;

    exec $(SchemaName)._create_table_apply_columns;
end
GO

create or alter proc sstr.create_table_apply_columns_missing_columns_table
as
begin
    declare @error int = 0;

    begin try
        exec $(SchemaName)._create_table_apply_columns;
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000;
end
GO

create or alter proc dbo.create_table_apply_columns_columns_empty_internal
as
begin
    exec dbo.create_table_apply_columns_test_case N'columns_empty';
end
GO

create or alter proc sstr.create_table_apply_columns_columns_empty
as
begin
    exec Assert.Raises 'dbo.create_table_apply_columns_columns_empty_internal', 50000;
end
GO

create or alter proc dbo.create_table_apply_columns_target_missing_internal
as
begin
    exec dbo.create_table_apply_columns_test_case N'target_missing';
end
GO

create or alter proc sstr.create_table_apply_columns_target_missing
as
begin
    exec Assert.Raises 'dbo.create_table_apply_columns_target_missing_internal', 50000;
end
GO

create or alter proc dbo.create_table_apply_columns_results_not_empty_internal
as
begin
    exec dbo.create_table_apply_columns_test_case N'results_not_empty';
end
GO

create or alter proc sstr.create_table_apply_columns_results_not_empty
as
begin
    exec Assert.Raises 'dbo.create_table_apply_columns_results_not_empty_internal', 50000;
end
GO
