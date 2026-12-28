create or alter proc $(SchemaName).record_bulk_insert
    @spec nvarchar(max)
as
begin
    set nocount on;

    declare @validated_spec nvarchar(max);
    declare @validated int;

    exec @validated = $(SchemaName)._validate_json_spec
        @owner = N'record_bulk_insert',
        @type = 'object',
        @spec = @spec,
        @validated_spec = @validated_spec out;

    if @validated = 0
        throw 50006, 'A record_bulk_insert specification is required.', 1;

    declare @table nvarchar(max);
    declare @data nvarchar(max);
    declare @identity_col nvarchar(max);
    declare @dry_run bit = 0;
    declare @use_txn bit = 1;
    declare @timeout_ms int = -1;

    declare @table_type int;
    declare @data_type int;
    declare @identity_type int;
    declare @dry_run_type int;
    declare @txn_type int;
    declare @timeout_type int;

    declare @properties table
    (
        property_name nvarchar(4000),
        property_value nvarchar(max),
        property_type int
    );

    insert into @properties (property_name, property_value, property_type)
    select [key], [value], [type]
    from openjson(@validated_spec);

    if exists
    (
        select 1
        from @properties
        where lower(property_name) not in
            (N'table', N'data', N'identity', N'dryrun', N'transaction', N'timeout')
    )
        throw 50006, 'Unsupported property in record_bulk_insert specification.', 1;

    -- table (required, non-empty string)
    if (select count(*) from @properties where lower(property_name) = N'table') <> 1
        throw 50006, 'The record_bulk_insert specification must contain exactly one table property.', 1;

    select @table = property_value, @table_type = property_type
    from @properties where lower(property_name) = N'table';

    if @table_type <> 1 or len(ltrim(rtrim(@table))) = 0
        throw 50006, 'The table property must be a non-empty string.', 1;

    -- data (required, array)
    if (select count(*) from @properties where lower(property_name) = N'data') <> 1
        throw 50006, 'The record_bulk_insert specification must contain exactly one data property.', 1;

    select @data = property_value, @data_type = property_type
    from @properties where lower(property_name) = N'data';

    if @data_type <> 4
        throw 50006, 'The data property must be a JSON array.', 1;

    -- identity (optional, string)
    select @identity_col = property_value, @identity_type = property_type
    from @properties where lower(property_name) = N'identity';

    if @identity_type is not null and @identity_type <> 1
        throw 50006, 'The identity property must be a string.', 1;

    -- dryRun (optional, boolean)
    select @dry_run_type = property_type
    from @properties where lower(property_name) = N'dryrun';

    if @dry_run_type is not null and @dry_run_type <> 3
        throw 50006, 'The dryRun property must be a boolean.', 1;

    select @dry_run = case when property_type = 3 and property_value = N'true' then 1 else 0 end
    from @properties where lower(property_name) = N'dryrun';

    -- transaction (optional, boolean; default true)
    select @txn_type = property_type
    from @properties where lower(property_name) = N'transaction';

    if @txn_type is not null and @txn_type <> 3
        throw 50006, 'The transaction property must be a boolean.', 1;

    select @use_txn = case when property_type = 3 and property_value = N'false' then 0 else 1 end
    from @properties where lower(property_name) = N'transaction';

    -- timeout (optional, number; milliseconds; default -1 = infinite)
    select @timeout_type = property_type
    from @properties where lower(property_name) = N'timeout';

    if @timeout_type is not null and @timeout_type <> 2
        throw 50006, 'The timeout property must be a number.', 1;

    select @timeout_ms = try_convert(int, property_value)
    from @properties where lower(property_name) = N'timeout';

    if @timeout_type = 2 and @timeout_ms is null
        throw 50006, 'The timeout property must be an integer number of milliseconds.', 1;

    if @timeout_ms < -1
        throw 50006, 'The timeout property cannot be less than -1.', 1;

    -- Apply lock timeout for the duration of this procedure.
    -- Note: LOCK_TIMEOUT only governs lock waits, not CPU/IO time.
    if @timeout_ms <> -1
        exec sp_executesql N'set lock_timeout @ms;', N'@ms int', @ms = @timeout_ms;

    -- Count items in data array.
    declare @item_count int = (select count(*) from openjson(@data));

    if @item_count = 0
        throw 50006, 'The data array cannot be empty.', 1;

    declare @item_json nvarchar(max);
    declare @item_spec nvarchar(max);

    -- Create the temp result table.
    if object_id(N'tempdb..#bulk_result') is not null
        drop table #bulk_result;

    create table #bulk_result
    (
        [status]   varchar(20),
        [detail]   nvarchar(2000),
        [identity] bigint
    );

    set @use_txn = 1;
    declare @started_txn bit = 0;

    -- ... (timeout via sp_executesql set lock_timeout, same as before)

    declare data_cursor cursor local fast_forward for
        select [value] from openjson(@data) order by try_convert(int, [key]);

    open data_cursor;
    fetch next from data_cursor into @item_json;

    begin try
        if @use_txn = 1
        begin
            begin transaction;
            set @started_txn = 1;
        end;

        while @@fetch_status = 0
        begin
            set @item_spec =
                N'{"table":' + string_escape(@table, 'json') +
                N',"data":' + @item_json +
                case when @identity_col is not null
                     then N',"identity":' + string_escape(@identity_col, 'json')
                     else N'' end +
                case when @dry_run = 1
                     then N',"dryRun":true'
                     else N'' end +
                N',"resultTable":"#bulk_result"' +
                N'}';

            exec $(SchemaName).record_insert @spec = @item_spec;

            fetch next from data_cursor into @item_json;
        end;

        close data_cursor;
        deallocate data_cursor;

        if @started_txn = 1
            commit transaction;
    end try
    begin catch
        if @started_txn = 1 and @@trancount > 0
        begin
            begin try
                rollback transaction;
            end try
            begin catch
            end catch;
        end;

        if @timeout_ms <> -1
            exec sp_executesql N'set lock_timeout @ms;', N'@ms int', @ms = -1;

        declare @msg nvarchar(2000) = error_message();
        throw 50007, @msg, 1;
    end catch;

    if @timeout_ms <> -1
        exec sp_executesql N'set lock_timeout @ms;', N'@ms int', @ms = -1;

    select [status], [detail], [identity] from #bulk_result;

    drop table #bulk_result;
end;
go