-- =============================================
-- Tests for $(SchemaName).drop_primary_key
-- =============================================

create or alter procedure dbo.drop_primary_key_setup
as
begin
    if object_id('dbo.__sstr_dpk_orders', 'U') is not null
        drop table dbo.__sstr_dpk_orders;
    if object_id('dbo.__sstr_dpk_products', 'U') is not null
        drop table dbo.__sstr_dpk_products;
    if object_id('dbo.__sstr_dpk_nopk', 'U') is not null
        drop table dbo.__sstr_dpk_nopk;

    create table dbo.__sstr_dpk_products
    (
        Id    int          not null constraint PK___sstr_dpk_products primary key,
        Code  nvarchar(50) null
    );

    create table dbo.__sstr_dpk_orders
    (
        Id        int not null constraint PK___sstr_dpk_orders primary key,
        ProductId int null
    );

    -- A table without a primary key.
    create table dbo.__sstr_dpk_nopk
    (
        Id    int          not null,
        Code  nvarchar(50) null
    );
end
go

create or alter procedure dbo.drop_primary_key_teardown
as
begin
    if object_id('dbo.__sstr_dpk_orders', 'U') is not null
        drop table dbo.__sstr_dpk_orders;
    if object_id('dbo.__sstr_dpk_products', 'U') is not null
        drop table dbo.__sstr_dpk_products;
    if object_id('dbo.__sstr_dpk_nopk', 'U') is not null
        drop table dbo.__sstr_dpk_nopk;
end
go

-- 1. Drops an existing primary key; other tables' PKs are untouched.
create or alter procedure sstr.drop_primary_key_should_drop_primary_key
as
begin
    declare
        @pk_products bit,
        @pk_orders   bit;

    exec dbo.drop_primary_key_setup;

    exec $(SchemaName).drop_primary_key @spec = N'{
        "table": "dbo.__sstr_dpk_products",
        "name":  "PK___sstr_dpk_products"
    }';

    set @pk_products = $(SchemaName).primary_key_exists(N'dbo.__sstr_dpk_products.Id');
    exec Assert.Equals @pk_products, 0;

    set @pk_orders = $(SchemaName).primary_key_exists(N'dbo.__sstr_dpk_orders.Id');
    exec Assert.Equals @pk_orders, 1;

    exec dbo.drop_primary_key_teardown;
end
go

-- 2. Re-running after the drop is a silent no-op.
create or alter procedure sstr.drop_primary_key_should_be_noop_when_already_dropped
as
begin
    declare
        @pk_products bit,
        @table_id    int;

    exec dbo.drop_primary_key_setup;

    exec $(SchemaName).drop_primary_key @spec = N'{
        "table": "dbo.__sstr_dpk_products"
    }';
    exec $(SchemaName).drop_primary_key @spec = N'{
        "table": "dbo.__sstr_dpk_products"
    }';

    set @pk_products = $(SchemaName).primary_key_exists(N'dbo.__sstr_dpk_products.Id');
    exec Assert.Equals @pk_products, 0;

    set @table_id = object_id(N'dbo.__sstr_dpk_products', N'U');
    exec Assert.IsNotNull @table_id;

    exec dbo.drop_primary_key_teardown;
end
go

-- 3. A supplied name that does not match the PK -> no-op, PK kept.
create or alter procedure sstr.drop_primary_key_should_be_noop_for_wrong_name
as
begin
    declare @pk_products bit;

    exec dbo.drop_primary_key_setup;

    exec $(SchemaName).drop_primary_key @spec = N'{
        "table": "dbo.__sstr_dpk_products",
        "name":  "PK_no_such"
    }';

    set @pk_products = $(SchemaName).primary_key_exists(N'dbo.__sstr_dpk_products.Id');
    exec Assert.Equals @pk_products, 1;

    exec dbo.drop_primary_key_teardown;
end
go

-- 4. A table without a primary key -> no-op, table kept.
create or alter procedure sstr.drop_primary_key_should_be_noop_when_pk_missing
as
begin
    declare @table_id int;

    exec dbo.drop_primary_key_setup;

    exec $(SchemaName).drop_primary_key @spec = N'{
        "table": "dbo.__sstr_dpk_nopk"
    }';

    set @table_id = object_id(N'dbo.__sstr_dpk_nopk', N'U');
    exec Assert.IsNotNull @table_id;

    exec dbo.drop_primary_key_teardown;
end
go

