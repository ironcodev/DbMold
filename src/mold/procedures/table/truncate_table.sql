/*=============================================
  $(SchemaName).truncate_table
  =============================================

  Truncates a table from a JSON specification. Incoming foreign keys and
  schema-bound/indexed views that prevent the truncate are dropped before
  the truncate and re-created afterwards. Idempotent: a missing table is a
  silent no-op.

  Input (@spec nvarchar(4000)):
    {
      "name":     "sales.Products", -- required, table reference
      "dryRun":   false,            -- optional, default false; return the DDL only
      "timeout":  10000             -- optional, app-lock timeout in ms
    }

  Result: one row (status, detail).
    status  'NOT FOUND' | 'TRUNCTAED' | 'DRY RUN'
    detail  human summary, or the SQL for a dry run.

  Notes:
    - A null/empty "name" or a table that does not exist is a silent
      no-op ('NOT FOUND'); no error is raised.
    - Cross-database table references are not supported.
    - Incoming foreign keys (from other tables), schema-bound views and
      indexed views are dropped before truncate and re-created from catalog
      metadata afterwards. Self-referencing foreign keys and outgoing
      foreign keys do not block truncate and are left untouched.
    - Tables published by transactional/merge replication, enabled for
      CDC, system-versioned or history temporal tables, or referenced by
      an edge constraint cannot be truncated and raise an error.
    - Permissions and extended properties on dropped/re-created foreign
      keys and views are not preserved.
    - Owns a transaction and an application lock on the table; inside a
      caller-owned transaction it uses a savepoint. All DDL runs in one
      transaction, so a failed re-create rolls back the entire operation.
    - "dryRun": true returns the generated DDL without executing it.

  Raises:
    50000  invalid @spec (bad JSON, invalid table reference, cross-database
           name, invalid "timeout")
    50003  could not acquire app-lock within timeout
    50010  the table cannot be truncated because of replication, CDC,
           temporal or edge-constraint dependencies
    50020  caller transaction is not committable

Examples:
    exec $(SchemaName).truncate_table @spec = N'{
      "name": "sales.Products"
    }';

    exec $(SchemaName).truncate_table @spec = N'{
      "name": "sales.Products",
      "dryRun": true,
      "timeout": 5000
    }';

Depends on:
    $(SchemaName)._validate_json_spec
    $(SchemaName).is_empty
    $(SchemaName).parse_table_name
============================================= */
create or alter procedure $(SchemaName).truncate_table
    @spec nvarchar(4000)
