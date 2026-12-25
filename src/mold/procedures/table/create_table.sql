/*=============================================
  $(SchemaName).create_table
  =============================================

  Creates a new table or converges an existing table additively from a JSON
  specification. Idempotent: re-running the same spec is safe.

  Input (@spec nvarchar(max)):
    {
      "name":       "schema.table",       -- required
      "columns":    [ { "name", "type", ... } ], -- required, nonempty
      "primaryKey": ...,                  -- optional
      "filegroups": { "data", "textImage" }, -- optional
      "dryRun":     false,                -- optional
      "timeout":    10000                 -- optional; app-lock timeout ms
    }

  Result: one row (status, detail).
    status  'CREATED' | 'ALTERED' | 'NO CHANGE' | 'DRY RUN'
    detail  human-readable summary, or the generated SQL for a dry run.

  Notes:
    - New table: emits and executes one create table (columns + primary key)
      via _create_table_build_sql.
    - Existing table: validates compatibility via
      _create_table_validate_existing, then converges columns via
      _create_table_apply_columns (delegating to create_column).
    - Foreign keys and ordinary indexes are out of scope; unspecified columns
      are never dropped or altered. The operation is additive/convergent, not
      a destructive schema synchronizer.
    - Owns a transaction and an application lock on
      create_table:db.schema.table; inside a caller-owned transaction it uses
      a savepoint.

  Raises:
    50000  invalid @spec (bad JSON, missing/invalid properties, unknown or
           duplicate properties, invalid name/columns/primaryKey/filegroups)
    50003  could not acquire app-lock within timeout
    50020  caller transaction is not committable

  Examples:
    exec $(SchemaName).create_table @spec = N'{
      "name": "sales.Products",
      "columns": [
        { "name": "Id", "type": "int", "identity": { "seed": 1, "increment": 1 } },
        { "name": "Name", "type": "nvarchar(200)", "nullable": false }
      ],
      "primaryKey": "Id"
    }';

    exec $(SchemaName).create_table @spec = N'{
      "name": "sales.Products",
      "columns": [ { "name": "Id", "type": "int" } ],
      "dryRun": true
    }';

  Depends on:
    $(SchemaName)._validate_json_spec
    $(SchemaName).parse_table_name
    $(SchemaName)._create_table_parse_spec
    $(SchemaName)._create_table_validate_columns
    $(SchemaName)._create_table_validate_primary_key
    $(SchemaName)._create_table_validate_filegroups
    $(SchemaName)._create_table_inspect
    $(SchemaName)._create_table_build_sql
    $(SchemaName)._create_table_validate_existing
    $(SchemaName)._create_table_apply_columns
============================================= */
create or alter procedure $(SchemaName).create_table
    @spec nvarchar(max)
