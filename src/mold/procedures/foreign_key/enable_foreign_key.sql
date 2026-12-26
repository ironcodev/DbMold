/*=============================================
  $(SchemaName).enable_foreign_key
  =============================================
  Enables one or more foreign key constraints from a JSON specification.
  Idempotent: a missing or already-enabled foreign key is a no-op.

  Input (@spec nvarchar(4000)):
    {
      "name":    "FK_ProductPrice_Products_ProductId", -- required: fk name or column spec
      "dryRun":  false,                                -- optional, default false
      "timeout": 10000                                 -- optional, default 10000
    }

  "name" accepts:
    - a foreign key constraint name, e.g. 'FK_ProductPrice_Products_ProductId'
      or a schema-qualified name, e.g. 'sales.FK_OrderDetails_OrderId'
    - a column reference identifying the foreign key, e.g.
      'ProductPrice.ProductId' or 'dbo.UserRoleHistory(UserId,RoleId)'

  Result: one row (status, detail).
    status  'ENABLED' | 'NO CHANGE' | 'DRY RUN' | 'NOT FOUND'
    detail  human summary, or the SQL for a dry run.

  Notes:
    - when "name" is a column reference, foreign keys matching on either the
      child side or the parent side are considered (same as drop_foreign_key)
    - a column list that is only a subset of a composite foreign key raises
    - if @spec is null/empty, "name" is null/empty, or the foreign key does not
      exist, the procedure returns 'NOT FOUND' and does not raise
    - idempotent: enabling an already-enabled foreign key returns 'NO CHANGE'
    - uses "with check check constraint" so the constraint is revalidated and
      becomes trusted when data is valid
    - uses a transaction when applying changes

  Raises:
    50000  invalid @spec (invalid column reference, cross-database reference,
           column is a subset of a composite foreign key)

  Examples:
    exec $(SchemaName).enable_foreign_key @spec = N'{
      "name": "FK_ProductPrice_Products_ProductId"
    }';

    exec $(SchemaName).enable_foreign_key @spec = N'{
      "name": "dbo.ProductPrice(ProductId)"
    }';

Depends on:
    $(SchemaName)._validate_json_spec
    $(SchemaName).is_empty
    $(SchemaName).parse_object_name
    $(SchemaName).parse_column_names
============================================= */
create or alter procedure $(SchemaName).enable_foreign_key
    @spec nvarchar(4000)
