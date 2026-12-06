-- =============================================
-- Tests for $(SchemaName).sequence_info
-- =============================================

create or alter procedure dbo.sequence_info_setup
as
begin
    drop sequence if exists dbo.__sstr_seq_basic;
    drop sequence if exists dbo.__sstr_seq_default;
    drop sequence if exists dbo.__sstr_seq_decimal;

    if object_id('dbo.__sstr_seq_tbl', 'U') is not null
        drop table dbo.__sstr_seq_tbl;

    if schema_id('__sstr_seq_schema') is not null
    begin
        if object_id('__sstr_seq_schema.__sstr_seq_custom', 'SO') is not null
            drop sequence __sstr_seq_schema.__sstr_seq_custom;

        exec(N'drop schema __sstr_seq_schema');
    end;

    exec(N'create schema __sstr_seq_schema');

    create sequence dbo.__sstr_seq_basic
        as bigint
        start with 1
        increment by 1
        no cache;

    create sequence dbo.__sstr_seq_default
        as int;

    create sequence dbo.__sstr_seq_decimal
        as decimal(5, 0)
        start with 5
        increment by 5
        minvalue 0
        maxvalue 99999;

    create sequence __sstr_seq_schema.__sstr_seq_custom
        as int
        start with 10
        increment by 5
        minvalue 5
        maxvalue 100
        cycle
        no cache;

    create table dbo.__sstr_seq_tbl
    (
        Id int not null
    );
end
go

create or alter procedure dbo.sequence_info_teardown
as
begin
    drop sequence if exists dbo.__sstr_seq_basic;
    drop sequence if exists dbo.__sstr_seq_default;
    drop sequence if exists dbo.__sstr_seq_decimal;

    if object_id('dbo.__sstr_seq_tbl', 'U') is not null
        drop table dbo.__sstr_seq_tbl;

    -- Sequences must be dropped before their schema can be dropped.
    if schema_id('__sstr_seq_schema') is not null
    begin
        if object_id('__sstr_seq_schema.__sstr_seq_custom', 'SO') is not null
            drop sequence __sstr_seq_schema.__sstr_seq_custom;

        exec(N'drop schema __sstr_seq_schema');
    end;
end
go

-- 1. Finds a sequence by its unqualified name (dbo is the default schema).
create or alter procedure sstr.sequence_info_should_find_unqualified_name
as
begin
    exec dbo.sequence_info_setup;

    declare @count int =
        (select count(*) from $(SchemaName).sequence_info(N'__sstr_seq_basic'));
    exec Assert.Equals @count, 1;

    declare @schema sysname =
        (select schema_name from $(SchemaName).sequence_info(N'__sstr_seq_basic'));
    exec Assert.Equals @schema, N'dbo';

    exec dbo.sequence_info_teardown;
end
go

