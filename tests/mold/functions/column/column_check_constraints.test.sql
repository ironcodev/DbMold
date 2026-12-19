-- =====================================================================
-- tests/mold/functions/column_check_constraints.test.sql
-- =====================================================================

-- ---------------------------------------------------------------------
-- Fixture: a table with several check constraints covering the
-- interesting shapes (single-column, multi-column, literal parens,
-- bracketed identifiers, NOT FOR REPLICATION, system-named).
-- ---------------------------------------------------------------------
create or alter procedure dbo.column_check_constraints_setup
as
begin
    if object_id(N'sstr.cc_test_table', N'U') is not null
        drop table sstr.cc_test_table;

    create table sstr.cc_test_table
    (
        id      int             not null,
        price   decimal(18,2)   not null,
        qty     int             not null,
        code    nvarchar(50)    not null,
        constraint ck_cc_price_positive check (price > 0),
        constraint ck_cc_qty_positive   check (qty >= 1),
        constraint ck_cc_price_qty      check (price > 0 and qty >= 1),
        constraint ck_cc_code_paren     check (code <> '('),
        constraint ck_cc_code_upper     check (code = upper(code))
    );

    -- a NOT FOR REPLICATION check constraint on price
    alter table sstr.cc_test_table
        add constraint ck_cc_price_nfr check not for replication (price < 1000000);
end;
go

create or alter procedure dbo.column_check_constraints_teardown
as
begin
    if object_id(N'sstr.cc_test_table', N'U') is not null
        drop table sstr.cc_test_table;
end;
go

-- ---------------------------------------------------------------------
-- Single-column constraint is returned
-- ---------------------------------------------------------------------
create or alter procedure sstr.column_check_constraints_single_column
as
begin
    exec dbo.column_check_constraints_setup

    declare @col  $(SchemaName).object_name = N'sstr.cc_test_table.price';
    declare @rows table (constraint_name sysname);

    insert  @rows (constraint_name)
    select  t.constraint_name
    from    $(SchemaName).column_check_constraints(@col) t;

    declare @cnt int = (select count(*) from @rows);
    declare @has bit = case when exists
        (select 1 from @rows where constraint_name = N'ck_cc_price_positive')
        then 1 else 0 end;

    exec Assert.Equals @cnt, 3, 'price: column-level + nfr + multi-column';
    exec Assert.IsTrue @has, 'price: ck_cc_price_positive present';

    exec dbo.column_check_constraints_teardown
end;
go

-- ---------------------------------------------------------------------
-- Multi-column constraint is returned for each participating column
-- ---------------------------------------------------------------------
create or alter procedure sstr.column_check_constraints_multi_column
as
begin
    exec dbo.column_check_constraints_setup

    declare @col_p $(SchemaName).object_name = N'sstr.cc_test_table.price';
    declare @col_q $(SchemaName).object_name = N'sstr.cc_test_table.qty';

    declare @has_p bit = case when exists
        (select 1 from $(SchemaName).column_check_constraints(@col_p) t
         where t.constraint_name = N'ck_cc_price_qty')
        then 1 else 0 end;

    declare @has_q bit = case when exists
        (select 1 from $(SchemaName).column_check_constraints(@col_q) t
         where t.constraint_name = N'ck_cc_price_qty')
        then 1 else 0 end;

    exec Assert.IsTrue @has_p, 'price: multi-column ck_cc_price_qty present';
    exec Assert.IsTrue @has_q, 'qty: multi-column ck_cc_price_qty present';

    exec dbo.column_check_constraints_teardown
end;
go

-- ---------------------------------------------------------------------
-- Bracketed / quoted column name in the parameter is accepted
-- ---------------------------------------------------------------------
create or alter procedure sstr.column_check_constraints_quoted_column
as
begin
    exec dbo.column_check_constraints_setup
    
    declare @col $(SchemaName).object_name = N'[sstr].[cc_test_table].[price]';

    declare @has bit = case when exists
        (select 1 from $(SchemaName).column_check_constraints(@col) t
         where t.constraint_name = N'ck_cc_price_positive')
        then 1 else 0 end;

    exec Assert.IsTrue @has, 'quoted column: ck_cc_price_positive present';

    exec dbo.column_check_constraints_teardown
