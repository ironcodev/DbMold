set ansi_nulls on;
go

set quoted_identifier on;
go
-- =============================================
-- $(SchemaName).create_column
-- =============================================
-- Creates or converges a column on a table from a JSON spec. Idempotent:
-- re-running with the same @spec is safe and produces no side effects.
--
-- Input:
--   @spec  JSON document with the following shape:
--
--   {
--     "table":        "sales.Products",          -- required, dotted name
--     "name":         "DiscountPrice",           -- required
--     "type":         "int",                     -- required unless "computed"
--     "nullable":     true,                      -- optional, default false
--     "sparse":       true,                      -- optional, default false
--     "identity":     { "seed": 1, "increment": 1 },  -- optional
--     "default":      "0",                       -- optional, SQL expression
--     "default_name": "DF_Products_DiscountPrice",-- optional
--     "computed":     { "expression": "Qty * Price", "persisted": true }, -- optional
--     "dryRun":       false,                     -- optional, default false
--     "timeout":      10000                      -- optional, lock timeout ms
--   }
--
--   "type" follows T-SQL declaration syntax and is parsed by parse_type
--   (e.g. 'varchar(100)', 'decimal(18,2)', 'nvarchar(max)', 'datetime2(7)').
--   When "computed" is supplied, "type" and the identity/sparse/default fields
--   are ignored; the computed expression and persisted flag are the contract.
--
-- Result:
--   Returns one row:  status, detail
--     status  'CREATED' | 'ALTERED' | 'NO CHANGE' | 'DRY RUN'
--     detail  human-readable summary, or the T-SQL that would be run for
--             a dry run. On error, no row is returned; the caller gets a
--             throw instead. The status row is the pipeline's control
--             signal; informational messages are returned only through
--             this result row (no duplicate message-stream output).
--
-- Behavior:
--   create  (column absent)
--     Adds the column with type, nullable, sparse, identity, computed,
--     and default (if supplied) in one alter table.
--
--   alter   (column present)
--     - type       : widening, narrowing (with data check), or lateral
--                    nvarchar<->varchar (with data and collation checks),
--                    as classified by _column_type_change. Family changes
--                    and unsupported conversions are refused.
--     - nullable   : toggled; null -> not null scans existing rows first.
--     - sparse     : toggled.
--     - default    : added or replaced only when "default" is supplied;
--                    delegated to create_default inside the same
--                    transaction and lock.
--     - identity   : must match the existing column; cannot be added to
--                    or removed from an existing column.
--     - computed   : expression and persisted flag must match the
--                    existing column; the formula cannot be changed.
--
--   The default is never touched when "default" is absent from @spec,
--   even if the column currently has one. To remove a default, use
--   drop_default explicitly.
--
-- Safety:
--   - sp_getapplock on db.schema.table, exclusive, for the duration of
--     the transaction. Concurrent create_column calls on the same table
--     serialize instead of racing.
--   - Uses a transaction when called standalone, or a savepoint when called
--     inside a caller-owned transaction. It commits/rolls back only a
--     transaction it started; caller-owned transactions remain caller-owned.
--   - Any committable failure rolls back this helper's work. If a caller-owned
--     transaction becomes uncommittable, the caller must roll it back.
--   - Column dependencies (index, FK, computed column, view, module) are
--     detected via column_dependencies and refuse the alter with a
--     message naming the blocker. Drop or alter the dependent object
--     first, or apply the change manually.
--
-- Reserved error states:
--   50000  invalid @spec (missing table/name/type)
--   50001  target table does not exist
--   50002  invalid type declaration
--   50003  could not acquire app lock within timeout
--   50010  column has a blocking dependency
--   50011  existing column is IDENTITY; cannot convert
--   50012  existing column is not IDENTITY; cannot convert
--   50013  existing column is computed; cannot convert
--   50014  existing column is not computed; cannot convert
--   50015  computed expression differs from existing column
--   50016  type change is forbidden (different family or unsupported)
--   50017  existing rows would not fit the target type or not null
--   50018  Unicode-to-non-Unicode change requires an explicit collate
--   50019  specified collation matches the current one (no-op change)
--   50020  caller transaction is not committable
--
-- Examples:
--   exec m.create_column @spec = N'{
--     "table": "sales.Products",
--     "name": "DiscountPrice",
--     "type": "int",
--     "nullable": true,
--     "default": "0"
--   }';
--
--   exec m.create_column @spec = N'{
--     "table": "sales.Products",
--     "name": "Total",
--     "computed": { "expression": "Qty * Price", "persisted": true }
--   }';
--
--   exec m.create_column @spec = N'{
--     "table": "sales.Products",
--     "name": "Notes",
--     "type": "nvarchar(500)",
--     "nullable": true,
--     "dryRun": true
--   }';
--
-- Depends on:
--      $(SchemaName).parse_table_name
--      $(SchemaName).table_exists
--      $(SchemaName).parse_type
--      $(SchemaName).column_exists
--      $(SchemaName).column_info
--      $(SchemaName).column_dependencies
--      $(SchemaName).computed_definition_equals
--      $(SchemaName)._column_type_change
--      $(SchemaName).default_exists
--      $(SchemaName).create_default
-- =============================================
create or alter procedure $(SchemaName).create_column
(
    @spec nvarchar(max)
)
as
begin
    set nocount on;
    set xact_abort off;

    ------------------------------------------------------------------
    -- 1. Parse @spec
    ------------------------------------------------------------------
    declare @table        nvarchar(1000),
            @name         nvarchar(500),
            @type         nvarchar(4000),
            @nullable     bit,
            @sparse       bit = 0,
            @default      nvarchar(max),
            @default_name nvarchar(500),
            @identity     bit = 0,
            @seed         bigint,
            @increment    bigint,
            @computed     bit = 0,
            @expression   nvarchar(max),
            @persisted    bit = 0,
            @dry_run      bit = 0,
            @timeout      int = 10000;

    begin try
        select
            @table        = j.[table],
            @name         = j.[name],
            @type         = j.[type],
            @nullable     = j.[nullable],
            @sparse       = isnull(j.[sparse], 0),
            @default      = j.[default],
            @default_name = j.default_name,
            @identity     = case when j.[identity] is not null then 1 else 0 end,
            @seed         = TRY_CAST(json_value(@spec, '$.identity.seed')      as bigint),
            @increment    = TRY_CAST(json_value(@spec, '$.identity.increment') as bigint),
            @computed     = case when j.computed is not null then 1 else 0 end,
            @expression   = json_value(@spec, '$.computed.expression'),
            @persisted    = isnull(TRY_CAST(json_value(@spec, '$.computed.persisted') as bit), 0),
            @dry_run      = isnull(TRY_CAST(json_value(@spec, '$.dryRun')  as bit), 0),
            @timeout      = isnull(TRY_CAST(json_value(@spec, '$.timeout') as int), 10000)
        from openjson(@spec)
        with
        (
            [table]        nvarchar(1000) '$.table',
            [name]         nvarchar(500)  '$.name',
            [type]         nvarchar(4000) '$.type',
            [nullable]     bit            '$.nullable',
            [sparse]       bit            '$.sparse',
            [default]      nvarchar(max)  '$.default',
            default_name   nvarchar(500)  '$.default_name',
            [identity]     nvarchar(max)  '$.identity'   as JSON,
            computed       nvarchar(max)  '$.computed'   as JSON
        ) as j;

        if @table is null or @name is null
        begin
            ;throw 50000, N'create_column: @spec must contain "table" and "name".', 1;
        end

        if @computed = 0 and @type is null
        begin
            ;throw 50000, N'create_column: @spec must contain "type" unless "computed" is provided.', 1;
        end

        ------------------------------------------------------------------
        -- 2. Resolve names, validate table
        ------------------------------------------------------------------
        declare @db     sysname, @schema sysname, @tbl sysname;

        select @db = [db], @schema = [schema], @tbl = [table]
        from $(SchemaName).parse_table_name(@table);

        if @db is null set @db = db_name();
        if @schema is null set @schema = N'dbo';

        if $(SchemaName).table_exists(@table) = 0
        begin
            ;throw 50001, N'create_column: target table does not exist.', 1;
        end

        declare @full_table  nvarchar(1500) = quotename(@schema) + N'.' + quotename(@tbl);
        declare @full_column nvarchar(1500) = @full_table + N'.' + quotename(@name);
        declare @msg_type    nvarchar(2048)

        ------------------------------------------------------------------
        -- 3. Validate type (unless computed)
        ------------------------------------------------------------------
        declare @t table (
            normalized_type  nvarchar(4000),
            type_name        nvarchar(500),
            system_type_id   int,
            user_type_id     int,
            is_user_defined  bit,
            is_valid         bit,
            validation_error nvarchar(max),
            collation_name   nvarchar(500),
            char_length      int,
            byte_length      int,
            precision        int,
            scale            int,
            fractional_scale int,
            is_nullable      bit
        );

        if @computed = 0
        begin
            insert @t
            select
                normalized_type,
                type_name,
                system_type_id,
                user_type_id,
                is_user_defined,
                is_valid,
                validation_error,
                collation_name,
                char_length,
                byte_length,
                precision,
                scale,
                fractional_scale,
                is_nullable
            from $(SchemaName).parse_type(@type);

            if (select is_valid from @t) = 0
            begin
                set @msg_type =
                    N'create_column: ' + isnull((select validation_error from @t), N'invalid type.');
                ;throw 50002, @msg_type, 1;
            end
        end

        declare @t_is_nullable bit

        set @t_is_nullable = isnull((select is_nullable from @t), 0)

        if @nullable is null
            set @nullable = @t_is_nullable

        if @nullable = 0 and @t_is_nullable = 1
        begin
            set @msg_type =
                N'create_column: nullabality conflict. column is set explicitly not nullable, but its "type" says it is nullable.';
            ;throw 50002, @msg_type, 1;
        end

        ------------------------------------------------------------------
        -- 4. Applock + transaction
        ------------------------------------------------------------------
        declare @lock_resource nvarchar(255) =
            N'create_column:' + quotename(@db) + N'.' + quotename(@schema) + N'.' + quotename(@tbl);

        declare @lock_rc int;
        declare @started_transaction bit = 0;
        declare @savepoint_created bit = 0;

        begin try
            -- Respect a transaction owned by the caller. A savepoint lets
            -- this procedure undo its own work without rolling back the
            -- caller's transaction.
            if @@trancount = 0
            begin
                begin transaction;
                set @started_transaction = 1;
            end
            else
            begin
                if xact_state() <> 1
                begin
                    ;throw 50020, N'create_column: the caller transaction is not committable.', 1;
                end

                save transaction create_column_savepoint;
                set @savepoint_created = 1;
            end

            -- Transaction-owned application locks require an active
            -- transaction, so acquire the lock only after transaction setup.
            exec @lock_rc = sp_getapplock
                 @Resource    = @lock_resource,
                 @LockMode    = N'Exclusive',
                 @LockOwner   = N'Transaction',
                 @LockTimeout = @timeout;

            if @lock_rc < 0
            begin
                ;throw 50003, N'create_column: could not acquire lock within timeout.', 1;
            end
            ------------------------------------------------------------------
            -- 5. create path
            ------------------------------------------------------------------
            if $(SchemaName).column_exists(@full_column) = 0
            begin
                declare @ddl nvarchar(max) =
                    N'alter table ' + @full_table + N' ADD ' + quotename(@name) + N' ';

                if @computed = 1
                begin
                    set @ddl += N'as (' + @expression + N')'
                             + case when @persisted = 1 then N' PERSISTED' else N'' end;
                end
                else
                begin
                    set @ddl += (select normalized_type from @t)
                             + case when @identity = 1
                                        then N' IDENTITY(' + cast(isnull(@seed, 1) as nvarchar(20))
                                             + N',' + cast(isnull(@increment, 1) as nvarchar(20)) + N')'
                                        else N'' end
                             + case when @sparse = 1 then N' SPARSE' else N'' end
                             + case when @nullable = 1 then N' null' else N' not null' end
                             + case when @default is not null
                                        then N' constraint ' + quotename(isnull(@default_name, N'DF_' + @tbl + N'_' + @name))
                                             + N' DEFAULT ' + @default
                                        else N'' end;
                end

                if @dry_run = 1
                begin
                    if @started_transaction = 1
                        commit transaction;

                    select status = N'DRY RUN', detail = @ddl;
                    return;
                end

                exec sp_executesql @ddl;

                if @started_transaction = 1
                    commit transaction;

                declare @msg_new nvarchar(4000) = N'create_column: ' + @full_column + N' -> CREATED';

                select status = N'CREATED', detail = N'column added';
                return;
            end

            ------------------------------------------------------------------
            -- 6. alter path: read current state
            ------------------------------------------------------------------
            declare @ci table (
                type_name            nvarchar(500),
                system_type_id       int,
                user_type_id         int,
                max_length           int,
                [precision]          int,
                scale                int,
                collation_name       nvarchar(500),
                is_nullable          bit,
                is_identity          bit,
                is_computed          bit,
                is_sparse            bit,
                default_value   nvarchar(max),
                computed_definition  nvarchar(max)
            );

            insert @ci
            select
                type_name,
                system_type_id,
                user_type_id,
                max_length,
                [precision],
                scale,
                collation_name,
                is_nullable,
                is_identity,
                is_computed,
                is_sparse,
                default_value,
                computed_definition
            from $(SchemaName).column_info(@full_column);

            declare @cur table (
                type_name           nvarchar(500),
                system_type_id      int,
                max_length          int,
                [precision]         int,
                scale               int,
                collation_name      nvarchar(500),
                is_nullable         bit,
                is_identity         bit,
                is_computed         bit,
                is_sparse           bit,
                default_value       nvarchar(max),
                computed_definition nvarchar(max)
            );
            insert @cur
            select
                type_name,
                system_type_id,
                max_length,
                [precision],
                scale,
                collation_name,
                is_nullable,
                is_identity,
                is_computed,
                is_sparse,
                default_value,
                computed_definition
            from @ci;

            ------------------------------------------------------------------
            -- 7. Dependency gate
            ------------------------------------------------------------------
            declare @deps table (dependency nvarchar(1000), type nvarchar(64));
            insert @deps
            select dependency, type
            from $(SchemaName).column_dependencies(@full_column);

            declare @blocker nvarchar(1000), @blocker_type nvarchar(64);
            select top (1)
                   @blocker      = dependency,
                   @blocker_type = type
            from @deps
            where type in (N'index', N'foreign key', N'computed column', N'view', N'module')
            order by
                case type
                    when N'index'           then 1
                    when N'foreign key'     then 2
                    when N'computed column' then 3
                    when N'view'            then 4
                    when N'module'          then 5
                    else 99
                end;

            if @blocker is not null
            begin
                declare @dep_msg nvarchar(4000) =
                    N'create_column: cannot alter column because it is referenced by '
                    + case @blocker_type
                          when N'index'           then N'index '
                          when N'foreign key'     then N'foreign key '
                          when N'computed column' then N'computed column '
                          when N'view'            then N'view '
                          when N'module'          then N'module '
                          else N'dependency '
                      end
                    + @blocker
                    + N'. Drop or alter the dependent object first, or change the column manually.';
                ;throw 50010, @dep_msg, 1;
            end

            ------------------------------------------------------------------
            -- 8. Identity and computed must match, not change
            ------------------------------------------------------------------
            if (select is_identity from @cur) = 1 and @identity = 0
            begin
                ;throw 50011, N'create_column: existing column is IDENTITY; cannot convert.', 1;
            end
            if (select is_identity from @cur) = 0 and @identity = 1
            begin
                ;throw 50012, N'create_column: existing column is not IDENTITY; cannot convert.', 1;
            end

            if (select is_computed from @cur) = 1 and @computed = 0
            begin
                ;throw 50013, N'create_column: existing column is computed; cannot convert to a regular column.', 1;
            end
            if (select is_computed from @cur) = 0 and @computed = 1
            begin
                ;throw 50014, N'create_column: existing column is not computed; cannot convert to computed.', 1;
            end

            if @computed = 1
            begin
                declare @cur_expr nvarchar(max) = (select computed_definition from @cur);
                if $(SchemaName).computed_definition_equals(@cur_expr, @expression) = 0
                begin
                    ;throw 50015, N'create_column: computed expression differs from existing column.', 1;
                end
            end

            ------------------------------------------------------------------
            -- 9. Build the alter statements needed
            ------------------------------------------------------------------
            declare @alter_type       bit = 0,
                    @alter_nullable   bit = 0,
                    @alter_sparse     bit = 0,
                    @alter_default    bit = 0,
                    @new_type         nvarchar(4000),
                    @new_collation    sysname;

            -- 9a. Type change
            if @computed = 0
            begin
                declare @from_type      nvarchar(128) = (select type_name       from @cur),
                        @from_length    int           = (select max_length      from @cur),
                        @from_precision int           = (select [precision]     from @cur),
                        @from_scale     int           = (select scale           from @cur),
                        @cur_collation  sysname       = (select collation_name  from @cur),
                        @to_type        nvarchar(128) = (select type_name       from @t),
                        @to_length      int           = (select byte_length     from @t),
                        @to_precision   int           = (select precision       from @t),
                        @to_scale       int           = (select scale           from @t),
                        @spec_collation sysname       = (select collation_name  from @t);

                if @from_type <> @to_type
                   or @from_length <> @to_length
                   or isnull(@from_precision, -1) <> isnull(@to_precision, -1)
                   or isnull(@from_scale, -1)     <> isnull(@to_scale, -1)
                begin
                    declare @cls nvarchar(20),
                            @needs_data_check bit,
                            @needs_collation_check bit,
                            @reason nvarchar(4000);

                    select
                        @cls = [class],
                        @needs_data_check = requires_data_check,
                        @needs_collation_check = requires_collation_check,
                        @reason = reason
                    from $(SchemaName)._column_type_change(
                        @from_type, @from_length, @from_precision, @from_scale,
                        @to_type,   @to_length,   @to_precision,   @to_scale
                    );

                    if @cls = N'forbidden'
                    begin
                        declare @msg_forbid nvarchar(2048) = N'create_column: ' + @reason;
                        ;throw 50016, @msg_forbid, 1;
                    end

                    if @needs_data_check = 1
                    begin
                        declare @bad int;

                        declare @chk nvarchar(max) =
                            N'select @b = count(*) from ' + @full_table
                            + N' where ' + quotename(@name) + N' is not null and ('
                            + N'TRY_CAST(' + quotename(@name) + N' as '
                            + (select normalized_type from @t) + N') is null';

                        -- Detect silent truncation when narrowing varchar or nvarchar.
                        -- datalength measures bytes, which matches SQL Server's length
                        -- semantics for these types.
                        if @from_type = @to_type
                        and @from_type in (N'varchar', N'nvarchar')
                        and @to_length >= 0
                        begin
                            set @chk +=
                                N' or datalength(' + quotename(@name) + N') > @target_bytes';
                        end

                        set @chk += N');';

                        exec sp_executesql
                            @chk,
                            N'@b int output, @target_bytes int',
                            @b = @bad output,
                            @target_bytes = @to_length;

                        if @bad > 0
                        begin
                            declare @msg_data nvarchar(2048) =
                                N'create_column: ' + @reason
                                + N' (' + cast(@bad as nvarchar(20)) + N' row(s) would not fit).';

                            ;throw 50017, @msg_data, 1;
                        end
                    end

                    if @needs_collation_check = 1
                    begin
                        if @spec_collation is null
                        begin
                            ;throw 50018, N'create_column: Unicode-to-non-Unicode change requires an explicit collate clause in @spec.type.', 1;
                        end
                        if @spec_collation = @cur_collation
                        begin
                            ;throw 50019, N'create_column: specified collation matches the current one; the encoding change has no effect.', 1;
                        end

                        set @new_collation = @spec_collation;
                    end

                    set @alter_type = 1;
                    set @new_type   = (select normalized_type from @t)
                                    + case when @needs_collation_check = 1
                                                then N' collate ' + @new_collation
                                                else N'' end;
                end
            end

            -- 9b. Nullable
            if (select is_nullable from @cur) <> @nullable
            begin
                if (select is_nullable from @cur) = 1 and @nullable = 0
                begin
                    declare @has_nulls bit = 0;
                    declare @sql_chk nvarchar(max) =
                        N'select @h = case when exists (select 1 from ' + @full_table
                        + N' where ' + quotename(@name) + N' is null) then 1 else 0 end;';
                    exec sp_executesql @sql_chk, N'@h bit output', @h = @has_nulls output;

                    if @has_nulls = 1
                    begin
                        ;throw 50017, N'create_column: cannot set not null; column contains NULLs.', 1;
                    end
                end
                set @alter_nullable = 1;
            end

            -- 9c. Sparse
            if (select is_sparse from @cur) <> @sparse
                set @alter_sparse = 1;

            -- 9d. Default: delegate to create_default, only when @default is supplied
            if @default is not null
               and $(SchemaName).default_exists(@full_column, @default) = 0
                set @alter_default = 1;

            ------------------------------------------------------------------
            -- 10. No change?
            ------------------------------------------------------------------
            if @alter_type = 0 and @alter_nullable = 0 and @alter_sparse = 0 and @alter_default = 0
            begin
                if @started_transaction = 1
                    commit transaction;

                select status = N'NO CHANGE', detail = N'column already matches spec';
                return;
            end

            ------------------------------------------------------------------
            -- 11. Apply column-level DDL
            ------------------------------------------------------------------
            declare @ddl2 nvarchar(max) = N'';

            if @alter_type = 1
                set @ddl2 += N'alter table ' + @full_table
                          + N' alter COLUMN ' + quotename(@name) + N' ' + @new_type
                          + case
                                when @alter_nullable = 1
                                    then case when @nullable = 1 then N' null' else N' not null' end
                                else case when (select is_nullable from @cur) = 1 then N' null' else N' not null' end
                            end
                          + N'; ';

            if @alter_nullable = 1 and @alter_type = 0
                set @ddl2 += N'alter table ' + @full_table
                          + N' alter COLUMN ' + quotename(@name) + N' ' + (select normalized_type from @t)
                          + case when @nullable = 1 then N' null' else N' not null' end
                          + N'; ';

            if @alter_sparse = 1
                set @ddl2 += N'alter table ' + @full_table
                        + N' alter COLUMN ' + quotename(@name)
                        + case
                                when @sparse = 1 then N' ADD SPARSE'
                                else N' drop SPARSE'
                            end
                        + N'; ';

            if @dry_run = 1
            begin

                if @alter_default = 1
                begin
                    declare @dry_default nvarchar(max) =
                        N'exec ' + quotename(N'$(SchemaName)') + N'.create_default @column = '
                        + quotename(@full_column, '''') + N', @value = '
                        + quotename(@default, '''')
                        + case when @default_name is not null
                                    then N', @name = ' + quotename(@default_name, '''')
                                    else N'' end + N';';
                end

                if @started_transaction = 1
                    commit transaction;

                select status = N'DRY RUN', detail = @ddl2
                       + case when @alter_default = 1
                                   then N' -- plus create_default for ' + @full_column
                                   else N'' end;
                return;
            end

            if @ddl2 <> N''
                exec sp_executesql @ddl2;

            ------------------------------------------------------------------
            -- 12. Apply default via helper (same transaction, same lock)
            ------------------------------------------------------------------
            if @alter_default = 1
                exec $(SchemaName).create_default
                     @column = @full_column,
                     @value  = @default,
                     @name   = @default_name;

            if @started_transaction = 1
                commit transaction;

            declare @msg_alt nvarchar(4000) = N'create_column: ' + @full_column + N' -> ALTERED';

            select status = N'ALTERED', detail = @ddl2
                   + case when @alter_default = 1
                               then N' -- default synced via create_default'
                               else N'' end;
        end try
        begin catch
            if @started_transaction = 1
            begin
                -- This procedure owns the transaction, so it can roll it
                -- back completely (including releasing its applock).
                if xact_state() <> 0
                    rollback transaction;
            end
            else if @savepoint_created = 1 and xact_state() = 1
            begin
                -- The caller owns the transaction. Undo only this
                -- procedure's work; never roll back the caller's transaction.
                rollback transaction create_column_savepoint;
            end
            -- If xact_state() = -1 in a caller-owned transaction, SQL Server
            -- does not permit rollback to a savepoint. Leave the full rollback
            -- decision to the caller.
            ;throw;
        end catch
    end try
    begin catch
        ;throw;
    end catch
end
go

create or alter procedure $(SchemaName).create_col
(
    @spec nvarchar(max)
)
as
begin
    set nocount on;

    exec $(SchemaName).create_column @spec
end
go