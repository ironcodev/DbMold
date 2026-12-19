-- =============================================
-- Tests for $(SchemaName).create_sequence
-- =============================================

create or alter procedure dbo.create_sequence_setup
as
begin
    drop sequence if exists dbo.__sstr_seq_basic;

    if object_id('dbo.__sstr_seq_tbl', 'U') is not null
        drop table dbo.__sstr_seq_tbl;

    if schema_id('__sstr_seq_schema') is not null
    begin
        if object_id('__sstr_seq_schema.__sstr_seq_custom', 'SO') is not null
            drop sequence __sstr_seq_schema.__sstr_seq_custom;

        exec(N'drop schema __sstr_seq_schema');
    end;

    exec(N'create schema __sstr_seq_schema');
end
go

create or alter procedure dbo.create_sequence_teardown
as
begin
    drop sequence if exists dbo.__sstr_seq_basic;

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

-- 1. Creates a sequence with every option defaulted.
create or alter procedure sstr.create_sequence_should_create_with_defaults
as
begin
    exec dbo.create_sequence_setup;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_sequence @spec = N'{ "name": "__sstr_seq_basic" }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'CREATED';
    drop table #r;

    declare @count int =
        (select count(*) from sys.sequences
         where object_id = object_id(N'dbo.__sstr_seq_basic', N'SO'));
    exec Assert.Equals @count, 1;

    declare @type_name sysname =
        (select type_name from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @type_name, N'bigint';

    declare @start_value decimal(38, 0) =
        (select start_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    declare @bigint_min decimal(38, 0) = -9223372036854775808;
    exec Assert.Equals @start_value, @bigint_min;

    declare @increment decimal(38, 0) =
        (select increment from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @increment, 1;

    declare @minimum_value decimal(38, 0) =
        (select minimum_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @minimum_value, @bigint_min;

    declare @maximum_value decimal(38, 0) =
        (select maximum_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    declare @bigint_max decimal(38, 0) = 9223372036854775807;
    exec Assert.Equals @maximum_value, @bigint_max;

    declare @is_cycling bit =
        (select is_cycling from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @is_cycling, 0;

    declare @is_cached bit =
        (select is_cached from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @is_cached, 1;

    declare @cache_size int =
        (select cache_size from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.IsNull @cache_size;

    exec dbo.create_sequence_teardown;
end
go

-- 2. Creates a sequence with explicit attributes.
create or alter procedure sstr.create_sequence_should_create_with_custom_attributes
as
begin
    exec dbo.create_sequence_setup;

    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "int",
        "start": 100,
        "increment": 10,
        "min": 50,
        "max": 1000,
        "cycle": true,
        "cache": false
    }';

    declare @type_name sysname =
        (select type_name from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @type_name, N'int';

    declare @precision tinyint =
        (select [precision] from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @precision, 10;

    declare @start_value decimal(38, 0) =
        (select start_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @start_value, 100;

    declare @increment decimal(38, 0) =
        (select increment from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @increment, 10;

    declare @minimum_value decimal(38, 0) =
        (select minimum_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @minimum_value, 50;

    declare @maximum_value decimal(38, 0) =
        (select maximum_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @maximum_value, 1000;

    declare @is_cycling bit =
        (select is_cycling from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @is_cycling, 1;

    declare @is_cached bit =
        (select is_cached from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @is_cached, 0;

    exec dbo.create_sequence_teardown;
end
go

-- 3. Defaults start to min for an ascending sequence.
create or alter procedure sstr.create_sequence_should_default_start_to_min_when_ascending
as
begin
    exec dbo.create_sequence_setup;

    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "int",
        "increment": 2,
        "min": 10,
        "max": 20
    }';

    declare @start_value decimal(38, 0) =
        (select start_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @start_value, 10;

    declare @increment decimal(38, 0) =
        (select increment from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @increment, 2;

    exec dbo.create_sequence_teardown;
end
go

-- 4. Defaults start to max for a descending sequence.
create or alter procedure sstr.create_sequence_should_default_start_to_max_when_descending
as
begin
    exec dbo.create_sequence_setup;

    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "int",
        "increment": -1,
        "min": 1,
        "max": 10
    }';

    declare @start_value decimal(38, 0) =
        (select start_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @start_value, 10;

    declare @increment decimal(38, 0) =
        (select increment from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @increment, -1;

    exec dbo.create_sequence_teardown;
end
go

-- 5. Applies an explicit cache_size.
create or alter procedure sstr.create_sequence_should_apply_cache_size
as
begin
    exec dbo.create_sequence_setup;

    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "bigint",
        "cache_size": 5
    }';

    declare @cache_size int =
        (select cache_size from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @cache_size, 5;

    declare @is_cached bit =
        (select is_cached from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @is_cached, 1;

    exec dbo.create_sequence_teardown;
end
go

-- 6. Uses the tinyint type bounds when min/max are omitted.
create or alter procedure sstr.create_sequence_should_use_tinyint_bounds
as
begin
    exec dbo.create_sequence_setup;

    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "tinyint"
    }';

    declare @type_name sysname =
        (select type_name from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @type_name, N'tinyint';

    declare @precision tinyint =
        (select [precision] from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @precision, 3;

    declare @start_value decimal(38, 0) =
        (select start_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @start_value, 0;

    declare @minimum_value decimal(38, 0) =
        (select minimum_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @minimum_value, 0;

    declare @maximum_value decimal(38, 0) =
        (select maximum_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @maximum_value, 255;

    exec dbo.create_sequence_teardown;
end
go

-- 7. Supports numeric(p, 0).
create or alter procedure sstr.create_sequence_should_support_numeric_scale_zero
as
begin
    exec dbo.create_sequence_setup;

    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "numeric(7,0)"
    }';

    declare @type_name sysname =
        (select type_name from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @type_name, N'numeric';

    declare @precision tinyint =
        (select [precision] from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @precision, 7;

    declare @start_value decimal(38, 0) =
        (select start_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @start_value, -9999999;

    declare @minimum_value decimal(38, 0) =
        (select minimum_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @minimum_value, -9999999;

    declare @maximum_value decimal(38, 0) =
        (select maximum_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @maximum_value, 9999999;

    exec dbo.create_sequence_teardown;
end
go

-- 8. Idempotent: re-running the same spec is a NO CHANGE.
create or alter procedure sstr.create_sequence_should_be_idempotent
as
begin
    exec dbo.create_sequence_setup;

    declare @spec nvarchar(max) = N'{
        "name": "__sstr_seq_basic",
        "type": "int",
        "start": 42,
        "increment": 3,
        "cache": false
    }';

    exec $(SchemaName).create_sequence @spec = @spec;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_sequence @spec = @spec;

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'NO CHANGE';
    drop table #r;

    declare @count int =
        (select count(*) from sys.sequences
         where object_id = object_id(N'dbo.__sstr_seq_basic', N'SO'));
    exec Assert.Equals @count, 1;

    declare @start_value decimal(38, 0) =
        (select start_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @start_value, 42;

    declare @increment decimal(38, 0) =
        (select increment from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @increment, 3;

    exec dbo.create_sequence_teardown;
end
go

-- 9. Converges increment with ALTER SEQUENCE, preserving the current value.
create or alter procedure sstr.create_sequence_should_alter_increment
as
begin
    exec dbo.create_sequence_setup;

    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "int",
        "start": 1,
        "increment": 1,
        "cache": false
    }';

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "int",
        "start": 1,
        "increment": 2,
        "cache": false
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'ALTERED';
    drop table #r;

    declare @increment decimal(38, 0) =
        (select increment from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @increment, 2;

    declare @current_value decimal(38, 0) =
        (select current_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @current_value, 1;

    exec dbo.create_sequence_teardown;
end
go

-- 10. Converges the cycle and cache flags.
create or alter procedure sstr.create_sequence_should_alter_cycle_and_cache
as
begin
    exec dbo.create_sequence_setup;

    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "bigint",
        "start": 1,
        "cache": true
    }';

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "bigint",
        "start": 1,
        "cycle": true,
        "cache": false
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'ALTERED';
    drop table #r;

    declare @is_cycling bit =
        (select is_cycling from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @is_cycling, 1;

    declare @is_cached bit =
        (select is_cached from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @is_cached, 0;

    exec dbo.create_sequence_teardown;
end
go

-- 11. A start change restarts the sequence at the requested value.
create or alter procedure sstr.create_sequence_should_reset_current_on_start_change
as
begin
    exec dbo.create_sequence_setup;

    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "bigint",
        "start": 1,
        "cache": false
    }';

    declare @first bigint;
    select @first = next value for dbo.__sstr_seq_basic;
    exec Assert.Equals @first, 1;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "bigint",
        "start": 100,
        "cache": false
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'ALTERED';
    drop table #r;

    declare @current_value decimal(38, 0) =
        (select current_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @current_value, 100;

    declare @next bigint;
    select @next = next value for dbo.__sstr_seq_basic;
    exec Assert.Equals @next, 100;

    exec dbo.create_sequence_teardown;
end
go

-- 12. A type change re-creates the sequence (drop + create).
create or alter procedure sstr.create_sequence_should_recreate_on_type_change
as
begin
    exec dbo.create_sequence_setup;

    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "int",
        "start": 1,
        "cache": false
    }';

    declare @old_object_id int = object_id(N'dbo.__sstr_seq_basic', N'SO');

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "bigint",
        "start": 1,
        "cache": false
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'ALTERED';
    drop table #r;

    declare @type_name sysname =
        (select type_name from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @type_name, N'bigint';

    declare @new_object_id int = object_id(N'dbo.__sstr_seq_basic', N'SO');
    exec Assert.IsNotNull @new_object_id;
    exec Assert.NotEquals @new_object_id, @old_object_id;

    declare @count int =
        (select count(*) from sys.sequences
         where object_id = object_id(N'dbo.__sstr_seq_basic', N'SO'));
    exec Assert.Equals @count, 1;

    exec dbo.create_sequence_teardown;
end
go

-- 13. "rebuild": true re-creates the sequence even with an identical spec.
create or alter procedure sstr.create_sequence_should_rebuild
as
begin
    exec dbo.create_sequence_setup;

    declare @spec nvarchar(max) = N'{
        "name": "__sstr_seq_basic",
        "type": "bigint",
        "start": 1,
        "cache": false
    }';

    exec $(SchemaName).create_sequence @spec = @spec;

    declare @old_object_id int = object_id(N'dbo.__sstr_seq_basic', N'SO');

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "bigint",
        "start": 1,
        "cache": false,
        "rebuild": true
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'ALTERED';
    drop table #r;

    declare @new_object_id int = object_id(N'dbo.__sstr_seq_basic', N'SO');
    exec Assert.IsNotNull @new_object_id;
    exec Assert.NotEquals @new_object_id, @old_object_id;

    declare @count int =
        (select count(*) from sys.sequences
         where object_id = object_id(N'dbo.__sstr_seq_basic', N'SO'));
    exec Assert.Equals @count, 1;

    exec dbo.create_sequence_teardown;
end
go

-- 14. A dry run returns the CREATE SQL and creates nothing.
create or alter procedure sstr.create_sequence_should_not_create_on_dry_run
as
begin
    exec dbo.create_sequence_setup;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "bigint",
        "start": 5,
        "increment": 2,
        "dryRun": true
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'DRY RUN';

    declare @detail nvarchar(max) = (select detail from #r);
    declare @expected nvarchar(max) = N'create sequence [dbo].[__sstr_seq_basic] as bigint start with 5 increment by 2 minvalue -9223372036854775808 maxvalue 9223372036854775807 no cycle cache;';
    exec Assert.MaxEquals @detail, @expected;
    drop table #r;

    declare @count int =
        (select count(*) from sys.sequences
         where object_id = object_id(N'dbo.__sstr_seq_basic', N'SO'));
    exec Assert.Equals @count, 0;

    exec dbo.create_sequence_teardown;
end
go

-- 15. A type-change dry run returns DROP + CRLF + CREATE and changes nothing.
create or alter procedure sstr.create_sequence_should_report_two_lines_on_type_change_dry_run
as
begin
    exec dbo.create_sequence_setup;

    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "int",
        "start": 1,
        "cache": false
    }';

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "bigint",
        "start": 1,
        "cache": false,
        "dryRun": true
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'DRY RUN';

    declare @detail nvarchar(max) = (select detail from #r);
    declare @expected nvarchar(max) =
        N'drop sequence if exists [dbo].[__sstr_seq_basic];'
        + char(13) + char(10)
        + N'create sequence [dbo].[__sstr_seq_basic] as bigint start with 1 increment by 1 minvalue -9223372036854775808 maxvalue 9223372036854775807 no cycle no cache;';
    exec Assert.MaxEquals @detail, @expected;
    drop table #r;

    declare @type_name sysname =
        (select type_name from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @type_name, N'int';

    declare @count int =
        (select count(*) from sys.sequences
         where object_id = object_id(N'dbo.__sstr_seq_basic', N'SO'));
    exec Assert.Equals @count, 1;

    exec dbo.create_sequence_teardown;
end
go

-- 16. An omitted "type" resolves to bigint, so an int sequence is recreated.
create or alter procedure sstr.create_sequence_should_default_omitted_type_to_bigint
as
begin
    exec dbo.create_sequence_setup;

    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "int",
        "start": 1,
        "cache": false
    }';

    declare @old_object_id int = object_id(N'dbo.__sstr_seq_basic', N'SO');

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "start": 1,
        "cache": false
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'ALTERED';
    drop table #r;

    declare @type_name sysname =
        (select type_name from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @type_name, N'bigint';

    declare @new_object_id int = object_id(N'dbo.__sstr_seq_basic', N'SO');
    exec Assert.NotEquals @new_object_id, @old_object_id;

    exec dbo.create_sequence_teardown;
end
go

-- 17. Invalid JSON -> error 50000.
create or alter procedure dbo.create_sequence_invalid_json_internal
as
begin
    exec $(SchemaName).create_sequence @spec = N'{ not valid json';
end
go

create or alter procedure sstr.create_sequence_should_error_for_invalid_json
as
begin
    exec dbo.create_sequence_setup;

    exec Assert.Raises 'dbo.create_sequence_invalid_json_internal', 50000;

    exec dbo.create_sequence_teardown;
end
go

-- 18. Missing name -> error 50000.
create or alter procedure dbo.create_sequence_missing_name_internal
as
begin
    exec $(SchemaName).create_sequence @spec = N'{}';
end
go

create or alter procedure sstr.create_sequence_should_error_for_missing_name
as
begin
    exec dbo.create_sequence_setup;

    exec Assert.Raises 'dbo.create_sequence_missing_name_internal', 50000;

    exec dbo.create_sequence_teardown;
end
go

-- 19. Empty name -> error 50000.
create or alter procedure dbo.create_sequence_empty_name_internal
as
begin
    exec $(SchemaName).create_sequence @spec = N'{ "name": "" }';
end
go

create or alter procedure sstr.create_sequence_should_error_for_empty_name
as
begin
    exec dbo.create_sequence_setup;

    exec Assert.Raises 'dbo.create_sequence_empty_name_internal', 50000;

    exec dbo.create_sequence_teardown;
end
go

-- 20. Four-part name -> error 50000.
create or alter procedure dbo.create_sequence_invalid_name_internal
as
begin
    declare @name nvarchar(1035) = db_name() + N'.dbo.__sstr_seq_basic.col';
    declare @spec nvarchar(max) = N'{ "name": "' + @name + N'" }';

    exec $(SchemaName).create_sequence @spec = @spec;
end
go

create or alter procedure sstr.create_sequence_should_error_for_invalid_name
as
begin
    exec dbo.create_sequence_setup;

    exec Assert.Raises 'dbo.create_sequence_invalid_name_internal', 50000;

    exec dbo.create_sequence_teardown;
end
go

-- 21. Missing schema -> error 50000.
create or alter procedure dbo.create_sequence_missing_schema_internal
as
begin
    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_no_schema.__sstr_seq_basic"
    }';
end
go

create or alter procedure sstr.create_sequence_should_error_for_missing_schema
as
begin
    exec dbo.create_sequence_setup;

    exec Assert.Raises 'dbo.create_sequence_missing_schema_internal', 50000;

    exec dbo.create_sequence_teardown;
end
go

-- 22. Cross-database name -> error 50000.
create or alter procedure dbo.create_sequence_cross_database_internal
as
begin
    exec $(SchemaName).create_sequence @spec = N'{
        "name": "tempdb.dbo.__sstr_seq_basic"
    }';
end
go

create or alter procedure sstr.create_sequence_should_error_for_cross_database_name
as
begin
    exec dbo.create_sequence_setup;

    exec Assert.Raises 'dbo.create_sequence_cross_database_internal', 50000;

    exec dbo.create_sequence_teardown;
end
go

-- 23. Temp name -> error 50000.
create or alter procedure dbo.create_sequence_temp_name_internal
as
begin
    exec $(SchemaName).create_sequence @spec = N'{ "name": "#__sstr_seq_basic" }';
end
go

create or alter procedure sstr.create_sequence_should_error_for_temp_name
as
begin
    exec dbo.create_sequence_setup;

    exec Assert.Raises 'dbo.create_sequence_temp_name_internal', 50000;

    exec dbo.create_sequence_teardown;
end
go

-- 24. Non-integer value -> error 50000.
create or alter procedure dbo.create_sequence_non_integer_internal
as
begin
    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "start": 1.5
    }';
end
go

create or alter procedure sstr.create_sequence_should_error_for_non_integer_value
as
begin
    exec dbo.create_sequence_setup;

    exec Assert.Raises 'dbo.create_sequence_non_integer_internal', 50000;

    exec dbo.create_sequence_teardown;
end
go

-- 25. Zero increment -> error 50000.
create or alter procedure dbo.create_sequence_zero_increment_internal
as
begin
    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "increment": 0
    }';
end
go

create or alter procedure sstr.create_sequence_should_error_for_zero_increment
as
begin
    exec dbo.create_sequence_setup;

    exec Assert.Raises 'dbo.create_sequence_zero_increment_internal', 50000;

    exec dbo.create_sequence_teardown;
end
go

-- 26. min > max -> error 50000.
create or alter procedure dbo.create_sequence_min_gt_max_internal
as
begin
    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "min": 10,
        "max": 5
    }';
end
go

create or alter procedure sstr.create_sequence_should_error_for_min_greater_than_max
as
begin
    exec dbo.create_sequence_setup;

    exec Assert.Raises 'dbo.create_sequence_min_gt_max_internal', 50000;

    exec dbo.create_sequence_teardown;
end
go

-- 27. start outside min/max -> error 50000.
create or alter procedure dbo.create_sequence_start_outside_range_internal
as
begin
    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "start": 100,
        "max": 5
    }';
end
go

create or alter procedure sstr.create_sequence_should_error_for_start_outside_range
as
begin
    exec dbo.create_sequence_setup;

    exec Assert.Raises 'dbo.create_sequence_start_outside_range_internal', 50000;

    exec dbo.create_sequence_teardown;
end
go

-- 28. A value outside the type range -> error 50000.
create or alter procedure dbo.create_sequence_value_outside_type_range_internal
as
begin
    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "tinyint",
        "min": 300
    }';
end
go

create or alter procedure sstr.create_sequence_should_error_for_value_outside_type_range
as
begin
    exec dbo.create_sequence_setup;

    exec Assert.Raises 'dbo.create_sequence_value_outside_type_range_internal', 50000;

    exec dbo.create_sequence_teardown;
end
go

-- 29. cache_size without cache -> error 50000.
create or alter procedure dbo.create_sequence_cache_size_without_cache_internal
as
begin
    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "cache": false,
        "cache_size": 5
    }';
end
go

create or alter procedure sstr.create_sequence_should_error_for_cache_size_without_cache
as
begin
    exec dbo.create_sequence_setup;

    exec Assert.Raises 'dbo.create_sequence_cache_size_without_cache_internal', 50000;

    declare @count int =
        (select count(*) from sys.sequences
         where object_id = object_id(N'dbo.__sstr_seq_basic', N'SO'));
    exec Assert.Equals @count, 0;

    exec dbo.create_sequence_teardown;
end
go

-- 30. Unsupported type -> error 50002.
create or alter procedure dbo.create_sequence_invalid_type_internal
as
begin
    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "varchar(10)"
    }';
end
go

create or alter procedure sstr.create_sequence_should_error_for_invalid_type
as
begin
    exec dbo.create_sequence_setup;

    exec Assert.Raises 'dbo.create_sequence_invalid_type_internal', 50002;

    exec dbo.create_sequence_teardown;
end
go

-- 31. Unknown type -> error 50002.
create or alter procedure dbo.create_sequence_unknown_type_internal
as
begin
    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "not_a_type"
    }';
end
go

create or alter procedure sstr.create_sequence_should_error_for_unknown_type
as
begin
    exec dbo.create_sequence_setup;

    exec Assert.Raises 'dbo.create_sequence_unknown_type_internal', 50002;

    exec dbo.create_sequence_teardown;
end
go

-- 32. Another object already uses the name -> error 50010.
create or alter procedure dbo.create_sequence_name_collision_internal
as
begin
    exec $(SchemaName).create_sequence @spec = N'{ "name": "__sstr_seq_tbl" }';
end
go

create or alter procedure sstr.create_sequence_should_error_for_name_collision
as
begin
    exec dbo.create_sequence_setup;

    create table dbo.__sstr_seq_tbl
    (
        Id int not null
    );

    exec Assert.Raises 'dbo.create_sequence_name_collision_internal', 50010;

    declare @count int =
        (select count(*) from sys.sequences
         where object_id = object_id(N'dbo.__sstr_seq_tbl', N'SO'));
    exec Assert.Equals @count, 0;

    exec dbo.create_sequence_teardown;
end
go

-- 33. A current value outside the new min/max range is reset.
create or alter procedure sstr.create_sequence_should_reset_current_outside_range
as
begin
    exec dbo.create_sequence_setup;

    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "int",
        "start": 1,
        "increment": 5,
        "min": 1,
        "max": 100,
        "cache": false
    }';

    declare @first bigint;
    select @first = next value for dbo.__sstr_seq_basic;
    exec Assert.Equals @first, 1;

    declare @second bigint;
    select @second = next value for dbo.__sstr_seq_basic;
    exec Assert.Equals @second, 6;

    declare @third bigint;
    select @third = next value for dbo.__sstr_seq_basic;
    exec Assert.Equals @third, 11;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "int",
        "start": 1,
        "increment": 5,
        "min": 1,
        "max": 10,
        "cache": false
    }';

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'ALTERED';
    drop table #r;

    -- The last obligated value was 11, above the new maximum of 10:
    -- restart at the start value.
    declare @current_value decimal(38, 0) =
        (select current_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @current_value, 1;

    declare @next bigint;
    select @next = next value for dbo.__sstr_seq_basic;
    exec Assert.Equals @next, 1;

    exec dbo.create_sequence_teardown;
end
go

-- 34. Supports decimal(p, 0).
create or alter procedure sstr.create_sequence_should_support_decimal_scale_zero
as
begin
    exec dbo.create_sequence_setup;

    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "decimal(5,0)"
    }';

    declare @type_name sysname =
        (select type_name from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @type_name, N'decimal';

    declare @precision tinyint =
        (select [precision] from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @precision, 5;

    declare @maximum_value decimal(38, 0) =
        (select maximum_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @maximum_value, 99999;

    exec dbo.create_sequence_teardown;
end
go

-- 35. Uses the smallint type bounds when min/max are omitted.
create or alter procedure sstr.create_sequence_should_use_smallint_bounds
as
begin
    exec dbo.create_sequence_setup;

    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "smallint"
    }';

    declare @type_name sysname =
        (select type_name from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @type_name, N'smallint';

    declare @start_value decimal(38, 0) =
        (select start_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @start_value, -32768;

    declare @minimum_value decimal(38, 0) =
        (select minimum_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @minimum_value, -32768;

    declare @maximum_value decimal(38, 0) =
        (select maximum_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @maximum_value, 32767;

    exec dbo.create_sequence_teardown;
end
go

-- 36. A decimal type with a non-zero scale -> error 50002.
create or alter procedure dbo.create_sequence_nonzero_scale_internal
as
begin
    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "decimal(5,2)"
    }';
end
go

create or alter procedure sstr.create_sequence_should_error_for_nonzero_scale
as
begin
    exec dbo.create_sequence_setup;

    exec Assert.Raises 'dbo.create_sequence_nonzero_scale_internal', 50002;

    exec dbo.create_sequence_teardown;
end
go

-- 37. An increment larger than the min/max span -> error 50000.
create or alter procedure dbo.create_sequence_increment_larger_than_span_internal
as
begin
    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "int",
        "min": 1,
        "max": 10,
        "increment": 20
    }';
end
go

create or alter procedure sstr.create_sequence_should_error_for_increment_larger_than_span
as
begin
    exec dbo.create_sequence_setup;

    exec Assert.Raises 'dbo.create_sequence_increment_larger_than_span_internal', 50000;

    exec dbo.create_sequence_teardown;
end
go

-- 38. Supports decimal(38, 0) with its full, very wide default range.
create or alter procedure sstr.create_sequence_should_support_decimal_38
as
begin
    exec dbo.create_sequence_setup;

    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "type": "decimal(38,0)"
    }';

    declare @type_name sysname =
        (select type_name from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @type_name, N'decimal';

    declare @precision tinyint =
        (select [precision] from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @precision, 38;

    declare @type_max decimal(38, 0) = cast(replicate('9', 38) as decimal(38, 0));
    declare @type_min decimal(38, 0) = -@type_max;

    declare @start_value decimal(38, 0) =
        (select start_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @start_value, @type_min;

    declare @maximum_value decimal(38, 0) =
        (select maximum_value from $(SchemaName).sequence_info(N'dbo.__sstr_seq_basic'));
    exec Assert.Equals @maximum_value, @type_max;

    exec dbo.create_sequence_teardown;
end
go

-- 39. The old property names are rejected with a rename hint.
create or alter procedure dbo.create_sequence_legacy_property_internal
as
begin
    exec $(SchemaName).create_sequence @spec = N'{
        "name": "__sstr_seq_basic",
        "start_with": 1,
        "increment_by": 1,
        "min_value": 1,
        "max_value": 10
    }';
end
go

create or alter procedure sstr.create_sequence_should_error_for_legacy_property_name
as
begin
    exec dbo.create_sequence_setup;

    exec Assert.Raises 'dbo.create_sequence_legacy_property_internal', 50000;

    exec dbo.create_sequence_teardown;
end
go
