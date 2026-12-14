create or alter proc sstr.create_table_validate_columns_defaults_and_order
as
begin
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

    insert into #create_table_spec
    (
        [columns_json],
        [dry_run],
        [timeout],
        [primary_key_supplied],
        [filegroups_supplied]
    )
    values
    (
        N'[
            { "name": "Id", "type": "int" },
            { "name": "Title", "type": "nvarchar(100)" },
            { "name": "CreatedAt", "type": "datetime2(7)" }
        ]',
        0,
        -1,
        0,
        0
    );

    exec $(SchemaName)._create_table_validate_columns;

    declare @actual int;

    select @actual = count(*)
    from #create_table_columns;

    exec Assert.Equals @actual, 3, 'column count';

    select @actual = [ordinal]
    from #create_table_columns
    where [name] = N'Id';

    exec Assert.Equals @actual, 1, 'Id ordinal';

    select @actual = [ordinal]
    from #create_table_columns
    where [name] = N'Title';

    exec Assert.Equals @actual, 2, 'Title ordinal';

    select @actual = [ordinal]
    from #create_table_columns
    where [name] = N'CreatedAt';

    exec Assert.Equals @actual, 3, 'CreatedAt ordinal';

    declare @name sysname;
    declare @type nvarchar(4000);
    declare @is_nullable bit;
    declare @is_sparse bit;
    declare @is_computed bit;

    select
        @name = [name],
        @type = [type_declaration],
        @is_nullable = [is_nullable],
        @is_sparse = [is_sparse],
        @is_computed = [is_computed]
    from #create_table_columns
    where [ordinal] = 1;

    exec Assert.Equals @name, N'Id', 'first column name';
    exec Assert.Equals @type, N'int', 'first column type';
    exec Assert.Equals @is_nullable, 0, 'nullable defaults to false';
    exec Assert.Equals @is_sparse, 0, 'sparse defaults to false';
    exec Assert.Equals @is_computed, 0, 'computed defaults to false';

    select
        @name = [name],
        @type = [type_declaration]
    from #create_table_columns
    where [ordinal] = 2;

    exec Assert.Equals @name, N'Title', 'second column name';
    exec Assert.Equals @type, N'nvarchar(100)', 'second column type';
end
go


create or alter proc sstr.create_table_validate_columns_nullability
as
begin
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

    insert into #create_table_spec
    (
        [columns_json],
        [dry_run],
        [timeout],
        [primary_key_supplied],
        [filegroups_supplied]
    )
    values
    (
        N'[
            { "name": "A", "type": "int" },
            { "name": "B", "type": "int?" },
            { "name": "C", "type": "nvarchar(100)", "nullable": true },
            { "name": "D", "type": "nvarchar(100)?", "nullable": true }
        ]',
        0,
        -1,
        0,
        0
    );

    exec $(SchemaName)._create_table_validate_columns;

    declare @actual bit;

    select @actual = [is_nullable]
    from #create_table_columns
    where [name] = N'A';

    exec Assert.Equals @actual, 0, 'no suffix and no nullable means not nullable';

    select @actual = [is_nullable]
    from #create_table_columns
    where [name] = N'B';

    exec Assert.Equals @actual, 1, 'nullable suffix means nullable';

    select @actual = [is_nullable]
    from #create_table_columns
    where [name] = N'C';

    exec Assert.Equals @actual, 1, 'nullable true means nullable';

    select @actual = [is_nullable]
    from #create_table_columns
    where [name] = N'D';

    exec Assert.Equals @actual, 1, 'nullable suffix with nullable true';
end
go


