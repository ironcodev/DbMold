/*=============================================
  $(SchemaName).record_bulk_insert
  =============================================

  Inserts multiple rows into a table from a JSON array of row objects.
  Each row is delegated to $(SchemaName).record_insert, whose per-row
  result is collected into a temp table via the resultTable mechanism
  and returned to the caller as a result set.

  Input (@spec nvarchar(max)):
    {
      "table":       "dbo.Products",     -- target table; schema-, db- and temp-qualified forms supported
      "data":        [ { "name": "a" }, { "name": "b" } ], -- array of row objects (column name -> value)
      "identity":    "Id",               -- optional; name of the identity column to report per row
      "dryRun":      false,              -- optional; if true, each row produces a DRY RUN result
      "transaction": true,               -- optional; default true. Wrap the whole batch in a transaction
      "timeout":     5000                -- optional; lock timeout in ms, default -1 (infinite)
    }

  Result: one row per input item (status, detail, identity).
    status    'INSERTED' | 'DRY RUN' | 'ERROR'
    detail    human summary, or the generated SQL for a dry run
    identity  value of the identity column for that row (or NULL when not requested)
    Rows are returned in input order. On dry run the proc returns N rows, one per item.

  Notes:
    - @spec is validated with $(SchemaName)._validate_json_spec (@type = 'object'),
      so null/empty/whitespace specs and non-object roots are rejected.
    - Unknown properties are rejected; only "table", "data", "identity",
      "dryRun", "transaction" and "timeout" are accepted.
    - "table" is resolved with $(SchemaName).parse_table_name, which handles
      'Table', 'Schema.Table', 'Db.Schema.Table', bracketed names and
      temp tables (#x / ##x).
    - "data" must be a non-empty JSON array; each element is a JSON object
      suitable as record_insert's "data" property. Arrays and nested objects
      as values are rejected per record_insert's rules.
    - Each item is passed to $(SchemaName).record_insert with the
      "resultTable" property set to an internal temp table (#bulk_result),
      so record_insert writes its (status, detail, identity) row into that
      table instead of returning it via select. This is what allows
      record_bulk_insert to be called via INSERT ... EXEC by the caller
      without nested INSERT-EXEC errors.
    - Transaction handling:
        * transaction = true (default): the whole loop runs inside one
          transaction. On failure (any item throws) the batch is rolled
          back and error 50007 is raised. If the caller already has a
          transaction open, a SAVEPOINT is used so only our work is
          rolled back and the caller's transaction is left intact.
        * transaction = false: no transaction is opened. Each item runs
          independently; a failure still propagates as 50007 and aborts
          the remaining items, but rows already inserted are not rolled
          back.
    - "timeout" is applied with SET LOCK_TIMEOUT for the duration of the
      procedure and restored to -1 afterwards. Note: LOCK_TIMEOUT only
      governs lock waits, not CPU/IO time. It cannot abort a long-running
      batch after N ms of wall-clock time — for that, use a client-side
      command timeout.
    - "dryRun" passes through to each record_insert call; each item lands
      as its own 'DRY RUN' row in the result set, with the generated
      INSERT SQL in "detail". No rows are inserted into the target table.
    - On any error, status 'ERROR' with detail = "error <number>: <message>"
      is reported per row when the item's record_insert used
      onError = "return"; otherwise the whole proc raises 50007.
    - The proc creates a temp table #bulk_result in the current session.
      If a stale #bulk_result exists it is dropped first.

  Raises:
    50000  spec failed JSON/object validation (_validate_json_spec)
    50001  a column identifier failed validation (from record_insert)
    50006  record_bulk_insert-specific validation failure:
             - required property missing ("table" or "data")
             - unknown property present
             - "table" not a non-empty string
             - "data" not a JSON array, or empty
             - "identity" not a string
             - "dryRun" not a boolean
             - "transaction" not a boolean
             - "timeout" not an integer, or less than -1
             - table name could not be resolved / table does not exist
    50007  an item insert failed and could not be completed; the message
           carries the underlying error message. In transactional mode
           the whole batch is rolled back before this is raised.

Examples:
    declare @result table (
      [status] varchar(20),
      [detail] nvarchar(2000),
      [identity] bigint
    );

    insert into @result
    exec $(SchemaName).record_bulk_insert @spec = N'{
      "table": "Products",
      "data": [
        { "name": "sample product 1", "price": 120000 },
        { "name": "sample product 2", "price": 130000 }
      ],
      "identity": "Id"
    }';

    select * from @result;

    -- dry run to inspect the generated INSERT statements:
    insert into @result
    exec $(SchemaName).record_bulk_insert @spec = N'{
      "table": "Products",
      "data": [ { "name": "x", "price": 1 } ],
      "dryRun": true
    }';

    -- non-transactional: partial success is possible
    insert into @result
    exec $(SchemaName).record_bulk_insert @spec = N'{
      "table": "Products",
      "data": [ { "code": "A1" }, { "code": "DUP" } ],
      "transaction": false,
      "timeout": 5000
    }';

Depends on:
    $(SchemaName)._validate_json_spec
    $(SchemaName).record_insert
    $(SchemaName).parse_table_name
    $(SchemaName).quote_name
============================================= */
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
    declare @table_json nvarchar(4000);
    declare @identity_json nvarchar(4000);

    -- Create the temp result table.
    if object_id(N'tempdb..#bulk_result') is not null
        drop table #bulk_result;

    create table #bulk_result
    (
        [status]   varchar(20),
        [detail]   nvarchar(2000),
        [identity] bigint
    );

    declare @tran_count_before int = @@trancount;
    declare @started_txn bit = 0;

    -- ... (timeout via sp_executesql set lock_timeout, same as before)

    set @table_json = N'"' + replace(replace(@table, N'\', N'\\'), N'"', N'\"') + N'"';
    set @identity_json =
        case when @identity_col is not null
             then N',"identity":' + N'"' + replace(replace(@identity_col, N'\', N'\\'), N'"', N'\"') + N'"'
             else N'' end;

    declare data_cursor cursor local fast_forward for
        select [value] from openjson(@data) order by try_convert(int, [key]);

    open data_cursor;
    fetch next from data_cursor into @item_json;

    begin try
        if @use_txn = 1
        begin
            begin transaction;
            set @started_txn = 1;
            if @tran_count_before > 0
                save transaction record_bulk_insert_txn;
        end;

        while @@fetch_status = 0
        begin
            set @item_spec =
                N'{"table":' + @table_json +
                N',"data":' + @item_json +
                @identity_json +
                case when @dry_run = 1
                     then N',"dryRun":true'
                     else N'' end +
                N',"onError":"return"' +
                N',"resultTable":"#bulk_result"' +
                N'}';

            exec $(SchemaName).record_insert @spec = @item_spec;

            if exists (select 1 from #bulk_result where [status] = 'ERROR')
                break;

            fetch next from data_cursor into @item_json;
        end;

        close data_cursor;
        deallocate data_cursor;

        if exists (select 1 from #bulk_result where [status] = 'ERROR')
            throw 50007, N'One or more rows failed; see result set.', 1;

        if @started_txn = 1
            commit transaction;
    end try
    begin catch
        if @started_txn = 1 and @@trancount > 0
        begin
            begin try
                if @tran_count_before > 0
                begin
                    rollback transaction record_bulk_insert_txn;
                    commit transaction;
                end
                else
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