end;
go

-- ---------------------------------------------------------------------
-- A column with no check constraints returns an empty set
-- ---------------------------------------------------------------------
create or alter procedure sstr.column_check_constraints_no_constraints
as
begin
    exec dbo.column_check_constraints_setup

    declare @col $(SchemaName).object_name = N'sstr.cc_test_table.id';

    declare @cnt int = (select count(*) from $(SchemaName).column_check_constraints(@col) t);

    exec Assert.Equals @cnt, 0, 'id: no check constraints';

    exec dbo.column_check_constraints_teardown
end;
go

-- ---------------------------------------------------------------------
-- A non-existent column returns an empty set
-- ---------------------------------------------------------------------
create or alter procedure sstr.column_check_constraints_unknown_column
as
begin
    exec dbo.column_check_constraints_setup

    declare @col $(SchemaName).object_name = N'sstr.cc_test_table.does_not_exist';

    declare @cnt int = (select count(*) from $(SchemaName).column_check_constraints(@col) t);

    exec Assert.Equals @cnt, 0, 'unknown column: empty result';

    exec dbo.column_check_constraints_teardown
end;
go

-- ---------------------------------------------------------------------
-- Definition is normalized via _normalize_check_constraint
-- ---------------------------------------------------------------------
create or alter procedure sstr.column_check_constraints_definition_normalized
as
begin
    exec dbo.column_check_constraints_setup

    declare @col $(SchemaName).object_name = N'sstr.cc_test_table.price';

    declare @raw nvarchar(max) =
        (select top 1 cc.definition
         from   sys.check_constraints cc
         where  cc.parent_object_id = object_id(N'sstr.cc_test_table')
           and  cc.name = N'ck_cc_price_positive');

    declare @expected nvarchar(max) = $(SchemaName)._normalize_check_constraint(@raw);

    declare @actual nvarchar(max) =
        (select t.definition
         from   $(SchemaName).column_check_constraints(@col) t
         where  t.constraint_name = N'ck_cc_price_positive');

    declare @eq bit = $(SchemaName).check_constraint_equals(@actual, @expected);
    exec Assert.IsTrue @eq, 'definition: normalized';

    exec dbo.column_check_constraints_teardown
end;
go

-- ---------------------------------------------------------------------
-- Metadata columns are populated
-- ---------------------------------------------------------------------
create or alter procedure sstr.column_check_constraints_metadata
as
begin
    exec dbo.column_check_constraints_setup

    declare @col $(SchemaName).object_name = N'sstr.cc_test_table.price';

    declare @row table
    (
        constraint_name         sysname,
        constraint_object_id    int,
        definition              nvarchar(max),
        create_date             datetime,
        modify_date             datetime,
        ms_shipped              bit,
        published               bit,
        schema_published        bit,
        disabled                bit,
        not_for_replication     bit,
        not_trusted             bit,
        uses_database_collation       bit,
        system_named            bit
    );

    insert  @row
    select  t.constraint_name, t.constraint_object_id, t.definition, t.create_date, t.modify_date,
            t.ms_shipped, t.published, t.schema_published, t.disabled,
            t.not_for_replication, t.not_trusted, t.uses_database_collation, t.system_named
    from    $(SchemaName).column_check_constraints(@col) t
    where   t.constraint_name = N'ck_cc_price_nfr';

    declare @cnt int = (select count(*) from @row);
    declare @nfr bit = (select not_for_replication from @row);
    declare @oid int = (select constraint_object_id from @row);
    declare @nonnull int = (select case when constraint_object_id is null then 0 else 1 end from @row);
    declare @oid_gt_0 bit = case when @oid > 0 then 1 else 0 end;
    
    exec Assert.Equals @cnt, 1, 'metadata: nfr row present';
    exec Assert.IsTrue @nfr, 'metadata: not_for_replication = 1';
    exec Assert.Equals @nonnull, 1, 'metadata: constraint_object_id populated';
    exec Assert.IsTrue @oid_gt_0, 'metadata: constraint_object_id positive';

    exec dbo.column_check_constraints_teardown
end;
go