create or alter proc sstr.create_table_validate_columns_computed
as
begin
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

    insert into #create_table_spec
    (
        [columns_json],
        [dry_run],
        [timeout],
        [primary_key_supplied],
        [filegroups_supplied]
    )
    values
    (
        N'[
            {
                "name": "Total",
                "computed": {
                    "expression": "Qty * Price",
                    "persisted": true
                }
            },
            {
                "name": "DisplayName",
                "computed": {
                    "expression": "FirstName + N'' '' + LastName"
                },
                "type": "this type is ignored",
                "nullable": "this value is ignored",
                "sparse": "this value is ignored"
            }
        ]',
        0,
        -1,
        0,
        0
    );

    exec $(SchemaName)._create_table_validate_columns;

    declare @actual int;
    declare @expression nvarchar(max);
    declare @persisted bit;
    declare @is_computed bit;
    declare @is_nullable bit;

    select
        @is_computed = [is_computed],
        @expression = [computed_expression],
        @persisted = [computed_persisted],
        @is_nullable = [is_nullable]
    from #create_table_columns
    where [name] = N'Total';

    exec Assert.Equals @is_computed, 1, 'Total is computed';
    exec Assert.MaxEquals @expression, N'Qty * Price', 'computed expression';
    exec Assert.Equals @persisted, 1, 'persisted is true';
    exec Assert.Equals @is_nullable, null, 'computed column has no ordinary nullability';

    select
        @is_computed = [is_computed],
        @expression = [computed_expression],
        @persisted = [computed_persisted]
    from #create_table_columns
    where [name] = N'DisplayName';

    exec Assert.Equals @is_computed, 1, 'DisplayName is computed';
    exec Assert.MaxEquals @expression, N'FirstName + N'' '' + LastName', 'computed expression';
    exec Assert.Equals @persisted, 0, 'persisted defaults to false';

    select @actual = count(*)
    from #create_table_columns
    where [type_declaration] is not null
       or [identity_json] is not null
       or [default_expression] is not null
       or [is_sparse] <> 0;

    exec Assert.Equals @actual, 0, 'ordinary column properties are ignored for computed columns';
end
go


create or alter proc sstr.create_table_validate_columns_defaults_and_options
as
begin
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

    insert into #create_table_spec
    (
        [columns_json],
        [dry_run],
        [timeout],
        [primary_key_supplied],
        [filegroups_supplied]
    )
    values
    (
        N'[
            {
                "name": "Id",
                "type": "int",
                "identity": { "seed": 10, "increment": 5 },
                "default": "(0)",
                "default_name": "DF_Test_Id",
                "sparse": true
            }
        ]',
        0,
        -1,
        0,
        0
    );

    exec $(SchemaName)._create_table_validate_columns;

    declare @actual bit;
    declare @actual_name sysname;
    declare @actual_default nvarchar(max);
    declare @actual_identity nvarchar(max);

    select
        @actual = [is_sparse],
        @actual_name = [default_name],
        @actual_default = [default_expression],
        @actual_identity = [identity_json]
    from #create_table_columns
    where [name] = N'Id';

    exec Assert.Equals @actual, 1, 'sparse is true';
    exec Assert.Equals @actual_name, N'DF_Test_Id', 'default name';
    exec Assert.MaxEquals @actual_default, N'(0)', 'default expression';

    declare @identity_equals bit;

    set @identity_equals = $(SchemaName).json_equals
    (
        @actual_identity,
        N'{ "seed": 10, "increment": 5 }',
        '', ''
    );

    exec Assert.Equals @identity_equals, 1, 'identity specification';
end
go


create or alter proc dbo.create_table_validate_columns_invalid_type_internal
as
begin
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

    insert into #create_table_spec
    (
        [columns_json],
        [dry_run],
        [timeout],
        [primary_key_supplied],
        [filegroups_supplied]
    )
    values
    (
        N'[ { "name": "Id", "type": "not_a_sql_type" } ]',
        0,
        -1,
        0,
        0
    );

    exec $(SchemaName)._create_table_validate_columns;
end
go
create or alter proc sstr.create_table_validate_columns_invalid_type_internal
as
begin
    exec Assert.Raises 'dbo.create_table_validate_columns_invalid_type_internal', 50002;
end
go


create or alter proc dbo.create_table_validate_columns_nullable_conflict_internal
as
begin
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

    insert into #create_table_spec
    (
        [columns_json],
        [dry_run],
        [timeout],
        [primary_key_supplied],
        [filegroups_supplied]
    )
    values
    (
        N'[ { "name": "Id", "type": "int?", "nullable": false } ]',
        0,
        -1,
        0,
        0
    );

    exec $(SchemaName)._create_table_validate_columns;
end
go

create or alter proc sstr.create_table_validate_columns_nullable_conflict
as
begin
    exec Assert.Raises 'dbo.create_table_validate_columns_nullable_conflict_internal', 50002;
end
go