-- 5. A missing table -> no-op; unrelated PK is kept.
create or alter procedure sstr.drop_primary_key_should_be_noop_when_table_missing
as
begin
    declare
        @table_id    int,
        @pk_products bit;

    exec dbo.drop_primary_key_setup;

    exec $(SchemaName).drop_primary_key @spec = N'{
        "table": "dbo.__sstr_dpk_no_such_table"
    }';

    set @table_id = object_id(N'dbo.__sstr_dpk_no_such_table', N'U');
    exec Assert.IsNull @table_id;

    set @pk_products = $(SchemaName).primary_key_exists(N'dbo.__sstr_dpk_products.Id');
    exec Assert.Equals @pk_products, 1;

    exec dbo.drop_primary_key_teardown;
end
go

-- 6. dryRun reports the SQL without dropping.
create or alter procedure sstr.drop_primary_key_should_dry_run_without_dropping
as
begin
    declare @pk_products bit;

    exec dbo.drop_primary_key_setup;

    exec $(SchemaName).drop_primary_key @spec = N'{
        "table":  "dbo.__sstr_dpk_products",
        "name":   "PK___sstr_dpk_products",
        "dryRun": true
    }';

    set @pk_products = $(SchemaName).primary_key_exists(N'dbo.__sstr_dpk_products.Id');
    exec Assert.Equals @pk_products, 1;

    exec dbo.drop_primary_key_teardown;
end
go

-- 7. Invalid JSON -> error 50000.
create or alter procedure dbo.drop_primary_key_invalid_json_internal
as
begin
    declare @spec nvarchar(max) = N'this is not json';

    exec $(SchemaName).drop_primary_key @spec = @spec;
end
go

create or alter procedure sstr.drop_primary_key_should_error_for_invalid_json
as
begin
    exec Assert.Raises 'dbo.drop_primary_key_invalid_json_internal', 50000;
end
go

-- 8. Missing "table" -> error 50000; the PK is kept.
create or alter procedure dbo.drop_primary_key_missing_table_internal
as
begin
    declare @spec nvarchar(max) = N'{ "name": "PK___sstr_dpk_products" }';

    exec $(SchemaName).drop_primary_key @spec = @spec;
end
go

create or alter procedure sstr.drop_primary_key_should_error_when_table_missing_in_spec
as
begin
    declare @pk_products bit;

    exec dbo.drop_primary_key_setup;

    exec Assert.Raises 'dbo.drop_primary_key_missing_table_internal', 50000;

    set @pk_products = $(SchemaName).primary_key_exists(N'dbo.__sstr_dpk_products.Id');
    exec Assert.Equals @pk_products, 1;

    exec dbo.drop_primary_key_teardown;
end
go

-- 9. Empty "name" -> error 50000; the PK is kept.
create or alter procedure dbo.drop_primary_key_empty_name_internal
as
begin
    declare @spec nvarchar(max) = N'{
        "table": "dbo.__sstr_dpk_products",
        "name":  "   "
    }';

    exec $(SchemaName).drop_primary_key @spec = @spec;
end
go

create or alter procedure sstr.drop_primary_key_should_error_when_name_is_empty
as
begin
    declare @pk_products bit;

    exec dbo.drop_primary_key_setup;

    exec Assert.Raises 'dbo.drop_primary_key_empty_name_internal', 50000;

    set @pk_products = $(SchemaName).primary_key_exists(N'dbo.__sstr_dpk_products.Id');
    exec Assert.Equals @pk_products, 1;

    exec dbo.drop_primary_key_teardown;
end
go

-- 10. A foreign key referencing the PK -> error 50010; the PK is kept.
create or alter procedure dbo.drop_primary_key_fk_reference_internal
as
begin
    declare @spec nvarchar(max) = N'{ "table": "dbo.__sstr_dpk_products" }';

    exec $(SchemaName).drop_primary_key @spec = @spec;
end
go

create or alter procedure sstr.drop_primary_key_should_error_when_fk_references_pk
as
begin
    declare @pk_products bit;

    exec dbo.drop_primary_key_setup;

    alter table dbo.__sstr_dpk_orders
        add constraint FK___sstr_dpk_orders_products
        foreign key (ProductId) references dbo.__sstr_dpk_products (Id);

    exec Assert.Raises 'dbo.drop_primary_key_fk_reference_internal', 50010;

    set @pk_products = $(SchemaName).primary_key_exists(N'dbo.__sstr_dpk_products.Id');
    exec Assert.Equals @pk_products, 1;

    exec dbo.drop_primary_key_teardown;
end
go