-- 2. Reports the metadata of a bigint sequence.
create or alter procedure sstr.sequence_info_should_report_bigint_metadata
as
begin
    exec dbo.sequence_info_setup;

    create table #i
    (
        type_name        sysname,
        type_schema_name sysname,
        system_type_id   int,
        [precision]      tinyint,
        [scale]          tinyint,
        start_value      decimal(38, 0),
        increment        decimal(38, 0),
        minimum_value    decimal(38, 0),
        maximum_value    decimal(38, 0),
        current_value    decimal(38, 0),
        is_cycling       bit,
        is_cached        bit,
        cache_size       int,
        is_exhausted     bit
    );

    insert #i
    select
        type_name,
        type_schema_name,
        system_type_id,
        [precision],
        [scale],
        start_value,
        increment,
        minimum_value,
        maximum_value,
        current_value,
        is_cycling,
        is_cached,
        cache_size,
        is_exhausted
    from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic');

    declare @type_name sysname = (select type_name from #i);
    exec Assert.Equals @type_name, N'bigint';

    declare @type_schema_name sysname = (select type_schema_name from #i);
    exec Assert.Equals @type_schema_name, N'sys';

    declare @system_type_id int = (select system_type_id from #i);
    exec Assert.Equals @system_type_id, 127;

    declare @precision tinyint = (select [precision] from #i);
    exec Assert.Equals @precision, 19;

    declare @scale tinyint = (select [scale] from #i);
    exec Assert.Equals @scale, 0;

    declare @start_value decimal(38, 0) = (select start_value from #i);
    exec Assert.Equals @start_value, 1;

    declare @increment decimal(38, 0) = (select increment from #i);
    exec Assert.Equals @increment, 1;

    declare @minimum_value decimal(38, 0) = (select minimum_value from #i);
    declare @bigint_min decimal(38, 0) = -9223372036854775808;
    exec Assert.Equals @minimum_value, @bigint_min;

    declare @maximum_value decimal(38, 0) = (select maximum_value from #i);
    declare @bigint_max decimal(38, 0) = 9223372036854775807;
    exec Assert.Equals @maximum_value, @bigint_max;

    declare @current_value decimal(38, 0) = (select current_value from #i);
    exec Assert.Equals @current_value, 1;

    declare @is_cycling bit = (select is_cycling from #i);
    exec Assert.Equals @is_cycling, 0;

    declare @is_cached bit = (select is_cached from #i);
    exec Assert.Equals @is_cached, 0;

    declare @cache_size int = (select cache_size from #i);
    exec Assert.IsNull @cache_size;

    declare @is_exhausted bit = (select is_exhausted from #i);
    exec Assert.Equals @is_exhausted, 0;

    drop table #i;

    exec dbo.sequence_info_teardown;
end
go

-- 3. Reports decimal(p, 0) precision, scale and type bounds.
create or alter procedure sstr.sequence_info_should_report_decimal_metadata
as
begin
    exec dbo.sequence_info_setup;

    declare @type_name sysname =
        (select type_name from $(SchemaName).sequence_info(N'dbo.__sstr_seq_decimal'));
    exec Assert.Equals @type_name, N'decimal';

    declare @precision tinyint =
        (select [precision] from $(SchemaName).sequence_info(N'dbo.__sstr_seq_decimal'));
    exec Assert.Equals @precision, 5;

    declare @scale tinyint =
        (select [scale] from $(SchemaName).sequence_info(N'dbo.__sstr_seq_decimal'));
    exec Assert.Equals @scale, 0;

    declare @start_value decimal(38, 0) =
        (select start_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_decimal'));
    exec Assert.Equals @start_value, 5;

    declare @increment decimal(38, 0) =
        (select increment from $(SchemaName).sequence_info(N'dbo.__sstr_seq_decimal'));
    exec Assert.Equals @increment, 5;

    declare @minimum_value decimal(38, 0) =
        (select minimum_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_decimal'));
    exec Assert.Equals @minimum_value, 0;

    declare @maximum_value decimal(38, 0) =
        (select maximum_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_decimal'));
    exec Assert.Equals @maximum_value, 99999;

    exec dbo.sequence_info_teardown;
end
go

-- 4. Reports a custom sequence in another schema, including cycle/cache flags.
create or alter procedure sstr.sequence_info_should_report_custom_attributes
as
begin
    exec dbo.sequence_info_setup;

    declare @schema_name sysname =
        (select schema_name from $(SchemaName).sequence_info(N'__sstr_seq_schema.__sstr_seq_custom'));
    exec Assert.Equals @schema_name, N'__sstr_seq_schema';

    declare @sequence_name sysname =
        (select sequence_name from $(SchemaName).sequence_info(N'__sstr_seq_schema.__sstr_seq_custom'));
    exec Assert.Equals @sequence_name, N'__sstr_seq_custom';

    declare @start_value decimal(38, 0) =
        (select start_value from $(SchemaName).sequence_info(N'__sstr_seq_schema.__sstr_seq_custom'));
    exec Assert.Equals @start_value, 10;

    declare @increment decimal(38, 0) =
        (select increment from $(SchemaName).sequence_info(N'__sstr_seq_schema.__sstr_seq_custom'));
    exec Assert.Equals @increment, 5;

    declare @minimum_value decimal(38, 0) =
        (select minimum_value from $(SchemaName).sequence_info(N'__sstr_seq_schema.__sstr_seq_custom'));
    exec Assert.Equals @minimum_value, 5;

    declare @maximum_value decimal(38, 0) =
        (select maximum_value from $(SchemaName).sequence_info(N'__sstr_seq_schema.__sstr_seq_custom'));
    exec Assert.Equals @maximum_value, 100;

    declare @is_cycling bit =
        (select is_cycling from $(SchemaName).sequence_info(N'__sstr_seq_schema.__sstr_seq_custom'));
    exec Assert.Equals @is_cycling, 1;

    declare @is_cached bit =
        (select is_cached from $(SchemaName).sequence_info(N'__sstr_seq_schema.__sstr_seq_custom'));
    exec Assert.Equals @is_cached, 0;

    exec dbo.sequence_info_teardown;
end
go

-- 5. Accepts a bracket-quoted name.
create or alter procedure sstr.sequence_info_should_accept_bracket_quoted_name
as
begin
    exec dbo.sequence_info_setup;

    declare @count int =
        (select count(*) from $(SchemaName).sequence_info(N'[dbo].[__sstr_seq_basic]'));
    exec Assert.Equals @count, 1;

    declare @sequence_name sysname =
        (select sequence_name from $(SchemaName).sequence_info(N'[dbo].[__sstr_seq_basic]'));
    exec Assert.Equals @sequence_name, N'__sstr_seq_basic';

    exec dbo.sequence_info_teardown;
end
go

-- 6. Accepts a db.schema.sequence name.
create or alter procedure sstr.sequence_info_should_accept_db_qualified_name
as
begin
    exec dbo.sequence_info_setup;

    declare @current_db sysname = db_name();
    declare @name nvarchar(1035) = @current_db + N'.dbo.__sstr_seq_basic';

    declare @count int =
        (select count(*) from $(SchemaName).sequence_info(@name));
    exec Assert.Equals @count, 1;

    declare @db sysname =
        (select [db] from $(SchemaName).sequence_info(@name));
    exec Assert.Equals @db, @current_db;

    exec dbo.sequence_info_teardown;
end
go

-- 7. current_value is the last value obligated, not the next value.
create or alter procedure sstr.sequence_info_should_report_last_obligated_value
as
begin
    exec dbo.sequence_info_setup;

    declare @current_value decimal(38, 0) =
        (select current_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @current_value, 1;

    declare @next bigint;
    select @next = next value for dbo.__sstr_seq_basic;
    exec Assert.Equals @next, 1;

    -- The first value was 1; current_value records the value just obligated.
    declare @current_after_first decimal(38, 0) =
        (select current_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @current_after_first, 1;

    select @next = next value for dbo.__sstr_seq_basic;
    exec Assert.Equals @next, 2;

    declare @current_after_second decimal(38, 0) =
        (select current_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @current_after_second, 2;

    exec dbo.sequence_info_teardown;
end
go

-- 8. Returns no rows for a missing sequence.
create or alter procedure sstr.sequence_info_should_return_empty_for_missing_sequence
as
begin
    exec dbo.sequence_info_setup;

    declare @count int =
        (select count(*) from $(SchemaName).sequence_info(N'dbo.__sstr_seq_no_such'));
    exec Assert.Equals @count, 0;

    exec dbo.sequence_info_teardown;
end
go

-- 9. Returns no rows for a missing schema.
create or alter procedure sstr.sequence_info_should_return_empty_for_missing_schema
as
begin
    exec dbo.sequence_info_setup;

    declare @count int =
        (select count(*) from $(SchemaName).sequence_info(N'__sstr_seq_no_schema.__sstr_seq_basic'));
    exec Assert.Equals @count, 0;

    exec dbo.sequence_info_teardown;
end
go

-- 10. Returns no rows for a cross-database name.
create or alter procedure sstr.sequence_info_should_return_empty_for_cross_database_name
as
begin
    exec dbo.sequence_info_setup;

    declare @count int =
        (select count(*) from $(SchemaName).sequence_info(N'tempdb.dbo.__sstr_seq_basic'));
    exec Assert.Equals @count, 0;

    exec dbo.sequence_info_teardown;
end
go

-- 11. A table with the same name is not a sequence.
create or alter procedure sstr.sequence_info_should_return_empty_for_table_with_same_name
as
begin
    exec dbo.sequence_info_setup;

    declare @count int =
        (select count(*) from $(SchemaName).sequence_info(N'dbo.__sstr_seq_tbl'));
    exec Assert.Equals @count, 0;

    exec dbo.sequence_info_teardown;
end
go

-- 12. Returns no rows for a four-part (column) name.
create or alter procedure sstr.sequence_info_should_return_empty_for_invalid_name
as
begin
    exec dbo.sequence_info_setup;

    declare @name nvarchar(1035) = db_name() + N'.dbo.__sstr_seq_basic.col';
    declare @count int =
        (select count(*) from $(SchemaName).sequence_info(@name));
    exec Assert.Equals @count, 0;

    exec dbo.sequence_info_teardown;
end
go

-- 13. Reports an int sequence that uses the engine-default cache size.
create or alter procedure sstr.sequence_info_should_report_default_cache
as
begin
    exec dbo.sequence_info_setup;

    declare @type_name sysname =
        (select type_name from $(SchemaName).sequence_info(N'dbo.__sstr_seq_default'));
    exec Assert.Equals @type_name, N'int';

    declare @precision tinyint =
        (select [precision] from $(SchemaName).sequence_info(N'dbo.__sstr_seq_default'));
    exec Assert.Equals @precision, 10;

    declare @start_value decimal(38, 0) =
        (select start_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_default'));
    exec Assert.Equals @start_value, -2147483648;

    declare @is_cached bit =
        (select is_cached from $(SchemaName).sequence_info(N'dbo.__sstr_seq_default'));
    exec Assert.Equals @is_cached, 1;

    declare @cache_size int =
        (select cache_size from $(SchemaName).sequence_info(N'dbo.__sstr_seq_default'));
    exec Assert.IsNull @cache_size;

    exec dbo.sequence_info_teardown;
end
go
