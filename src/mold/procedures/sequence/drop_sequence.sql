/*=============================================
  $(SchemaName).drop_sequence
  =============================================

  Drops a SEQUENCE object from a JSON specification. Idempotent: a missing
  sequence or a non-existent target schema is a silent no-op.

  Input (@spec nvarchar(max)):
    {
      "name":    "order_numbers", -- required: Seq | Schema.Seq | Db.Schema.Seq
      "dryRun":  false,           -- optional
      "timeout": 10000            -- optional; accepted for consistency
                                  -- (no app-lock is taken)
    }

  Result: one row (status, detail).
    status  'DROPPED' | 'NO CHANGE' | 'DRY RUN'
    detail  human summary, or the SQL for a dry run.

  Notes:
    - A missing sequence (or a missing schema) is a silent no-op.
    - DDL: drop sequence if exists [schema].[name];
    - Uses a transaction; no application lock (DROP SEQUENCE takes a Sch-M
      lock). Dependencies (for example a default constraint that uses
      NEXT VALUE FOR the sequence) block the drop; the native SQL Server
      error is rethrown and the transaction is rolled back.
    - Current database only. Sequences are schema-scoped objects; temp
      sequences are not supported.

  Raises:
    50000  invalid @spec (bad JSON, missing/empty/invalid name,
           cross-database name, temp name)

  Examples:
    exec $(SchemaName).drop_sequence @spec = N'{ "name": "order_numbers" }';

    exec $(SchemaName).drop_sequence @spec = N'{
        "name": "sales.invoice_numbers",
        "dryRun": true
    }';

  Depends on:
    $(SchemaName)._validate_json_spec
    $(SchemaName).is_empty
    $(SchemaName).parse_table_name
    $(SchemaName).sequence_exists
============================================= */
create or alter procedure $(SchemaName).drop_sequence
    @spec nvarchar(max)
as
begin
    set nocount on;
    set xact_abort off;

    declare
        @vjr        int,
        @_spec      nvarchar(max);

    exec @vjr = $(SchemaName)._validate_json_spec N'drop_sequence', N'object', @spec, @_spec out;

    if @vjr = 0
        return;

    declare
        @name    nvarchar(1000) = json_value(@_spec, N'$.name'),
        @dry_run bit = isnull(try_cast(json_value(@_spec, N'$.dryRun')  as bit), 0),
        @timeout int = isnull(try_cast(json_value(@_spec, N'$.timeout') as int), 10000);

    if $(SchemaName).is_empty(@name) = 1
        throw 50000, N'drop_sequence: "name" is required.', 1;

    declare
        @db       sysname,
        @schema   sysname,
        @sequence sysname,
        @column   sysname;

    select
        @db       = p.[db],
        @schema   = p.[schema],
        @sequence = p.[table],
        @column   = p.[column]
    from $(SchemaName).parse_table_name(@name) p;

    if @sequence is null or @schema is null or @column is not null
        throw 50000, N'drop_sequence: invalid "name".', 1;

    if @db is null
        set @db = db_name();

    if @db <> db_name()
        throw 50000, N'drop_sequence: cross-database operation is not supported.', 1;

    if left(@sequence, 1) = N'#'
        throw 50000, N'drop_sequence: sequences cannot be temporary objects.', 1;

    -- A missing schema means the sequence cannot exist: silent no-op.
    if schema_id(@schema) is null
       or $(SchemaName).sequence_exists(@name) = 0
    begin
        select status = N'NO CHANGE', detail = N'sequence does not exist';
        return;
    end;

    declare @quoted_name nvarchar(1000) =
        quotename(@schema) + N'.' + quotename(@sequence);

    declare @ddl nvarchar(max) =
        N'drop sequence if exists ' + @quoted_name + N';';

    if @dry_run = 1
    begin
        select status = N'DRY RUN', detail = @ddl;
        return;
    end;

    declare @started_transaction bit = 0;

    begin try
        if @@trancount = 0
        begin
            begin transaction;
            set @started_transaction = 1;
        end;

        exec sp_executesql @ddl;

        if @started_transaction = 1
            commit transaction;

        select status = N'DROPPED', detail = N'sequence dropped';
    end try
    begin catch
        if @started_transaction = 1
        begin
            if xact_state() <> 0
                rollback transaction;
        end;

        throw;
    end catch;
end;
go

/*=============================================
  $(SchemaName).drop_seq
  =============================================

  Thin wrapper; all behavior and errors are those of $(SchemaName).drop_sequence.

  Example:
    exec $(SchemaName).drop_seq @spec = N'{ "name": "order_numbers" }';
============================================= */
create or alter procedure $(SchemaName).drop_seq
    @spec nvarchar(max)
as
begin
    set nocount on;

    exec $(SchemaName).drop_sequence @spec
end
go