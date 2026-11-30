create or alter procedure $(SchemaName)._create_table_apply_columns
as
begin
    set nocount on;

    declare
        @schema_name sysname,
        @table_name sysname,
        @target_exists bit,
        @dry_run bit,
        @timeout int,
        @full_table nvarchar(258),
        @last_ordinal int = 0,
        @next_ordinal int,
        @column_spec_json nvarchar(max),
        @create_column_spec nvarchar(max);

    if object_id(N'tempdb..#create_table_spec') is null
        throw 50000, N'_create_table_apply_columns: #create_table_spec does not exist.', 1;

    if object_id(N'tempdb..#create_table_target') is null
        throw 50000, N'_create_table_apply_columns: #create_table_target does not exist.', 1;

    if object_id(N'tempdb..#create_table_columns') is null
        throw 50000, N'_create_table_apply_columns: #create_table_columns does not exist.', 1;

    if object_id(N'tempdb..#create_table_apply_results') is null
        throw 50000, N'_create_table_apply_columns: #create_table_apply_results does not exist.', 1;

    if (select count(*) from #create_table_spec) <> 1
        throw 50000, N'_create_table_apply_columns: #create_table_spec must contain exactly one row.', 1;

    if (select count(*) from #create_table_target) <> 1
        throw 50000, N'_create_table_apply_columns: #create_table_target must contain exactly one row.', 1;

    if not exists (select 1 from #create_table_columns)
        throw 50000, N'_create_table_apply_columns: #create_table_columns must not be empty.', 1;

    if exists (select 1 from #create_table_apply_results)
        throw 50000, N'_create_table_apply_columns: #create_table_apply_results must be empty.', 1;

    select
        @schema_name = [schema_name],
        @table_name = [table_name],
        @target_exists = [exists]
    from #create_table_target;

    if @target_exists <> 1
        throw 50000, N'_create_table_apply_columns: target table does not exist.', 1;

    select
        @dry_run = [dry_run],
        @timeout = [timeout]
    from #create_table_spec;

    set @full_table = quotename(@schema_name) + N'.' + quotename(@table_name);

    create table #create_table_apply_capture
    (
        [status]    nvarchar(20)   not null,
        [detail]    nvarchar(max)  null
    );

    while 1 = 1
    begin
        set @next_ordinal = null;
        set @column_spec_json = null;

        select top (1)
            @next_ordinal = [ordinal],
            @column_spec_json = [column_spec_json]
        from #create_table_columns
        where [ordinal] > @last_ordinal
        order by [ordinal];

        if @next_ordinal is null
            break;

        set @create_column_spec =
            json_modify(
                json_modify(
                    json_modify(@column_spec_json, N'$.table', @full_table),
                    N'$.dryRun', @dry_run),
                N'$.timeout', @timeout);

        insert into #create_table_apply_capture ([status], [detail])
        exec $(SchemaName).create_column @spec = @create_column_spec;

        insert into #create_table_apply_results ([ordinal], [status], [detail])
        select @next_ordinal, [status], [detail]
        from #create_table_apply_capture;

        delete from #create_table_apply_capture;

        set @last_ordinal = @next_ordinal;
    end;
end;
go