as
begin
    set nocount on;
    set xact_abort off;

    declare
        @name       nvarchar(2000),
        @dry_run    bit = 0,
        @timeout    int = 10000,
        @vjr        int,
        @_spec      nvarchar(max);

    exec @vjr = $(SchemaName)._validate_json_spec N'enable_foreign_key', N'object', @spec, @_spec out;

    if @vjr = 0
        return;

    select
        @name    = j.[name],
        @dry_run = isnull(try_cast(json_value(@_spec, N'$.dryRun') as bit), 0),
        @timeout = isnull(try_cast(json_value(@_spec, N'$.timeout') as int), 10000)
    from openjson(@_spec)
    with
    (
        [name] nvarchar(2000) N'$.name'
    ) j;

    if $(SchemaName).is_empty(@name) = 1
    begin
        select status = N'NOT FOUND', detail = N'foreign key not found';
        return;
    end;

    declare @target_fks table
    (
        [fk_object_id] int      primary key,
        [fk_name]      sysname  not null,
        [child_schema] sysname  not null,
        [child_table]  sysname  not null,
        [is_disabled]  bit      not null
    );

    declare @fk_object_id int;

    select @fk_object_id = [object_id]
    from $(SchemaName).parse_object_name(@name, 'F');

    if @fk_object_id is not null
    begin
        insert into @target_fks
        (
            [fk_object_id], [fk_name], [child_schema], [child_table], [is_disabled]
        )
        select
            fk.object_id,
            fk.name,
            object_schema_name(fk.parent_object_id),
            object_name(fk.parent_object_id),
            fk.is_disabled
        from sys.foreign_keys fk
        where fk.object_id = @fk_object_id;
    end
    else
    begin
        -- Unqualified constraint name: look across all schemas.
        if charindex(N'.', @name) = 0
            insert into @target_fks
            (
                [fk_object_id], [fk_name], [child_schema], [child_table], [is_disabled]
            )
            select
                fk.object_id,
                fk.name,
                object_schema_name(fk.parent_object_id),
                object_name(fk.parent_object_id),
                fk.is_disabled
            from sys.foreign_keys fk
            where fk.name = @name;

        declare @cols table
        (
            [object_id] int,
            [db]        sysname,
            [schema]    sysname,
            [table]     sysname,
            [column]    sysname,
            [ord]       int
        );

        insert into @cols
        (
            [object_id], [db], [schema], [table], [column], [ord]
        )
        select [object_id], [db], [schema], [table], [column], [ord]
        from $(SchemaName).parse_column_names(@name)
        where [table] is not null;

        if not exists (select 1 from @target_fks) and exists (select 1 from @cols)
        begin
            declare
                @table_id int,
                @n int;

            select top (1)
                @table_id = [object_id]
            from @cols;

            set @n = (select count(*) from @cols);

            if exists (select 1 from @cols where [db] <> db_name())
                throw 50000, N'enable_foreign_key: cross-database column references are not supported.', 1;

            if @table_id is not null
            begin
                if not exists
                (
                    select 1
                    from @cols c
                    where not exists
                    (
                        select 1
                        from sys.columns cc
                        where cc.object_id = @table_id
                            and cc.name = c.[column]
                    )
                )
                begin
                    declare @matched_fks table
                    (
                        [fk_object_id] int,
                        [fk_name]      sysname,
                        [child_schema] sysname,
                        [child_table]  sysname,
                        [is_disabled]  bit,
                        [column_count] int
                    );

                    insert into @matched_fks
                    (
                        [fk_object_id], [fk_name], [child_schema], [child_table], [is_disabled], [column_count]
                    )
                    select
                        fk.object_id,
                        fk.name,
                        object_schema_name(fk.parent_object_id),
                        object_name(fk.parent_object_id),
                        fk.is_disabled,
                        (
                            select count(*)
                            from sys.foreign_key_columns ic2
                            where ic2.constraint_object_id = fk.object_id
                        )
                    from sys.foreign_keys fk
                    where fk.parent_object_id = @table_id
                        and not exists
                        (
                            select 1
                            from @cols c
                            where not exists
                            (
                                select 1
                                from sys.foreign_key_columns ic
                                    inner join sys.columns cc
                                        on cc.object_id = ic.parent_object_id
                                        and cc.column_id = ic.parent_column_id
                                where ic.constraint_object_id = fk.object_id
                                    and ic.constraint_column_id = c.ord
                                    and cc.name = c.[column]
                            )
                        );

                    insert into @matched_fks
                    (
                        [fk_object_id], [fk_name], [child_schema], [child_table], [is_disabled], [column_count]
                    )
                    select
                        fk.object_id,
                        fk.name,
                        object_schema_name(fk.parent_object_id),
                        object_name(fk.parent_object_id),
                        fk.is_disabled,
                        (
                            select count(*)
                            from sys.foreign_key_columns ic2
                            where ic2.constraint_object_id = fk.object_id
                        )
                    from sys.foreign_keys fk
                    where fk.referenced_object_id = @table_id
                        and not exists
                        (
                            select 1
                            from @cols c
                            where not exists
                            (
                                select 1
                                from sys.foreign_key_columns ic
                                    inner join sys.columns pc
                                        on pc.object_id = ic.referenced_object_id
                                        and pc.column_id = ic.referenced_column_id
                                where ic.constraint_object_id = fk.object_id
                                    and ic.constraint_column_id = c.ord
                                    and pc.name = c.[column]
                            )
                        );

                    if exists (select 1 from @matched_fks where [column_count] > @n)
                        throw 50000, N'enable_foreign_key: cannot target a composite foreign key by a subset of its columns.', 1;

                    insert into @target_fks
                    (
                        [fk_object_id], [fk_name], [child_schema], [child_table], [is_disabled]
                    )
                    select distinct [fk_object_id], [fk_name], [child_schema], [child_table], [is_disabled]
                    from @matched_fks
                    where [column_count] = @n;
                end;
            end;
        end;
    end;

    if not exists (select 1 from @target_fks)
    begin
        select status = N'NOT FOUND', detail = N'foreign key not found';
        return;
    end;

    if not exists (select 1 from @target_fks where [is_disabled] = 1)
    begin
        select status = N'NO CHANGE', detail = N'foreign key already enabled';
        return;
    end;

    declare @sql nvarchar(max) = N'';

    select @sql += N'alter table ' + quotename([child_schema]) + N'.' + quotename([child_table])
                 + N' with check check constraint ' + quotename([fk_name]) + N';' + char(13) + char(10)
    from @target_fks
    where [is_disabled] = 1;

    declare @started_transaction bit = 0;

    begin try
        if @@trancount = 0
        begin
            begin transaction;
            set @started_transaction = 1;
        end;

        if @dry_run = 1
        begin
            if @started_transaction = 1
                commit transaction;

            select status = N'DRY RUN', detail = @sql;
            return;
        end;

        exec sp_executesql @sql;

        if @started_transaction = 1
            commit transaction;

        select status = N'ENABLED', detail = N'foreign key enabled';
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

/* =============================================
   $(SchemaName).enable_fk
   =============================================
   Thin wrapper; all behavior and errors are those of $(SchemaName).enable_foreign_key.

   Example:
     exec $(SchemaName).enable_fk @spec = N'{
       "name": "FK_OrderDetails_OrderId"
     }';
   ============================================= */
create or alter procedure $(SchemaName).enable_fk
    @spec nvarchar(4000)
as
begin
    set nocount on;

    exec $(SchemaName).enable_foreign_key @spec = @spec;
end;
go
