-- =============================================
-- $(SchemaName).rename_column
-- =============================================
-- Renames a column from a JSON specification. Dependent computed columns are
-- saved, dropped and re-created with the new name; related constraint and
-- index names that contain the old column name are renamed too.
--
-- Input (@spec nvarchar(1000)):
/*
     {
       "from":    "sales.Products.Price",  -- required, full column reference
       "to":      "RealPrice",             -- required, new column name
       "dryRun":  false,                   -- optional, default false
       "timeout": 10000                    -- optional, lock timeout ms
     }
*/
--
--   "from" accepts 'Table.Column', 'Schema.Table.Column',
--   'Db.Schema.Table.Column', or '[sales].[My.Table].[My.Column]'.
--
-- Result: one row (status, detail).
--   status  'RENAMED' | 'NO CHANGE' | 'DRY RUN'
--   detail  human summary, or the SQL for a dry run.
--
-- Behavior:
--   - A missing table or column prints a warning and is a no-op
--     ('NO CHANGE'); it does not raise.
--   - Computed columns that depend on the column are saved (definition and
--     is_persisted), dropped, and re-created after the rename with the new
--     column name substituted in their definition.
--   - Check constraints that reference the column are saved (definition,
--     is_not_trusted, is_disabled, is_not_for_replication), dropped, and
--     re-created after the rename. SQL Server blocks renaming a column that a
--     check constraint references (error 15336), so this step is required.
--   - Related default, check, foreign-key, primary-key, unique-constraint and
--     index names are renamed when the old column name appears as an
--     underscore-delimited token in the object name and the object is not
--     system-named. Only the column token changes, so the project naming
--     contract is preserved (e.g. DF_Orders_Price -> DF_Orders_RealPrice).
--   - Owns a transaction and an application lock on the table.
--
-- Error states:
--   50000 invalid spec / invalid column reference / target column exists
--   50003 app-lock timeout
--   50010 dependency block (indexed computed column, name collision)
--   50020 caller transaction is not committable
--
-- Raises:
--   50000 invalid spec / invalid column reference / target column exists
--   50003 app-lock timeout
--   50010 dependency block (indexed computed column, name collision)
--   50020 caller transaction is not committable
--
/*
Examples:
   Input (@spec nvarchar(1000))
   {
     "from":    "sales.Products.Price",
     "to":      "RealPrice",
     "dryRun":  false,
     "timeout": 10000
   }

     exec m.rename_column @spec = N'{
       "from": "sales.Products.Price",
       "to":   "RealPrice"
     }';

     exec m.rename_column @spec = N'{
       "from":   "sales.Products.Price",
       "to":     "RealPrice",
       "dryRun": true
     }';
*/
-- Depends on:
--      $(SchemaName)._validate_json_spec
--      $(SchemaName).is_empty
--      $(SchemaName).parse_column_name
--      $(SchemaName).column_dependencies
-- =============================================
create or alter procedure $(SchemaName).rename_column
    @spec nvarchar(1000)