as
begin
    set nocount on;
    set xact_abort off;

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
        [name]                                  sysname     null,
        [name_supplied]                         bit         not null,
        [clustered]                             bit         not null,
        [clustered_supplied]                    bit         not null,
        [filegroup]                             sysname     null,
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

    create table #create_table_target
    (
        [exists]             bit             not null,
        [object_id]          int             null,
        [schema_name]        sysname         not null,
        [table_name]         sysname         not null,
        [is_partitioned]     bit             not null
    );

    create table #create_table_existing_primary_key
    (
        [is_defined]                    bit       not null,
        [name]                          sysname   null,
        [clustered]                     bit       not null,
        [pad_index]                     bit       not null,
        [ignore_dup_key]                bit       not null,
        [allow_row_locks]               bit       not null,
        [allow_page_locks]              bit       not null,
        [optimize_for_sequential_key]   bit       not null,
        [statistics_norecompute]        bit       not null,
        [filegroup]                     sysname   null
    );

    create table #create_table_existing_primary_key_columns
    (
        [ordinal]   int       not null,
        [name]      sysname   not null
    );

    create table #create_table_existing_filegroups
    (
        [data_filegroup]         sysname   null,
        [text_image_filegroup]   sysname   null
    );

    create table #create_table_sql
    (
        [sql]   nvarchar(max)   not null
    );

    create table #create_table_apply_results
    (
        [ordinal]   int            not null,
        [status]    nvarchar(20)   not null,
        [detail]    nvarchar(max)  null
    );

    exec $(SchemaName)._create_table_parse_spec @spec;

    declare
        @table_name nvarchar(776),
        @db sysname,
        @schema sysname,
        @tbl sysname,
        @dry_run bit,
        @timeout int,
        @lock_resource nvarchar(255),
        @lock_rc int,
        @started_transaction bit = 0,
        @savepoint_created bit = 0;

    select
        @table_name = [table_name],
        @dry_run = [dry_run],
        @timeout = [timeout]
    from #create_table_spec;

    select
        @db = [db],
        @schema = [schema],
        @tbl = [table]
    from $(SchemaName).parse_table_name(@table_name);

    if @db is null
        set @db = db_name();

    if @schema is null
        set @schema = N'dbo';

    set @lock_resource = N'create_table:' + quotename(@db) + N'.' + quotename(@schema) + N'.' + quotename(@tbl);

    begin try
        if @@trancount = 0
        begin
            begin transaction;
            set @started_transaction = 1;
        end
        else
        begin
            if xact_state() <> 1
                throw 50020, N'create_table: the caller transaction is not committable.', 1;

            save transaction create_table_savepoint;
            set @savepoint_created = 1;
        end;

        exec @lock_rc = sp_getapplock
            @Resource    = @lock_resource,
            @LockMode    = N'Exclusive',
            @LockOwner   = N'Transaction',
            @LockTimeout = @timeout;

        if @lock_rc < 0
            throw 50003, N'create_table: could not acquire lock within timeout.', 1;

        exec $(SchemaName)._create_table_validate_columns;
        exec $(SchemaName)._create_table_validate_primary_key;
        exec $(SchemaName)._create_table_validate_filegroups;
        exec $(SchemaName)._create_table_inspect;

        declare
            @target_exists bit,
            @status nvarchar(20),
            @detail nvarchar(max);

        select @target_exists = [exists]
        from #create_table_target;

        if @target_exists = 0
        begin
            exec $(SchemaName)._create_table_build_sql;

            declare @create_sql nvarchar(max);

            select @create_sql = [sql]
            from #create_table_sql;

            if @dry_run = 1
            begin
                set @status = N'DRY RUN';
                set @detail = @create_sql;
            end
            else
            begin
                exec sp_executesql @create_sql;

                set @status = N'CREATED';
                set @detail = N'table created';
            end;
        end
        else
        begin
            exec $(SchemaName)._create_table_validate_existing;
            exec $(SchemaName)._create_table_apply_columns;

            declare
                @created_count int = 0,
                @altered_count int = 0,
                @no_change_count int = 0;

            select @created_count = count(*) from #create_table_apply_results where [status] = N'CREATED';
            select @altered_count = count(*) from #create_table_apply_results where [status] = N'ALTERED';
            select @no_change_count = count(*) from #create_table_apply_results where [status] = N'NO CHANGE';

            if @dry_run = 1
            begin
                set @status = N'DRY RUN';

                select @detail = string_agg(convert(nvarchar(max), [detail]), N';' + char(13) + char(10))
                from #create_table_apply_results
                where [status] = N'DRY RUN'
                    and [detail] is not null;

                if @detail is null
                    set @detail = N'no changes required';
            end
            else if @created_count + @altered_count > 0
            begin
                set @status = N'ALTERED';
                set @detail = N'created ' + convert(nvarchar(10), @created_count)
                            + N', altered ' + convert(nvarchar(10), @altered_count)
                            + N', unchanged ' + convert(nvarchar(10), @no_change_count);
            end
            else
            begin
                set @status = N'NO CHANGE';
                set @detail = N'table already matches spec';
            end;
        end;

        if @started_transaction = 1
            commit transaction;

        select status = @status, detail = @detail;
    end try
    begin catch
        if @started_transaction = 1
        begin
            if xact_state() <> 0
                rollback transaction;
        end
        else if @savepoint_created = 1 and xact_state() = 1
        begin
            rollback transaction create_table_savepoint;
        end;

        throw;
    end catch;
end;
go
