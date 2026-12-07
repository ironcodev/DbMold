-- =============================================
-- $(SchemaName).drop_type
-- =============================================
-- Drops a user-defined TYPE from a JSON specification. Idempotent: a missing
-- type or a missing target schema is a silent no-op.
--
-- Input (@spec nvarchar(max)):
--   {
--     "name":    "dbo.phone_number", -- required: Type | Schema.Type | Db.Schema.Type
--     "dryRun":  false,              -- optional
--     "timeout": 10000               -- optional; accepted for consistency
--                                    -- (no app-lock is taken)
--   }
--
--   "name" accepts the same forms as type_exists.
--
-- Result: one row (status, detail).
--   status  'DROPPED' | 'NO CHANGE' | 'DRY RUN'
--   detail  human summary, or the SQL for a dry run.
--
-- Behavior:
--   - A missing schema or a missing type is a silent no-op, checked before
--     the dry-run path.
--   - DDL: drop type [schema].[name];
--   - dryRun = 1 returns that SQL without executing it and without running
--     the dependency gate.
--   - Before the drop, a dependency gate throws 50010 when a column, a
--     parameter, or a $(SchemaName).type_dependencies entry uses the
--     existing type.
--   - Uses a transaction; no application lock (DROP TYPE takes a Sch-M
--     lock). Native SQL Server errors are rethrown and a transaction it
--     started is rolled back.
--   - Current database only. Types are schema-scoped objects; temp types
--     are not supported.
--
-- Reserved error states:
--   50000  invalid @spec (bad JSON, missing/empty/invalid name, temp name,
--          four-part name, cross-database name)
--   50010  dependent objects block the drop
--
-- Depends on:
--      $(SchemaName).is_empty
--      $(SchemaName).parse_table_name
--      $(SchemaName).type_exists
--      $(SchemaName).type_dependencies
--
-- Examples:
--   exec $(SchemaName).drop_type @spec = N'{ "name": "dbo.phone_number" }';
--
--   exec $(SchemaName).drop_type @spec = N'{
--       "name": "sales.money_amount",
--       "dryRun": true
--   }';
-- =============================================
create or alter procedure $(SchemaName).drop_type
    @spec nvarchar(max)
as
begin
    set nocount on;
    set xact_abort off;

    declare
        @vjr        int,
        @_spec      nvarchar(max);

    exec @vjr = $(SchemaName)._validate_json_spec N'drop_type', N'object', @spec, @_spec out;

    if @vjr = 0
        return;

    declare
        @name    nvarchar(1000) = json_value(@_spec, N'$.name'),
        @dry_run bit = isnull(try_cast(json_value(@_spec, N'$.dryRun')  as bit), 0),
        @timeout int = isnull(try_cast(json_value(@_spec, N'$.timeout') as int), 10000);

    if @name is null or $(SchemaName).is_empty(@name) = 1
        throw 50000, N'drop_type: "name" is required.', 1;

    declare
        @db        sysname,
        @schema    sysname,
        @type_name sysname,
        @column    sysname;

    select
        @db        = p.[db],
        @schema    = p.[schema],
        @type_name = p.[table],
        @column    = p.[column]
    from $(SchemaName).parse_table_name(@name) p;

    if @type_name is null or @schema is null or @column is not null
        throw 50000, N'drop_type: invalid "name".', 1;

    if left(@type_name, 1) = N'#'
        throw 50000, N'drop_type: types cannot be temporary objects.', 1;

    if @db is null
        set @db = db_name();

    if @db <> db_name()
        throw 50000, N'drop_type: cross-database operation is not supported.', 1;

    -- A missing schema or type cannot be dropped: silent no-op.
    if schema_id(@schema) is null
       or $(SchemaName).type_exists(@name) = 0
    begin
        select status = N'NO CHANGE', detail = N'type does not exist';
        return;
    end;

    declare @quoted_name nvarchar(1000) =
        quotename(@schema) + N'.' + quotename(@type_name);

    declare @ddl nvarchar(max) =
        N'drop type ' + @quoted_name + N';';

    if @dry_run = 1
    begin
        select status = N'DRY RUN', detail = @ddl;
        return;
    end;

    declare @user_type_id int;

    select @user_type_id = t.[user_type_id]
    from            sys.types   t
        inner join  sys.schemas s on s.[schema_id] = t.[schema_id]
    where t.[is_user_defined] = 1
      and t.[name] = @type_name
      and s.[name] = @schema;

    if exists (select 1 from sys.columns where [user_type_id] = @user_type_id)
       or exists (select 1 from sys.parameters where [user_type_id] = @user_type_id)
       or exists (select 1 from $(SchemaName).type_dependencies(@quoted_name))
        throw 50010, N'type is referenced by dependent objects; drop them first.', 1;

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

        select status = N'DROPPED', detail = N'type dropped';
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