as
begin
    set nocount on;
    set xact_abort off;

    -- ---------------------------------------------------------
    -- 1. Parse and validate the spec.
    -- ---------------------------------------------------------
    declare
        @from_ref   nvarchar(1035),
        @to         nvarchar(256),
        @dry_run    bit = 0,
        @timeout    int = 10000,
        @vjr        int,
        @_spec      nvarchar(max);

    exec @vjr = $(SchemaName)._validate_json_spec N'rename_column', N'object', @spec, @_spec out;

    if @vjr = 0
        return;

    select
        @from_ref = j.[from],
        @to       = j.[to],
        @dry_run  = isnull(j.[dryRun], 0),
        @timeout  = isnull(j.[timeout], 10000)
    from openjson(@_spec)
    with
    (
        [from]   nvarchar(1035) N'$.from',
        [to]     nvarchar(256)  N'$.to',
        [dryRun] bit            N'$.dryRun',
        [timeout] int           N'$.timeout'
    ) j;

    if $(SchemaName).is_empty(@from_ref) = 1
        throw 50000, N'rename_column: "from" is required.', 1;

    if $(SchemaName).is_empty(@to) = 1
        throw 50000, N'rename_column: "to" is required.', 1;

    if len(@to) > 128
        throw 50000, N'rename_column: "to" exceeds 128 characters.', 1;

    declare
        @db       sysname,
        @schema   sysname,
        @table    sysname,
        @col      sysname,
        @table_id int;

    select
        @table_id = p.[object_id],
        @db       = p.[db],
        @schema   = p.[schema],
        @table    = p.[table],
        @col      = p.[column]
    from $(SchemaName).parse_column_name(@from_ref) p;

    if @col is null or @schema is null or @table is null
        throw 50000, N'rename_column: invalid column reference.', 1;

    if @db <> db_name()
        throw 50000, N'rename_column: cross-database column references are not supported.', 1;

    -- Missing table (hence missing column): warning, not an error.
    if @table_id is null
    begin
        print N'rename_column: column "' + @from_ref + N'" does not exist; nothing to do.';

        select status = N'NO CHANGE', detail = N'column does not exist';
        return;
    end;

    declare @column_id int;

    select @column_id = [column_id]
    from sys.columns
    where [object_id] = @table_id
      and [name] = @col;

    -- Missing column: warning, not an error.
    if @column_id is null
    begin
        print N'rename_column: column "' + @from_ref + N'" does not exist; nothing to do.';

        select status = N'NO CHANGE', detail = N'column does not exist';
        return;
    end;

    -- Same name (under the database collation): nothing to do.
    if @to = @col
    begin
        select status = N'NO CHANGE', detail = N'column already has the requested name';
        return;
    end;

    if exists
    (
        select 1
        from sys.columns
        where [object_id] = @table_id
          and [name] = @to
    )
        throw 50000, N'rename_column: the target column already exists.', 1;

    declare
        @full_table      nvarchar(1000) = quotename(@schema) + N'.' + quotename(@table),
        @quoted_source   nvarchar(1035) = quotename(@schema) + N'.' + quotename(@table) + N'.' + quotename(@col),
        @lock_resource   nvarchar(255)  = N'rename_column:' + quotename(@db) + N'.' + quotename(@schema) + N'.' + quotename(@table),
        @lock_rc         int,
        @started_transaction bit = 0,
        @savepoint_created   bit = 0;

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
                throw 50020, N'rename_column: the caller transaction is not committable.', 1;

            save transaction rename_column_savepoint;
            set @savepoint_created = 1;
        end;

        exec @lock_rc = sp_getapplock
            @Resource    = @lock_resource,
            @LockMode    = N'Exclusive',
            @LockOwner   = N'Transaction',
            @LockTimeout = @timeout;

        if @lock_rc < 0
            throw 50003, N'rename_column: could not acquire lock within timeout.', 1;

        -- Re-read under the lock in case a concurrent call changed things.
        select @column_id = [column_id]
        from sys.columns
        where [object_id] = @table_id
          and [name] = @col;

        if @column_id is null
        begin
            if @started_transaction = 1
                commit transaction;

            print N'rename_column: column "' + @from_ref + N'" does not exist; nothing to do.';

            select status = N'NO CHANGE', detail = N'column does not exist';
            return;
        end;

        if exists
        (
            select 1
            from sys.columns
            where [object_id] = @table_id
              and [name] = @to
        )
            throw 50000, N'rename_column: the target column already exists.', 1;

        -- ---------------------------------------------------------
        -- 3. Find computed columns that depend on the column.
        -- ---------------------------------------------------------
        declare @computed table
        (
            [column_id]       int          not null primary key,
            [name]            sysname      not null,
            [definition]      nvarchar(max) null,
            [new_definition]  nvarchar(max) null,
            [is_persisted]    bit          not null
        );

        -- Project API first: column_dependencies reports every computed
        -- column that references this column.
        insert into @computed
        (
            [column_id],
            [name],
            [definition],
            [is_persisted]
        )
        select distinct
            c.[column_id],
            c.[name],
            cc.[definition],
            cc.[is_persisted]
        from            $(SchemaName).column_dependencies(@from_ref) d
            cross apply $(SchemaName).parse_column_name(d.[dependency]) p
            inner join  sys.columns c
                on  c.[object_id] = p.[object_id]
                and c.[name]      = p.[column]
            inner join  sys.computed_columns cc
                on  cc.[object_id] = c.[object_id]
                and cc.[column_id] = c.[column_id]
        where d.[type] = N'computed column'
          and p.[column] is not null
          and c.[object_id] = @table_id;

        -- Fallback for computed columns whose dependencies are not tracked in
        -- sys.sql_expression_dependencies (non-persisted columns). SQL Server
        -- stores the substituted identifiers bracketed, so an exact token
        -- search is safe here.
        insert into @computed
        (
            [column_id],
            [name],
            [definition],
            [is_persisted]
        )
        select
            cc.[column_id],
            cc.[name],
            cc.[definition],
            cc.[is_persisted]
        from sys.computed_columns cc
        where cc.[object_id] = @table_id
          and not exists
          (
              select 1
              from @computed x
              where x.[column_id] = cc.[column_id]
          )
          and (
                  charindex(quotename(@col), cc.[definition]) > 0
                  or charindex(N'"' + @col + N'"', cc.[definition]) > 0
              );

        if exists (select 1 from @computed where [definition] is null)
            throw 50010, N'rename_column: cannot read a dependent computed column definition; check permissions.', 1;

        -- A computed column that backs an index cannot be dropped.
        if exists
        (
            select 1
            from            @computed c
                inner join  sys.index_columns ic
                    on  ic.[object_id] = @table_id
                    and ic.[column_id] = c.[column_id]
            where ic.[index_id] > 0
        )
            throw 50010, N'rename_column: a computed column that depends on this column is indexed; drop the index first.', 1;

        -- A check constraint on a computed column blocks the drop too.
        if exists
        (
            select 1
            from            @computed c
                inner join  sys.check_constraints cc
                    on  cc.[parent_object_id] = @table_id
            where charindex(quotename(c.[name]), cc.[definition]) > 0
        )
            throw 50010, N'rename_column: a check constraint references a dependent computed column; drop the constraint first.', 1;

        -- Another computed column that depends on one of the columns being
        -- dropped must be handled by the caller first.
        if exists
        (
            select 1
            from            @computed c
                inner join  sys.sql_expression_dependencies d
                    on  d.[referenced_id]       = @table_id
                    and d.[referenced_minor_id] = c.[column_id]
                inner join  sys.computed_columns cc
                    on  cc.[object_id] = d.[referencing_id]
                    and cc.[column_id] = d.[referencing_minor_id]
            where not exists
            (
                select 1
                from @computed x
                where x.[column_id] = cc.[column_id]
            )
        )
            throw 50010, N'rename_column: another computed column depends on a computed column being recreated; drop it first.', 1;

        -- Substitute the new column name in each computed definition.
        declare
            @cid      int,
            @cname    sysname,
            @cdef     nvarchar(max),
            @cpersist bit,
            @newdef   nvarchar(max),
            @pos      int,
            @before   nchar(1),
            @after    nchar(1);

        declare computed_cursor cursor local fast_forward for
        select
            [column_id],
            [name],
            [definition],
            [is_persisted]
        from @computed
        order by [column_id];

        open computed_cursor;

        fetch next from computed_cursor into @cid, @cname, @cdef, @cpersist;

        while @@fetch_status = 0
        begin
            set @newdef = @cdef;

            -- SQL Server stores identifiers bracketed; quotename also escapes
            -- embedded ] characters.
            set @newdef = replace(@newdef, quotename(@col), quotename(@to));
            set @newdef = replace(@newdef, N'"' + @col + N'"', N'"' + @to + N'"');

            -- Safety net for a definition that was not normalized with
            -- brackets. Only run when there is no bracketed identifier at all,
            -- so numeric literals are not mistaken for the column.
            if charindex(N'[', @newdef) = 0 and @col not like N'[0-9]%'
            begin
                set @pos = 1;

                while 1 = 1
                begin
                    set @pos = charindex(@col, @newdef, @pos);

                    if @pos = 0
                        break;

                    set @before = case when @pos > 1 then substring(@newdef, @pos - 1, 1) end;
                    set @after  = case when @pos + len(@col) <= len(@newdef) then substring(@newdef, @pos + len(@col), 1) end;

                    if (@before is null or @before not like N'[A-Za-z0-9_@#$]')
                       and (@after is null or @after not like N'[A-Za-z0-9_@#$]')
                    begin
                        set @newdef = stuff(@newdef, @pos, len(@col), @to);
                        set @pos = @pos + len(@to);
                    end
                    else
                        set @pos = @pos + 1;
                end;
            end;

            update @computed
            set [new_definition] = @newdef
            where [column_id] = @cid;

            fetch next from computed_cursor into @cid, @cname, @cdef, @cpersist;
        end;

        close computed_cursor;
        deallocate computed_cursor;

        if exists (select 1 from @computed where [new_definition] is null)
            throw 50010, N'rename_column: could not build a dependent computed column definition.', 1;

        -- ---------------------------------------------------------
        -- 4. Collect related objects whose names contain the column name.
        -- ---------------------------------------------------------

        -- Check constraints that reference the column (column-level or
        -- table-level). They are enforced dependencies: SQL Server refuses to
        -- rename a column they reference, so they must be dropped and
        -- re-created around the rename like computed columns.
        declare @checks table
        (
            [object_id]              int          not null primary key,
            [name]                   sysname      not null,
            [definition]             nvarchar(max) null,
            [is_system_named]        bit          not null,
            [is_disabled]            bit          not null,
            [is_not_trusted]         bit          not null,
            [is_not_for_replication] bit          not null,
            [new_name]               sysname      null,
            [new_definition]         nvarchar(max) null
        );

        insert into @checks
        (
            [object_id],
            [name],
            [definition],
            [is_system_named],
            [is_disabled],
            [is_not_trusted],
            [is_not_for_replication]
        )
        select
            cc.[object_id],
            cc.[name],
            cc.[definition],
            cc.[is_system_named],
            cc.[is_disabled],
            cc.[is_not_trusted],
            cc.[is_not_for_replication]
        from sys.check_constraints cc
        where cc.[parent_object_id] = @table_id
          and (
                  cc.[parent_column_id] = @column_id
                  or exists
                     (
                         select 1
                         from sys.sql_expression_dependencies d
                         where d.[referencing_id]       = cc.[object_id]
                           and d.[referenced_id]        = @table_id
                           and d.[referenced_minor_id]  = @column_id
                     )
                  or charindex(quotename(@col), cc.[definition]) > 0
              );

        declare @renames table
        (
            [id]              int identity(1, 1) primary key,
            [object_type]     nvarchar(10) not null, -- OBJECT | INDEX
            [schema_name]     sysname      not null,
            [table_name]      sysname      not null,
            [object_name]     sysname      not null,
            [is_system_named] bit          not null,
            [object_id]       int          null,
            [new_name]        sysname      null
        );

        -- Default constraints on the column.
        insert into @renames
        (
            [object_type],
            [schema_name],
            [table_name],
            [object_name],
            [is_system_named]
        )
        select
            N'OBJECT',
            @schema,
            @table,
            dc.[name],
            dc.[is_system_named]
        from sys.default_constraints dc
        where dc.[parent_object_id] = @table_id
          and dc.[parent_column_id] = @column_id;

        -- Check constraints collected above (also used for the name rename).
        insert into @renames
        (
            [object_type],
            [schema_name],
            [table_name],
            [object_name],
            [is_system_named],
            [object_id]
        )
        select
            N'OBJECT',
            @schema,
            @table,
            c.[name],
            c.[is_system_named],
            c.[object_id]
        from @checks c;

        -- Primary-key and unique constraints whose backing index uses the
        -- column. PK_Table names do not contain the column and are skipped
        -- later by the token check.
        insert into @renames
        (
            [object_type],
            [schema_name],
            [table_name],
            [object_name],
            [is_system_named]
        )
        select distinct
            N'OBJECT',
            object_schema_name(kc.[parent_object_id]),
            object_name(kc.[parent_object_id]),
            kc.[name],
            kc.[is_system_named]
        from            sys.key_constraints kc
            inner join  sys.index_columns ic
                on  ic.[object_id] = kc.[parent_object_id]
                and ic.[index_id]  = kc.[unique_index_id]
        where kc.[parent_object_id] = @table_id
          and ic.[column_id] = @column_id;

        -- Ordinary indexes that use the column (key or included).
        insert into @renames
        (
            [object_type],
            [schema_name],
            [table_name],
            [object_name],
            [is_system_named]
        )
        select distinct
            N'INDEX',
            @schema,
            @table,
            i.[name],
            0
        from            sys.indexes i
            inner join  sys.index_columns ic
                on  ic.[object_id] = i.[object_id]
                and ic.[index_id]  = i.[index_id]
        where i.[object_id] = @table_id
          and i.[index_id] > 0
          and i.[is_primary_key] = 0
          and i.[is_unique_constraint] = 0
          and i.[is_hypothetical] = 0
          and ic.[column_id] = @column_id;

        -- Foreign keys on either side of the relationship.
        insert into @renames
        (
            [object_type],
            [schema_name],
            [table_name],
            [object_name],
            [is_system_named]
        )
        select distinct
            N'OBJECT',
            object_schema_name(fk.[parent_object_id]),
            object_name(fk.[parent_object_id]),
            fk.[name],
            fk.[is_system_named]
        from            sys.foreign_key_columns fkc
            inner join  sys.foreign_keys fk
                on fk.[object_id] = fkc.[constraint_object_id]
        where (fkc.[parent_object_id] = @table_id and fkc.[parent_column_id] = @column_id)
           or (fkc.[referenced_object_id] = @table_id and fkc.[referenced_column_id] = @column_id);

        -- Rename only non-system names in which the old column name is a
        -- complete underscore-delimited token. The comparison is binary so a
        -- table token that differs only by case is not touched. The column
        -- name itself may contain underscores, so the delimiters are matched
        -- around the whole name rather than by splitting on every underscore.
        declare
            @rid     int,
            @rname   sysname,
            @rresult nvarchar(4000);

        declare rename_cursor cursor local fast_forward for
        select
            [id],
            [object_name]
        from @renames
        where [is_system_named] = 0;

        open rename_cursor;

        fetch next from rename_cursor into @rid, @rname;

        while @@fetch_status = 0
        begin
            set @rresult = @rname;

            if @rname = @col collate Latin1_General_100_BIN2
                set @rresult = @to;
            else
            begin
                set @rresult = replace(
                    cast(@rname as nvarchar(4000)) collate Latin1_General_100_BIN2,
                    (N'_' + @col + N'_') collate Latin1_General_100_BIN2,
                    N'_' + @to + N'_'
                );

                if left(@rresult, len(@col) + 1) collate Latin1_General_100_BIN2
                       = (@col + N'_') collate Latin1_General_100_BIN2
                    set @rresult = @to + substring(@rresult, len(@col) + 1, len(@rresult));

                if right(@rresult, len(@col) + 1) collate Latin1_General_100_BIN2
                       = (N'_' + @col) collate Latin1_General_100_BIN2
                    set @rresult = left(@rresult, len(@rresult) - len(@col)) + @to;
            end;

            if @rresult collate Latin1_General_100_BIN2 <> @rname collate Latin1_General_100_BIN2
            begin
                if len(@rresult) > 128
                    throw 50010, N'rename_column: a renamed object name exceeds 128 characters.', 1;

                update @renames
                set [new_name] = @rresult
                where [id] = @rid;
            end;

            fetch next from rename_cursor into @rid, @rname;
        end;

        close rename_cursor;
        deallocate rename_cursor;

        -- Carry the renamed check names across and substitute the column in
        -- their definitions. Check definitions are stored with bracketed
        -- identifiers, like computed columns.
        update c
        set [new_name] = r.[new_name]
        from @checks c
            inner join @renames r
                on  r.[object_id] = c.[object_id]
                and r.[object_type] = N'OBJECT';

        declare
            @chk_id  int,
            @chk_def nvarchar(max),
            @chk_new nvarchar(max);

        declare check_cursor cursor local fast_forward for
        select
            [object_id],
            [definition]
        from @checks;

        open check_cursor;

        fetch next from check_cursor into @chk_id, @chk_def;

        while @@fetch_status = 0
        begin
            set @chk_new = replace(@chk_def, quotename(@col), quotename(@to));
            set @chk_new = replace(@chk_new, N'"' + @col + N'"', N'"' + @to + N'"');

            update @checks
            set [new_definition] = @chk_new
            where [object_id] = @chk_id;

            fetch next from check_cursor into @chk_id, @chk_def;
        end;

        close check_cursor;
        deallocate check_cursor;

        if exists
        (
            select 1
            from @checks
            where [definition] is null or [new_definition] is null
        )
            throw 50010, N'rename_column: could not build a related check constraint definition.', 1;

        -- A rename must not collide with an existing object.
        if exists
        (
            select 1
            from @renames r
            where r.[new_name] is not null
              and r.[new_name] collate Latin1_General_100_BIN2 <> r.[object_name] collate Latin1_General_100_BIN2
              and (
                      (
                          r.[object_type] = N'OBJECT'
                          and exists
                              (
                                  select 1
                                  from sys.objects o
                                  where o.[schema_id] = schema_id(r.[schema_name])
                                    and o.[name] = r.[new_name]
                                    and o.[name] collate Latin1_General_100_BIN2 <> r.[object_name] collate Latin1_General_100_BIN2
                              )
                      )
                      or
                      (
                          r.[object_type] = N'INDEX'
                          and exists
                              (
                                  select 1
                                  from sys.indexes i
                                  where i.[object_id] = @table_id
                                    and i.[name] = r.[new_name]
                                    and i.[name] collate Latin1_General_100_BIN2 <> r.[object_name] collate Latin1_General_100_BIN2
                              )
                      )
                  )
        )
            throw 50010, N'rename_column: a related object with the target name already exists; rename or drop it first.', 1;

        -- ---------------------------------------------------------
        -- 5. Build the DDL script.
        -- ---------------------------------------------------------
        declare
            @computed_drop nvarchar(max),
            @computed_add  nvarchar(max),
            @check_drop    nvarchar(max),
            @check_add     nvarchar(max),
            @rename_column_sql nvarchar(max),
            @rename_sql    nvarchar(max),
            @pre_sql       nvarchar(max),
            @post_sql      nvarchar(max),
            @sql           nvarchar(max);

        select @computed_drop = string_agg(
                   convert(nvarchar(max), N'alter table ' + @full_table + N' drop column ' + quotename([name]) + N';'),
                   char(13) + char(10)
               ) within group (order by [column_id] desc)
        from @computed;

        select @computed_add = string_agg(
                   convert(nvarchar(max), N'alter table ' + @full_table + N' add ' + quotename([name]) + N' as ' + [new_definition]
                   + case when [is_persisted] = 1 then N' persisted' else N'' end + N';'),
                   char(13) + char(10)
               ) within group (order by [column_id])
        from @computed;

        select @check_drop = string_agg(
                   convert(nvarchar(max), N'alter table ' + @full_table + N' drop constraint ' + quotename([name]) + N';'),
                   char(13) + char(10)
               ) within group (order by [object_id])
        from @checks;

        select @check_add = string_agg(
                   convert(nvarchar(max),
                       N'alter table ' + @full_table
                       + case when [is_not_trusted] = 1 or [is_disabled] = 1 then N' with nocheck' else N'' end
                       + N' add constraint ' + quotename(isnull([new_name], [name]))
                       + N' check '
                       + case when [is_not_for_replication] = 1 then N'not for replication ' else N'' end
                       + [new_definition] + N';'
                       + case when [is_disabled] = 1
                              then char(13) + char(10)
                                   + N'alter table ' + @full_table
                                   + N' nocheck constraint ' + quotename(isnull([new_name], [name])) + N';'
                              else N'' end),
                   char(13) + char(10)
               ) within group (order by [object_id])
        from @checks;

        select @rename_sql = string_agg(
                   convert(nvarchar(max), N'exec sp_rename @objname = N'''
                   + replace(
                         case when [object_type] = N'OBJECT'
                              then quotename([schema_name]) + N'.' + quotename([object_name])
                              else quotename([schema_name]) + N'.' + quotename([table_name]) + N'.' + quotename([object_name])
                         end,
                         N'''', N'''''')
                   + N''', @newname = N''' + replace([new_name], N'''', N'''''')
                   + N''', @objtype = N''' + [object_type] + N''';'),
                   char(13) + char(10)
               ) within group (order by [id])
        from @renames
        where [new_name] is not null
          and [object_id] is null; -- check constraints are re-created in @post_sql

        set @rename_column_sql =
            N'exec sp_rename @objname = N'''
            + replace(@quoted_source, N'''', N'''''')
            + N''', @newname = N''' + replace(@to, N'''', N'''''')
            + N''', @objtype = N''COLUMN'';';

        -- Drop everything that blocks the rename, rename the column and the
        -- related object names, then add the dependent objects back in a
        -- separate batch (the replaced names must already exist at that point).
        set @pre_sql = isnull(@computed_drop + char(13) + char(10), N'')
                     + isnull(@check_drop + char(13) + char(10), N'')
                     + @rename_column_sql + char(13) + char(10)
                     + isnull(@rename_sql + char(13) + char(10), N'');

        set @post_sql = isnull(@computed_add + char(13) + char(10), N'')
                      + isnull(@check_add, N'');

        set @sql = @pre_sql + char(13) + char(10) + @post_sql;

        if @dry_run = 1
        begin
            if @started_transaction = 1
                commit transaction;

            select status = N'DRY RUN', detail = @sql;
            return;
        end;

        -- ---------------------------------------------------------
        -- 6. Execute the drop + rename sequence as one batch. The dependent
        --    objects are re-created in a second batch because their names
        --    must be free before SQL Server compiles the ALTER TABLE ADDs.
        -- ---------------------------------------------------------
        exec sp_executesql @pre_sql;

        if @post_sql is not null and @post_sql <> N''
            exec sp_executesql @post_sql;

        if @started_transaction = 1
            commit transaction;

        select
            status = N'RENAMED',
            detail = N'column renamed from ' + quotename(@col) + N' to ' + quotename(@to);
    end try
    begin catch
        if @started_transaction = 1
        begin
            if xact_state() <> 0
                rollback transaction;
        end
        else if @savepoint_created = 1 and xact_state() = 1
        begin
            rollback transaction rename_column_savepoint;
        end;

        throw;
    end catch;
end;
go

/* =============================================
   $(SchemaName).ren_col
   =============================================
   Thin wrapper; all behavior and errors are those of $(SchemaName).rename_column.

   Example:
     exec m.ren_col @spec = N'{
       "from": "sales.Products.Price",
       "to":   "RealPrice"
     }';
   ============================================= */
create or alter procedure $(SchemaName).ren_col
    @spec nvarchar(1000)
as
begin
    set nocount on;

    exec $(SchemaName).rename_column @spec
end
go