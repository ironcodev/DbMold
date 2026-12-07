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

    -- all locals up front (T-SQL scope is the batch, not the block)
    declare @vjr       int,
            @_spec     nvarchar(max),
            @from      nvarchar(max),
            @to        nvarchar(max),
            @dry_run   bit,
            @timeout   int,
            @f_db      sysname,
            @f_schema  sysname,
            @f_table   sysname,
            @t_db      sysname,
            @t_schema  sysname,
            @t_table   sysname,
            @blocked   nvarchar(max),
            @sql       nvarchar(max),
            @refresh   nvarchar(max),
            @lock_result int,
            @msg       nvarchar(4000),
            @sev       int,
            @st        int

    -- silent exit on null/empty/whitespace spec
    if $(SchemaName).is_empty(@spec) = 1
        return;

    exec @vjr = $(SchemaName)._validate_json_spec N'rename_table', 'object', @spec, @_spec

    if @vjr = 0
        return;

    set @from    = json_value(@_spec, '$.from')
    set @to      = json_value(@_spec, '$.to')
    set @dry_run = isnull(try_cast(json_value(@_spec, '$.dryRun') as bit), 0)
    set @timeout = isnull(try_cast(json_value(@_spec, '$.timeout') as int), 10000)

    if $(SchemaName).is_empty(@from) = 1 or $(SchemaName).is_empty(@to) = 1
        throw 50000, 'rename_table: both "from" and "to" are required.', 1;

    declare @fp table ([object_id] int, [db] sysname, [schema] sysname, [table] sysname,
                       [column] sysname, [real_table] sysname,
                       [quoted_table] $(SchemaName).object_name, [quoted_column] $(SchemaName).object_name)
    declare @tp table ([object_id] int, [db] sysname, [schema] sysname, [table] sysname,
                       [column] sysname, [real_table] sysname,
                       [quoted_table] $(SchemaName).object_name, [quoted_column] $(SchemaName).object_name)
    insert @fp select * from $(SchemaName).parse_table_name(@from)
    insert @tp select * from $(SchemaName).parse_table_name(@to)

    select @f_db     = [db]     , @f_schema = [schema], @f_table = [table] from @fp
    select @t_db     = [db]     , @t_schema = [schema], @t_table = [table] from @tp

    if @f_db <> db_name() or @t_db <> db_name()
        throw 50000, 'rename_table: cross-database rename is not supported.', 1;

    if @f_schema <> @t_schema
        throw 50000, 'rename_table: "to" must be in the same schema as "from".', 1;

    if $(SchemaName).is_empty(@t_table) = 1
        throw 50000, 'rename_table: "to" table name is empty.', 1;

    if $(SchemaName).table_exists(@from) = 0
    begin
        print 'rename_table: table ''' + @from + ''' does not exist; nothing to rename.'
        select status = N'NO CHANGE', detail = N'table does not exist: ' + @from
        return;
    end

    if $(SchemaName).table_exists(@to) = 1
        throw 50000, 'rename_table: target table already exists.', 1;

    select @blocked = string_agg(d.dependency, N', ')
    from $(SchemaName).table_dependencies(@from, 'structural') d
    where d.direction       = N'references'
      and d.is_schema_bound = 1
      and d.type in (N'view', N'module')
      and d.dependency is not null

    if @blocked is not null
        throw 50010, 'rename_table: schema-bound dependencies block the rename.', 1;

    set @sql =
        N'exec sp_rename N''' + replace(quotename(@f_schema) + N'.' + quotename(@f_table), '''', '''''')
      + N''', N'''          + replace(@t_table, '''', '''''')
      + N''', ''object'';'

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

    if @@trancount > 0 and xact_state() <> 1
        throw 50020, 'rename_table: caller transaction is not committable.', 1;

    exec @lock_result = sp_getapplock
         @Resource    = @from,
         @LockMode    = 'Exclusive',
         @LockOwner   = 'Transaction',
         @LockTimeout = @timeout

    if @lock_result < 0
        throw 50003, 'rename_table: could not acquire application lock.', 1;

    save transaction rename_table_tx;

    begin try
        exec sp_executesql @sql;

        if @refresh is not null
            exec sp_executesql @refresh;
    end try
    begin catch
        if @@trancount > 0
            rollback transaction rename_table_tx;

        set @msg = error_message()
        set @sev = error_severity()
        set @st  = error_state()

        if @sev >= 16
            throw 50010, @msg, @st;
        throw;
    end catch

    select status = N'RENAMED',
           detail = N'table renamed from ' + @from + N' to ' + @t_schema + N'.' + @t_table
                    + case when @refresh is null then N'' else N'; refreshed dependent objects.' end
end
go