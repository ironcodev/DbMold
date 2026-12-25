/*=============================================
  $(SchemaName).rename_table
  =============================================

  Renames a table based on a JSON specification.

  Input (@spec nvarchar(1000)):
    {
      "from":    "sales.Products",   -- required, source table
      "to":      "Products1",        -- required, new table name
      "dryRun":  false | true | "report",
                  false    = do it
                  true     = return the SQL that would run
                  "report" = return dependency diagnostics, do nothing
      "timeout": 10000               -- optional, lock timeout ms
    }

  Result: one row (status, detail).
    status  'RENAMED' | 'NO CHANGE' | 'DRY RUN' | 'REPORT'
    detail  human summary, generated SQL, or dependency report

  Notes:
    - A missing table prints a warning and is a no-op ('NO CHANGE').
    - Owns a transaction and an application lock on the table.
    - Non-schema-bound views / modules that name the old table are NOT
      refreshed (sp_refreshview cannot rewrite a FROM clause). They are
      reported in `detail` so the caller can fix them manually.
    - Modules that do not contain the old table name but are known to
      depend on it (e.g. via synonym / dynamic SQL) are refreshed.

  Raises:
    50000  invalid spec / invalid table reference / target table exists /
           cross-database or schema mismatch / temp table name
    50003  app-lock timeout
    50010  dependency block (schema-bound or name collision)
    50020  caller transaction is not committable
    50030  sp_rename failed

  Examples:
    exec $(SchemaName).rename_table @spec = N'{
      "from": "sales.Products",
      "to": "sales.Products1"
    }';

    exec $(SchemaName).rename_table @spec = N'{
      "from": "sales.Products",
      "to": "sales.Products1",
      "dryRun": true
    }';

  Depends on:
    $(SchemaName)._validate_json_spec
    $(SchemaName).is_empty
    $(SchemaName).parse_table_name
    $(SchemaName).table_dependencies
============================================= */
create or alter procedure $(SchemaName).rename_table
(
    @spec nvarchar(1000)
)
as
begin
    set nocount on;

    declare
        @vjr        int,
        @_spec      nvarchar(1000),
        @from       nvarchar(max),
        @to         nvarchar(max),
        @dry_raw    nvarchar(16),
        @dry_run    bit = 0,
        @report     bit = 0,
        @timeout    int,
        @f_id       int,
        @f_db       sysname,
        @f_schema   sysname,
        @f_table    sysname,
        @f_quoted   nvarchar(300),
        @t_id       int,
        @t_db       sysname,
        @t_schema   sysname,
        @t_table    sysname,
        @t_quoted   nvarchar(300),
        @sql        nvarchar(max),
        @refresh    nvarchar(max),
        @msg        nvarchar(4000),
        @lock_resource nvarchar(300);

    -- ---------------------------------------------------------
    -- 1. Validate spec.
    -- ---------------------------------------------------------
    exec @vjr = $(SchemaName)._validate_json_spec
        N'rename_table', 'object', @spec, @_spec output;

    if @vjr = 0
        return;

    set @from    = json_value(@_spec, '$.from');
    set @to      = json_value(@_spec, '$.to');
    set @dry_raw = json_value(@_spec, '$.dryRun');
    set @timeout = isnull(try_cast(json_value(@_spec, '$.timeout') as int), 10000);

    -- dryRun may be boolean or the string "report"
    if lower(isnull(@dry_raw, N'')) = N'report'
        set @report = 1;
    else
        set @dry_run = isnull(try_cast(@dry_raw as bit), 0);

    if $(SchemaName).is_empty(@from) = 1 or $(SchemaName).is_empty(@to) = 1
        throw 50000, N'rename_table: both "from" and "to" are required.', 1;

    declare @fp table
    (
        [object_id]     int null,
        [db]            sysname null,
        [schema]        sysname null,
        [table]         sysname null,
        [column]        sysname null,
        [real_table]    sysname null,
        [quoted_table]  $(SchemaName).object_name null,
        [quoted_column] $(SchemaName).object_name null
    )
    declare @tp table
    (
        [object_id]     int null,
        [db]            sysname null,
        [schema]        sysname null,
        [table]         sysname null,
        [column]        sysname null,
        [real_table]    sysname null,
        [quoted_table]  $(SchemaName).object_name null,
        [quoted_column] $(SchemaName).object_name null
    )

    insert @fp select * from $(SchemaName).parse_table_name(@from);
    insert @tp select * from $(SchemaName).parse_table_name(@to);

    select @f_id = [object_id], @f_db = [db], @f_schema = [schema],
           @f_table = [table]
    from @fp;

    select @t_id = [object_id], @t_db = [db], @t_schema = [schema],
           @t_table = [table]
    from @tp;

    if @f_db <> db_name() or @t_db <> db_name()
        throw 50000, N'rename_table: cross-database rename is not supported.', 1;

    if @f_schema <> @t_schema
        throw 50000, N'rename_table: "to" must be in the same schema as "from".', 1;

    if left(@f_table, 1) = N'#'
        throw 50000, N'rename_table: "from" table cannot be a temp table.', 1;

    if left(@t_table, 1) = N'#'
        throw 50000, N'rename_table: "to" table cannot be a temp table.', 1;

    if @f_id is null
    begin
        print N'rename_table: table ''' + @from + N''' does not exist; nothing to rename.';
        select status = N'NO CHANGE',
               detail = N'table does not exist: ' + @from;
        return;
    end;

    if @t_id is not null
        throw 50000, N'rename_table: target table already exists.', 1;

    -- ---------------------------------------------------------
    -- Canonical quoted names (used for lock + sp_rename).
    -- ---------------------------------------------------------
    set @f_quoted = quotename(@f_schema) + N'.' + quotename(@f_table);
    set @t_quoted = quotename(@t_schema) + N'.' + quotename(@t_table);

    -- ---------------------------------------------------------
    -- 2. Dependency snapshot.
    --
    -- table_dependencies returns every catalog-discoverable dependent,
    -- already classified (structural/logical, schema-bound, direction)
    -- and, because we pass @f_table as @old_name, it also fills
    -- references_old_name for SQL modules. No post-processing needed.
    -- ---------------------------------------------------------
    declare @deps table
    (
        dependency               nvarchar(1000),
        object_id                int,
        type_name                     nvarchar(64),
        type_desc                sysname,
        dependency_type          nvarchar(10),
        direction                nvarchar(16),
        is_schema_bound          bit,
        is_dml_trigger_on_target bit,
        references_old_name      bit
    );

    insert @deps
    select dependency, object_id, type_name, type_desc, dependency_type,
           direction, is_schema_bound, is_dml_trigger_on_target,
           references_old_name
    from $(SchemaName).table_dependencies(@f_quoted, null);

    -- 3. Blockers (policy): schema-bound dependents, and any SQL
    --    module whose body still names the old table. Constraints,
    --    indexes, FKs, and attached triggers do NOT block — they
    --    survive a rename by object_id.
    -- ---------------------------------------------------------
    declare @blockers nvarchar(max);
    select @blockers = string_agg(d.dependency, N', ')
    from @deps d
    where d.is_schema_bound = 1
       or (d.type_name in (N'view', N'module', N'trigger')
           and d.references_old_name = 1);

    if @blockers is not null
    begin
        set @msg = N'rename_table: dependents block the rename: ' + @blockers;
        if @report = 1
        begin
            select status = N'REPORT', detail = @msg;
            return;
        end;
        throw 50010, @msg, 1;
    end;

    -- ---------------------------------------------------------
    -- 4. Report mode: return diagnostics without side effects.
    -- ---------------------------------------------------------
    if @report = 1
    begin
        declare @report_text nvarchar(max) = N'';
        select @report_text =
            N'blockers: none' + char(10) +
            N'dependents:' + char(10) +
            isnull(string_agg(
                N'  - ' + d.dependency + N' (' + d.type_name + N')'
                + case when d.references_old_name = 1
                       then N'  [names old table, must be edited manually]'
                       else N'  [refreshed on rename]' end,
                char(10)), N'  (none)')
        from @deps d;

        select status = N'REPORT', detail = @report_text;
        return;
    end;

    -- ---------------------------------------------------------
    -- 5. Build refresh list (only objects that do NOT name the old
    --    table — those are the only ones a refresh can fix).
    -- ---------------------------------------------------------
    select @refresh = string_agg(
        case when d.type_name = N'VIEW'
             then N'exec sp_refreshview N''' + replace(d.dependency, '''', '''''') + N''';'
             else N'exec sp_refreshsqlmodule N''' + replace(d.dependency, '''', '''''') + N''';'
        end, char(10))
    from @deps d
    where d.is_schema_bound = 0
      and d.references_old_name = 0
      and d.type_name in (N'VIEW', N'SQL_STORED_PROCEDURE',
                     N'SQL_INLINE_TABLE_VALUED_FUNCTION',
                     N'SQL_SCALAR_FUNCTION',
                     N'SQL_TABLE_VALUED_FUNCTION',
                     N'SQL_TRIGGER');

    set @sql = N'exec sp_rename @from, @to, ''OBJECT'';';

    -- ---------------------------------------------------------
    -- 6. Dry run: return the SQL that would run.
    -- ---------------------------------------------------------
    if @dry_run = 1
    begin
        select status = N'DRY RUN',
               detail = @sql
                        + case when @refresh is null then N''
                               else char(10) + @refresh end;
        return;
    end;

    -- ---------------------------------------------------------
    -- 7. Execute under transaction + app lock.
    -- ---------------------------------------------------------
    declare
        @lock_rc              int,
        @rename_rc            int,
        @started_transaction  bit = 0,
        @savepoint_created    bit = 0;

    -- Canonical lock resource, truncated to sysname (128 chars).
    set @lock_resource = left(N'rename_table:' + @f_quoted, 128);

    begin try
        if @@trancount = 0
        begin
            begin transaction;
            set @started_transaction = 1;
        end
        else
        begin
            if xact_state() <> 1
                throw 50020, N'rename_table: the caller transaction is not committable.', 1;
            save transaction rename_table_savepoint;
            set @savepoint_created = 1;
        end;

        exec @lock_rc = sp_getapplock
            @Resource    = @lock_resource,
            @LockMode    = N'Exclusive',
            @LockOwner   = N'Transaction',
            @LockTimeout = @timeout;

        if @lock_rc < 0
            throw 50003, N'rename_table: could not acquire lock within timeout.', 1;

        -- Re-check blockers under the lock (a concurrent DDL could have
        -- created one between the pre-lock snapshot and now).
        if exists (
            select 1
            from $(SchemaName).table_dependencies(@f_quoted, 'structural') d
            where d.is_schema_bound = 1
               or (d.type_name in (N'view', N'module', N'trigger')
                   and d.references_old_name = 1)
        )
        begin
            set @msg = N'rename_table: a schema-bound dependent appeared during the rename.';
            throw 50010, @msg, 1;
        end;

        exec @rename_rc = sp_executesql
            N'exec sp_rename @from, @to, ''OBJECT'';',
            N'@from sysname, @to sysname',
            @from = @f_quoted,
            @to   = @t_table;

        if @rename_rc <> 0
            throw 50030, N'rename_table: sp_rename returned a non-zero status.', 1;

        if @refresh is not null
            exec sp_executesql @refresh;

        if @started_transaction = 1
            commit transaction;
    end try
    begin catch
        if @started_transaction = 1
        begin
            if xact_state() <> 0
                rollback transaction;
        end
        else if @savepoint_created = 1 and xact_state() = 1
        begin
            rollback transaction rename_table_savepoint;
        end;

        throw;
    end catch;

    -- ---------------------------------------------------------
    -- 8. Final summary.
    -- ---------------------------------------------------------
    declare @final_detail nvarchar(max) =
        N'table renamed from ' + @from + N' to ' + @t_quoted;

    if @refresh is not null
        set @final_detail += N'; refreshed indirect dependents';

    if exists (select 1 from @deps where references_old_name = 1)
        set @final_detail += N'; WARNING: dependents still name the old table: '
            + (select string_agg(d.dependency, N', ')
               from @deps d
               where d.references_old_name = 1);

    select status = N'RENAMED', detail = @final_detail;
end
go