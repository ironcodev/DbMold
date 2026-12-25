/* =============================================
   $(SchemaName).drop_primary_key
   =============================================

Drops a table's primary key from a JSON specification. Idempotent: a missing
table, missing primary key, or a supplied name that does not match is a
silent no-op.

Input (@spec nvarchar(max)):
    {
      "table":   "products",    -- required: Tbl | Schema.Tbl | Db.Schema.Tbl
      "name":    "PK_products", -- optional; when supplied, only drop a PK
                                -- with this exact name
      "dryRun":  false,         -- optional
      "timeout": 10000          -- optional; accepted for consistency
                                -- (no app-lock is taken)
    }

Result: one row (status, detail).
    status  'DROPPED' | 'NO CHANGE' | 'DRY RUN'
    detail  human summary, or the SQL for a dry run.

Notes:
    - The table is resolved with parse_table_name; its primary key is read
      with primary_key_info.
    - A missing table, a table without a primary key, or a supplied "name"
      that does not match the table's primary key is a silent no-op.
    - A primary key referenced by a foreign key cannot be dropped: the
      procedure throws 50010 ("drop the foreign key first").
    - DDL: alter table <Schema>.<Tbl> drop constraint <Name>;
      (a primary-key constraint has no "drop ... if exists" form).
    - Uses a transaction; no application lock (the drop takes a Sch-M lock).

Raises:
    50000  invalid JSON specification
    50000  missing or empty "table"
    50000  empty "name"
    50010  the primary key is referenced by a foreign key

Examples:
    exec $(SchemaName).drop_primary_key @spec = N'{
      "table": "products" }';

    exec $(SchemaName).drop_primary_key @spec = N'{
      "table": "products", "name": "PK_products", "dryRun": true }';

Depends on:
    $(SchemaName)._validate_json_spec
    $(SchemaName).is_empty
    $(SchemaName).parse_table_name
    $(SchemaName).primary_key_info
============================================= */
create or alter procedure $(SchemaName).drop_primary_key
    @spec nvarchar(max)
as
begin
    set nocount on;
    set xact_abort off;

    declare
        @name    sysname,
        @table   nvarchar(1000),
        @dry_run bit = 0,
        @timeout int = 10000,
        @vjr     int,
        @_spec   nvarchar(max);

    exec @vjr = $(SchemaName)._validate_json_spec N'drop_primary_key', N'object', @spec, @_spec out;

    if @vjr = 0
        return;

    select
        @name    = j.[name],
        @table   = j.[table],
        @dry_run = isnull(try_cast(json_value(@_spec, N'$.dryRun')  as bit), 0),
        @timeout = isnull(try_cast(json_value(@_spec, N'$.timeout') as int), 10000)
    from openjson(@_spec)
    with
    (
        [name]  sysname        N'$.name',
        [table] nvarchar(1000) N'$.table'
    ) j;

    -- A supplied name must not be blank; an absent name is fine.
    if @name is not null and $(SchemaName).is_empty(@name) = 1
        throw 50000, N'drop_primary_key: "name" must not be empty.', 1;

    if $(SchemaName).is_empty(@table) = 1
        throw 50000, N'drop_primary_key: "table" is required.', 1;

    -- Resolve the table once.
    declare @table_id int, @schema sysname, @tbl sysname;

    select
        @table_id = p.[object_id],
        @schema   = p.[schema],
        @tbl      = p.[table]
    from $(SchemaName).parse_table_name(@table) p;

    if @schema is null set @schema = N'dbo';

    -- Missing table -> silent no-op.
    if @table_id is null
    begin
        select status = N'NO CHANGE', detail = N'primary key does not exist';
        return;
    end;

    declare @pk_name sysname, @pk_index_id int;

    select
        @pk_name     = k.constraint_name,
        @pk_index_id = k.index_id
    from $(SchemaName).primary_key_info(@table) k;

    -- Missing primary key -> silent no-op.
    if @pk_name is null
    begin
        select status = N'NO CHANGE', detail = N'primary key does not exist';
        return;
    end;

    -- A supplied name that does not match -> silent no-op.
    if @name is not null and @pk_name <> @name
    begin
        select status = N'NO CHANGE', detail = N'primary key does not exist';
        return;
    end;

    -- A foreign key that references this primary key blocks the drop.
    if exists
    (
        select 1
        from sys.foreign_keys fk
        where fk.referenced_object_id = @table_id
          and fk.key_index_id         = @pk_index_id
    )
        throw 50010, N'drop_primary_key: the primary key is referenced by a foreign key; drop the foreign key first.', 1;

    declare @ddl nvarchar(max) =
        N'alter table ' + quotename(@schema) + N'.' + quotename(@tbl)
        + N' drop constraint ' + quotename(@pk_name) + N';';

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

        select status = N'DROPPED', detail = N'primary key dropped';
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

/*  =============================================
    $(SchemaName).drop_pk
    =============================================
    Thin wrapper; all behavior and errors are those of $(SchemaName).drop_primary_key.

    Example:
        exec $(SchemaName).drop_pk @spec = N'{ "table": "products" }';
    ============================================= */
create or alter procedure $(SchemaName).drop_pk
    @spec nvarchar(max)
as
begin
    set nocount on;

    exec $(SchemaName).drop_primary_key @spec
end
go