create or alter proc dbo.create_table_validate_columns_missing_type_internal
as
begin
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

    insert into #create_table_spec
    (
        [columns_json],
        [dry_run],
        [timeout],
        [primary_key_supplied],
        [filegroups_supplied]
    )
    values
    (
        N'[ { "name": "Id" } ]',
        0,
        -1,
        0,
        0
    );

    exec $(SchemaName)._create_table_validate_columns;
end
go

create or alter proc sstr.create_table_validate_columns_missing_type
as
begin
    exec Assert.Raises 'dbo.create_table_validate_columns_missing_type_internal';
end
go


create or alter proc dbo.create_table_validate_columns_missing_name_internal
as
begin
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

    insert into #create_table_spec
    (
        [columns_json],
        [dry_run],
        [timeout],
        [primary_key_supplied],
        [filegroups_supplied]
    )
    values
    (
        N'[ { "type": "int" } ]',
        0,
        -1,
        0,
        0
    );

    exec $(SchemaName)._create_table_validate_columns;
end
go

create or alter proc sstr.create_table_validate_columns_missing_name
as
begin
    exec Assert.Raises 'dbo.create_table_validate_columns_missing_name_internal';
end
go


create or alter proc dbo.create_table_validate_columns_unknown_property_internal
as
begin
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

    insert into #create_table_spec
    (
        [columns_json],
        [dry_run],
        [timeout],
        [primary_key_supplied],
        [filegroups_supplied]
    )
    values
    (
        N'[ { "name": "Id", "type": "int", "unknown": true } ]',
        0,
        -1,
        0,
        0
    );

    exec $(SchemaName)._create_table_validate_columns;
end
go

create or alter proc sstr.create_table_validate_columns_unknown_property
as
begin
    exec Assert.Raises 'dbo.create_table_validate_columns_unknown_property_internal';
end
go


create or alter proc dbo.create_table_validate_columns_duplicate_property_internal
as
begin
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

    insert into #create_table_spec
    (
        [columns_json],
        [dry_run],
        [timeout],
        [primary_key_supplied],
        [filegroups_supplied]
    )
    values
    (
        N'[ { "name": "Id", "name": "OtherId", "type": "int" } ]',
        0,
        -1,
        0,
        0
    );

    exec $(SchemaName)._create_table_validate_columns;
end
go

create or alter proc sstr.create_table_validate_columns_duplicate_property
as
begin
    exec Assert.Raises 'dbo.create_table_validate_columns_duplicate_property_internal';
end
go


create or alter proc dbo.create_table_validate_columns_duplicate_names_internal
as
begin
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

    insert into #create_table_spec
    (
        [columns_json],
        [dry_run],
        [timeout],
        [primary_key_supplied],
        [filegroups_supplied]
    )
    values
    (
        N'[
            { "name": "Id", "type": "int" },
            { "name": "id", "type": "int" }
        ]',
        0,
        -1,
        0,
        0
    );

    exec $(SchemaName)._create_table_validate_columns;
end
go

create or alter proc sstr.create_table_validate_columns_duplicate_names
as
begin
    exec Assert.Raises 'dbo.create_table_validate_columns_duplicate_names_internal';
end
go


create or alter proc dbo.create_table_validate_columns_invalid_element_internal
as
begin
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

    insert into #create_table_spec
    (
        [columns_json],
        [dry_run],
        [timeout],
        [primary_key_supplied],
        [filegroups_supplied]
    )
    values
    (
        N'[ "Id" ]',
        0,
        -1,
        0,
        0
    );

    exec $(SchemaName)._create_table_validate_columns;
end
go

create or alter proc sstr.create_table_validate_columns_invalid_element
as
begin
    exec Assert.Raises 'dbo.create_table_validate_columns_invalid_element_internal';
end
go


create or alter proc dbo.create_table_validate_columns_computed_missing_expression_internal
as
begin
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

    insert into #create_table_spec
    (
        [columns_json],
        [dry_run],
        [timeout],
        [primary_key_supplied],
        [filegroups_supplied]
    )
    values
    (
        N'[ { "name": "Total", "computed": { "persisted": true } } ]',
        0,
        -1,
        0,
        0
    );

    exec $(SchemaName)._create_table_validate_columns;
end
go

create or alter proc sstr.create_table_validate_columns_computed_missing_expression
as
begin
    exec Assert.Raises 'dbo.create_table_validate_columns_computed_missing_expression_internal';
end
go