as
begin
    set nocount on;
    set xact_abort off;

    declare
        @table_ref  nvarchar(1035),
        @dry_run    bit = 0,
        @timeout    int = 10000,
        @vjr        int,
        @_spec      nvarchar(max);

    exec @vjr = $(SchemaName)._validate_json_spec N'truncate_table', N'object', @spec, @_spec out;

    if @vjr = 0
    begin
        select status = N'NOT FOUND', detail = N'name is empty';
        return;
    end;

    select
        @table_ref = j.[name],
        @dry_run   = isnull(try_cast(json_value(@_spec, N'$.dryRun') as bit), 0),
        @timeout   = isnull(try_cast(json_value(@_spec, N'$.timeout') as int), 10000)
    from openjson(@_spec)
    with
    (
        [name] nvarchar(1035) N'$.name'
    ) j;

    if $(SchemaName).is_empty(@table_ref) = 1
    begin
        select status = N'NOT FOUND', detail = N'name is empty';
        return;
    end;

    if @timeout < -1
        throw 50000, N'truncate_table: "timeout" must be -1 or a non-negative integer.', 1;

    declare
        @db         sysname,
        @schema     sysname,
        @tbl        sysname,
        @table_id   int;

    select
        @db       = p.[db],
        @schema   = p.[schema],
        @tbl      = p.[table],
        @table_id = p.[object_id]
    from $(SchemaName).parse_table_name(@table_ref) p;

    if @schema is null or @tbl is null
        throw 50000, N'truncate_table: invalid table reference.', 1;

    if @db <> db_name()
        throw 50000, N'truncate_table: cross-database table references are not supported.', 1;

    if @table_id is null
        or not exists (select 1 from sys.tables where object_id = @table_id)
    begin
        select status = N'NOT FOUND', detail = N'table does not exist';
        return;
    end;

    declare
        @full_table     nvarchar(1000) = quotename(@schema) + N'.' + quotename(@tbl),
        @lock_resource  nvarchar(255) =
            N'truncate_table:' + quotename(@db) + N'.' + quotename(@schema) + N'.' + quotename(@tbl),
        @lock_rc        int,
        @started_transaction bit = 0,
        @savepoint_created  bit = 0;

    begin try
        if @@trancount = 0
        begin
            begin transaction;
            set @started_transaction = 1;
        end
        else
        begin
            if xact_state() <> 1
                throw 50020, N'truncate_table: the caller transaction is not committable.', 1;

            save transaction truncate_table_savepoint;
            set @savepoint_created = 1;
        end;

        exec @lock_rc = sp_getapplock
            @Resource    = @lock_resource,
            @LockMode    = N'Exclusive',
            @LockOwner   = N'Transaction',
            @LockTimeout = @timeout;

        if @lock_rc < 0
            throw 50003, N'truncate_table: could not acquire lock within timeout.', 1;

        -- The table may have been dropped while waiting for the lock.
        if not exists (select 1 from sys.tables where object_id = @table_id)
        begin
            if @started_transaction = 1
                commit transaction;

            select status = N'NOT FOUND', detail = N'table does not exist';
            return;
        end;

        -- Hard blockers: these dependencies cannot be worked around by
        -- dropping/re-creating foreign keys or views.
        if exists
        (
            select 1
            from sys.tables t
            where t.object_id = @table_id
              and
              (
                  t.is_published = 1
                  or t.is_merge_published = 1
                  or t.is_replicated = 1
                  or t.is_tracked_by_cdc = 1
                  or t.temporal_type <> 0
                  or exists (select 1 from sys.tables ht where ht.history_table_id = @table_id)
              )
        )
            throw 50010, N'truncate_table: the table cannot be truncated because it is a replication published, CDC-enabled, or temporal table.', 1;

        -- sys.edge_constraints / sys.edge_constraint_clauses exist only on
        -- SQL Server 2019+, so probe the catalog before referencing them.
        if exists (select 1 from sys.all_views where name = N'edge_constraints' and schema_id = schema_id(N'sys'))
        begin
            declare @edge_count int = 0;
            declare @edge_sql nvarchar(max) = N'
                select @n = count(*)
                from sys.edge_constraints ec
                left join sys.edge_constraint_clauses ecc on ecc.object_id = ec.object_id
                where ec.is_disabled = 0
                  and
                  (
                      ec.parent_object_id = @tid
                      or ecc.from_object_id = @tid
                      or ecc.to_object_id = @tid
                  );';

            exec sp_executesql
                @edge_sql,
                N'@tid int, @n int output',
                @tid = @table_id,
                @n = @edge_count output;

            if @edge_count > 0
                throw 50010, N'truncate_table: the table cannot be truncated because it is referenced by an edge constraint.', 1;
        end;

        -- Collect incoming foreign keys (self-referencing FKs do not block
        -- truncate and are intentionally excluded).
        declare @fks table
        (
            constraint_name     sysname       not null,
            child_schema        sysname       not null,
            child_table         sysname       not null,
            parent_schema       sysname       not null,
            parent_table        sysname       not null,
            delete_action       nvarchar(20)  not null,
            update_action       nvarchar(20)  not null,
            not_for_replication bit           not null,
            is_disabled         bit           not null,
            is_not_trusted      bit           not null,
            child_columns       nvarchar(max) not null,
            parent_columns      nvarchar(max) not null
        );

        ;with fk_columns as
        (
            select
                fkc.constraint_object_id,
                string_agg(quotename(cp.[name]), N', ') within group (order by fkc.constraint_column_id) as child_columns,
                string_agg(quotename(cr.[name]), N', ') within group (order by fkc.constraint_column_id) as parent_columns
            from sys.foreign_key_columns fkc
            inner join sys.columns cp
                on cp.[object_id] = fkc.parent_object_id
               and cp.column_id  = fkc.parent_column_id
            inner join sys.columns cr
                on cr.[object_id] = fkc.referenced_object_id
               and cr.column_id  = fkc.referenced_column_id
            group by fkc.constraint_object_id
        )
        insert into @fks
        (
            constraint_name,
            child_schema,
            child_table,
            parent_schema,
            parent_table,
            delete_action,
            update_action,
            not_for_replication,
            is_disabled,
            is_not_trusted,
            child_columns,
            parent_columns
        )
        select
            fk.[name],
            object_schema_name(fk.parent_object_id),
            object_name(fk.parent_object_id),
            object_schema_name(fk.referenced_object_id),
            object_name(fk.referenced_object_id),
            fk.delete_referential_action_desc,
            fk.update_referential_action_desc,
            fk.is_not_for_replication,
            fk.is_disabled,
            fk.is_not_trusted,
            fc.child_columns,
            fc.parent_columns
        from sys.foreign_keys fk
        inner join fk_columns fc
            on fc.constraint_object_id = fk.object_id
        where fk.referenced_object_id = @table_id
          and fk.parent_object_id <> @table_id;

        -- Collect schema-bound views and indexed views transitively, so
        -- views layered on top of other dependent views are handled too.
        declare @dependent table
        (
            object_id int not null,
            depth     int not null
        );

        insert into @dependent (object_id, depth) values (@table_id, 0);

        declare @iteration int = 0;

        while @iteration < 8
        begin
            set @iteration = @iteration + 1;

            insert into @dependent (object_id, depth)
            select distinct
                d.referencing_id,
                @iteration
            from sys.sql_expression_dependencies d
            inner join @dependent dep
                on dep.object_id = d.referenced_id
               and d.referenced_class = 1
            inner join sys.views v
                on v.object_id = d.referencing_id
            where d.is_schema_bound_reference = 1
              and d.referencing_id not in (select object_id from @dependent);

            insert into @dependent (object_id, depth)
            select distinct
                v.object_id,
                @iteration
            from sys.views v
            inner join sys.sql_expression_dependencies d
                on d.referencing_id = v.object_id
               and d.referenced_class = 1
            inner join @dependent dep
                on dep.object_id = d.referenced_id
            where exists
            (
                select 1
                from sys.indexes i
                where i.object_id = v.object_id
                  and i.index_id > 0
                  and i.is_hypothetical = 0
            )
              and v.object_id not in (select object_id from @dependent);

            -- A view may have been added by both inserts in this iteration.
            delete d
            from @dependent d
            inner join
            (
                select object_id, min(depth) as min_depth
                from @dependent
                group by object_id
                having count(*) > 1
            ) dup
                on dup.object_id = d.object_id
               and d.depth > dup.min_depth;
        end;

        declare @views table
        (
            object_id   int           not null,
            depth       int           not null,
            schema_name sysname       not null,
            view_name   sysname       not null,
            definition  nvarchar(max) null
        );

        insert into @views (object_id, depth, schema_name, view_name, definition)
        select
            v.object_id,
            dep.depth,
            object_schema_name(v.object_id),
            v.[name],
            m.[definition]
        from @dependent dep
        inner join sys.views v
            on v.object_id = dep.object_id
        left join sys.sql_modules m
            on m.object_id = v.object_id
        where dep.object_id <> @table_id;

        if exists (select 1 from @views where [definition] is null)
            throw 50010, N'truncate_table: a dependent view is encrypted and cannot be re-created.', 1;

        -- Statement list: drop blockers, truncate, re-create blockers.
        declare @stmts table
        (
            ord int           not null,
            sql nvarchar(max) not null
        );

        insert into @stmts (ord, sql)
        select
            100000 + row_number() over (order by f.child_schema, f.child_table, f.constraint_name),
            N'alter table ' + quotename(f.child_schema) + N'.' + quotename(f.child_table)
            + N' drop constraint ' + quotename(f.constraint_name) + N';'
        from @fks f;

        insert into @stmts (ord, sql)
        select
            200000 + row_number() over (order by v.depth desc, v.schema_name, v.view_name),
            N'drop view ' + quotename(v.schema_name) + N'.' + quotename(v.view_name) + N';'
        from @views v;

        insert into @stmts (ord, sql)
        values (300000, N'truncate table ' + @full_table + N';');

        -- Re-create views from their stored definition. Wrapping in exec()
        -- keeps the generated script runnable as a single batch.
        insert into @stmts (ord, sql)
        select
            400000 + row_number() over (order by v.depth asc, v.schema_name, v.view_name),
            N'exec(N''' + replace(
                case
                    when left(lower(ltrim(v.[definition])), 11) = N'alter view '
                        then N'create ' + substring(ltrim(v.[definition]), 7, len(ltrim(v.[definition])))
                    else v.[definition]
                end,
                N'''', N'''''') + N''');'
        from @views v;

        -- Re-create indexes on indexed views (clustered first).
        declare @view_indexes table
        (
            ord          int           not null,
            schema_name  sysname       not null,
            view_name    sysname       not null,
            index_name   sysname       not null,
            is_unique    bit           not null,
            is_clustered bit           not null,
            key_columns  nvarchar(max) not null,
            include_cols nvarchar(max) null,
            filter_def   nvarchar(max) null,
            [options]    nvarchar(max) null,
            filegroup    sysname       null
        );

        ;with index_cols as
        (
            select
                ic.[object_id],
                ic.index_id,
                string_agg(
                    case when ic.key_ordinal > 0
                         then quotename(c.[name])
                              + case when ic.is_descending_key = 1 then N' desc' else N'' end
                    end,
                    N', '
                ) within group (order by ic.index_column_id) as key_columns,
                string_agg(
                    case when ic.is_included_column = 1 then quotename(c.[name]) end,
                    N', '
                ) within group (order by ic.index_column_id) as include_cols
            from sys.index_columns ic
            inner join sys.columns c
                on c.[object_id] = ic.[object_id]
               and c.column_id   = ic.column_id
            where ic.key_ordinal > 0
               or ic.is_included_column = 1
            group by ic.[object_id], ic.index_id
        ),
        index_compression as
        (
            select p.[object_id], p.index_id, max(p.data_compression) as data_compression
            from sys.partitions p
            group by p.[object_id], p.index_id
            having count(distinct p.data_compression) = 1
        )
        insert into @view_indexes
        (
            ord, schema_name, view_name, index_name, is_unique, is_clustered,
            key_columns, include_cols, filter_def, [options], filegroup
        )
        select
            row_number() over (order by case when i.[type] = 1 then 0 else 1 end, i.index_id),
            object_schema_name(i.[object_id]),
            object_name(i.[object_id]),
            i.[name],
            i.is_unique,
            case when i.[type] = 1 then 1 else 0 end,
            ic.key_columns,
            nullif(ltrim(rtrim(replace(ic.include_cols, N', ,', N','))), N''),
            case when i.has_filter = 1 then i.filter_definition else null end,
            nullif
            (
                case when i.fill_factor > 0 then N'fillfactor = ' + convert(nvarchar(10), i.fill_factor) + N', ' else N'' end
                + case when i.is_padded = 1 then N'pad_index = on, ' else N'' end
                + case when i.ignore_dup_key = 1 then N'ignore_dup_key = on, ' else N'' end
                + case when i.allow_row_locks = 0 then N'allow_row_locks = off, ' else N'' end
                + case when i.allow_page_locks = 0 then N'allow_page_locks = off, ' else N'' end
                + case when st.no_recompute = 1 then N'statistics_norecompute = on, ' else N'' end
                + case when cmp.data_compression = 1 then N'data_compression = row, '
                       when cmp.data_compression = 2 then N'data_compression = page, ' else N'' end,
                N''
            ),
            ds.[name]
        from @views v
        inner join sys.indexes i
            on i.[object_id] = v.object_id
           and i.index_id > 0
           and i.is_hypothetical = 0
        inner join index_cols ic
            on ic.[object_id] = i.[object_id]
           and ic.index_id    = i.index_id
        left join sys.stats st
            on st.[object_id] = i.[object_id]
           and st.stats_id    = i.index_id
        left join index_compression cmp
            on cmp.[object_id] = i.[object_id]
           and cmp.index_id    = i.index_id
        left join sys.data_spaces ds
            on ds.data_space_id = i.data_space_id;

        insert into @stmts (ord, sql)
        select
            500000 + vi.ord,
            N'create '
            + case when vi.is_unique = 1 then N'unique ' else N'' end
            + case when vi.is_clustered = 1 then N'clustered ' else N'nonclustered ' end
            + N'index ' + quotename(vi.index_name)
            + N' on ' + quotename(vi.schema_name) + N'.' + quotename(vi.view_name)
            + N' (' + vi.key_columns + N')'
            + case when vi.include_cols is not null then N' include (' + vi.include_cols + N')' else N'' end
            + case when vi.filter_def is not null then N' where ' + vi.filter_def else N'' end
            + case when vi.[options] is not null
                   then N' with (' + left(vi.[options], len(vi.[options]) - 2) + N')' else N'' end
            + case when vi.filegroup is not null then N' on ' + quotename(vi.filegroup) else N'' end
            + N';'
        from @view_indexes vi;

        -- Re-create incoming foreign keys.
        insert into @stmts (ord, sql)
        select
            600000 + row_number() over (order by f.child_schema, f.child_table, f.constraint_name),
            N'alter table ' + quotename(f.child_schema) + N'.' + quotename(f.child_table)
            + case when f.is_disabled = 1 or f.is_not_trusted = 1 then N' with nocheck' else N' with check' end
            + N' add constraint ' + quotename(f.constraint_name)
            + N' foreign key (' + f.child_columns + N')'
            + N' references ' + quotename(f.parent_schema) + N'.' + quotename(f.parent_table)
            + N' (' + f.parent_columns + N')'
            + case when f.delete_action <> N'NO_ACTION'
                   then N' on delete ' + replace(f.delete_action, N'_', N' ') else N'' end
            + case when f.update_action <> N'NO_ACTION'
                   then N' on update ' + replace(f.update_action, N'_', N' ') else N'' end
            + case when f.not_for_replication = 1 then N' not for replication' else N'' end
            + N';'
            + case when f.is_disabled = 1
                   then N';' + char(13) + char(10)
                        + N'alter table ' + quotename(f.child_schema) + N'.' + quotename(f.child_table)
                        + N' disable constraint ' + quotename(f.constraint_name) + N';'
                   else N'' end
        from @fks f;

        declare @sql nvarchar(max);

        select @sql = string_agg(sql, char(13) + char(10)) within group (order by ord)
        from @stmts;

        if @dry_run = 1
        begin
            if @started_transaction = 1
                commit transaction;

            select status = N'DRY RUN', detail = @sql;
            return;
        end;

        declare
            @stmt nvarchar(max),
            @ord  int;

        while exists (select 1 from @stmts)
        begin
            select top (1)
                @ord  = ord,
                @stmt = sql
            from @stmts
            order by ord;

            exec sp_executesql @stmt;

            delete from @stmts where ord = @ord;
        end;

        if @started_transaction = 1
            commit transaction;

        select status = N'TRUNCTAED', detail = N'table truncated';
    end try
    begin catch
        if @started_transaction = 1
        begin
            if xact_state() <> 0
                rollback transaction;
        end
        else if @savepoint_created = 1 and xact_state() = 1
        begin
            rollback transaction truncate_table_savepoint;
        end;

        throw;
    end catch;
end;
go

/* =============================================
   $(SchemaName).truncate_tbl
   =============================================
   Thin wrapper; all behavior and errors are those of $(SchemaName).truncate_table.

   Example:
     exec $(SchemaName).truncate_tbl @spec = N'{ "name": "sales.Products" }';
     exec $(SchemaName).truncate_tbl @spec = N'{ "name": "sales.Products", "dryRun": true }';
   ============================================= */
create or alter procedure $(SchemaName).truncate_tbl
    @spec nvarchar(4000)
as
begin
    set nocount on;

    exec $(SchemaName).truncate_table @spec;
end
go
