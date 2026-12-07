-- =============================================
-- $(SchemaName).rename_table
-- =============================================
-- Renames a table based on a JSON specification. affected views/inline functions
-- will be refreshed accordingly.
--
-- Input (@spec nvarchar(1000)):
--   {
--     "from":    "sales.Products",  -- required, source table
--     "to":      "Products1",       -- required, new table name
--     "dryRun":  false,             -- optional, default false
--     "timeout": 10000              -- optional, lock timeout ms
--   }
--
-- Result: one row (status, detail).
--   status  'RENAMED' | 'NO CHANGE' | 'DRY RUN'
--   detail  human summary, or the SQL for a dry run.
--
-- Behavior:
--   - A missing table prints a warning and is a no-op
--     ('NO CHANGE'); it does not raise.
--   - Owns a transaction and an application lock on the table.
--
-- Error states:
--   50000 invalid spec / invalid table reference / target table exists
--   50003 app-lock timeout
--   50010 dependency block (name collision)
--   50020 caller transaction is not committable
--
-- Depends on:
--      $(SchemaName)._validate_json_spec
--      $(SchemaName).is_empty
--      $(SchemaName).parse_table_name
--      $(SchemaName).table_exists
--      $(SchemaName).table_dependencies
-- =============================================
create or alter procedure $(SchemaName).rename_table
(
    @spec nvarchar(1000)
)
as
begin
    set nocount on

    declare @vjr        int,
            @_spec      nvarchar(1000),
            @from       nvarchar(max),
            @to         nvarchar(max),
            @dry_run    bit,
            @timeout    int,
            @f_id       int,
            @f_db       sysname,
            @f_schema   sysname,
            @f_table    sysname,
            @f_quoted   $(SchemaName).object_name,
            @t_id       int,
            @t_db       sysname,
            @t_schema   sysname,
            @t_table    sysname,
            @t_quoted   $(SchemaName).object_name,
            @blocked    nvarchar(max),
            @sql        nvarchar(max),
            @refresh    nvarchar(max),
            @lock_result int,
            @msg        nvarchar(4000),
            @sev        int,
            @st         int

    -- validate first
    exec @vjr = $(SchemaName)._validate_json_spec N'rename_table', 'object', @spec, @_spec output;

    if @vjr = 0
        return;

    set @from    = json_value(@_spec, '$.from')
    set @to      = json_value(@_spec, '$.to')
    set @dry_run = isnull(try_cast(json_value(@_spec, '$.dryRun') as bit), 0)
    set @timeout = isnull(try_cast(json_value(@_spec, '$.timeout') as int), 10000)

    if $(SchemaName).is_empty(@from) = 1 or $(SchemaName).is_empty(@to) = 1
        throw 50000, 'rename_table: both "from" and "to" are required.', 1;

    declare @fp table
    (
        [object_id]     int null,
        [db]            sysname null,
        [schema]        sysname null,
        [table]         sysname null,
        [column] 		sysname null,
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
        [column] 		sysname null,
        [real_table]    sysname null,
        [quoted_table]  $(SchemaName).object_name null,
        [quoted_column] $(SchemaName).object_name null
    )

    insert @fp select * from $(SchemaName).parse_table_name(@from)
    insert @tp select * from $(SchemaName).parse_table_name(@to)

    select @f_id = [object_id], @f_db = [db], @f_schema = [schema], @f_table = [table], @f_quoted = [quoted_table] from @fp
    select @t_id = [object_id], @t_db = [db], @t_schema = [schema], @t_table = [table], @t_quoted = [quoted_table] from @tp

    if @f_db <> db_name() or @t_db <> db_name()
        throw 50000, 'rename_table: cross-database rename is not supported.', 1;

    if @f_schema <> @t_schema
        throw 50000, 'rename_table: "to" must be in the same schema as "from".', 1;

    if left(@f_table, 1) = '#'
        throw 50000, 'rename_table: "from" table cannot be temp table.', 1;

    if left(@t_table, 1) = '#'
        throw 50000, 'rename_table: "to" table cannot be temp table.', 1;

    if @f_id is null
    begin
        print 'rename_table: table ''' + @from + ''' does not exist; nothing to rename.'
        select status = N'NO CHANGE', detail = N'table does not exist: ' + @from
        return
    end

    if @t_id is not null
        throw 50000, 'rename_table: target table already exists.', 1;
    
    if exists (
        select 1
        from sys.sql_expression_dependencies
        where referenced_id = OBJECT_ID(@f_quoted)
    )
    begin
        set @msg = 'rename_table: there are views/modules depending on ' + @f_quoted + '; rename not possible.'
        throw 50010, @msg, 1;
    end

    set @sql = N'exec sp_rename @from, @to, ''OBJECT'';'

    select @refresh = string_agg(
        case when d.type = N'view'
             then N'exec sp_refreshview N''' + replace(d.dependency, '''', '''''') + N''';'
             else N'exec sp_refreshsqlmodule N''' + replace(d.dependency, '''', '''''') + N''';'
        end, char(10))
    from $(SchemaName).table_dependencies(@from, 'logical') d
    where d.direction       = N'references'
      and d.is_schema_bound = 0
      and d.type in (N'view', N'module')
      and d.dependency is not null

    if @dry_run = 1
    begin
        select status = N'DRY RUN',
               detail = isnull(@sql, N'') + case when @refresh is null then N'' else char(10) + @refresh end
        return;
    end

    declare
        @lock_resource          nvarchar(255)  = N'rename_table:' + @f_quoted,
        @lock_rc                int,
        @started_transaction    bit = 0,
        @savepoint_created      bit = 0;

    begin try
        -- ---------------------------------------------------------
        -- 2. Transaction and application lock.
        -- ---------------------------------------------------------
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

        set @f_quoted = quotename(@f_schema) + '.' + quotename(@f_table);

        exec sp_executesql @sql, N'@from $(SchemaName).object_name, @to sysname',
                            @from = @f_quoted,
                            @to = @t_table;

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
    end catch

    select status = N'RENAMED',
           detail = N'table renamed from ' + @from + N' to ' + @t_schema + N'.' + @t_table
                    + case when @refresh is null then N'' else N'; refreshed dependent objects.' end
end
go