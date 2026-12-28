set ansi_nulls on;
set quoted_identifier on;
go
-- =============================================
-- Tests for $(SchemaName).record_insert
-- =============================================

create or alter proc sstr.record_insert_basic
as
begin
    set nocount on;

    if object_id(N'sstr.ri_basic_test', N'U') is not null
        drop table sstr.ri_basic_test;

    create table sstr.ri_basic_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Name] nvarchar(50) not null,
        [Price] int not null,
        [Active] bit not null
    );

    declare @result table
    (
        [status] varchar(20),
        [detail] nvarchar(2000),
        [identity] bigint
    );

    insert into @result
    exec $(SchemaName).record_insert @spec = N'{
        "table": "sstr.ri_basic_test",
        "data": {
            "name": "sample",
            "price": 120000,
            "active": true
        },
        "identity": "Id"
    }';

    declare @status varchar(20);
    declare @id bigint;
    select @status = [status], @id = [identity] from @result;

    exec Assert.Equals @status, 'INSERTED', 'status is INSERTED';
    exec Assert.Equals @id, 1, 'first identity is 1';

    declare @count int = (select count(*) from sstr.ri_basic_test);
    exec Assert.Equals @count, 1, 'one row inserted';

    declare @name nvarchar(50) = (select [Name] from sstr.ri_basic_test where [Id] = 1);
    exec Assert.Equals @name, N'sample', 'name stored';

    drop table sstr.ri_basic_test;
end
go

create or alter proc sstr.record_insert_no_identity_requested
as
begin
    set nocount on;

    if object_id(N'sstr.ri_noid_test', N'U') is not null
        drop table sstr.ri_noid_test;

    create table sstr.ri_noid_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Name] nvarchar(50) not null
    );

    declare @result table
    (
        [status] varchar(20),
        [detail] nvarchar(2000),
        [identity] bigint
    );

    insert into @result
    exec $(SchemaName).record_insert @spec = N'{
        "table": "sstr.ri_noid_test",
        "data": { "name": "x" }
    }';

    declare @status varchar(20);
    declare @id bigint;
    select @status = [status], @id = [identity] from @result;

    exec Assert.Equals @status, 'INSERTED', 'status is INSERTED';
    exec Assert.Equals @id, null, 'identity is null when not requested';

    drop table sstr.ri_noid_test;
end
go

create or alter proc sstr.record_insert_no_identity_table
as
begin
    set nocount on;

    if object_id(N'sstr.ri_plain_test', N'U') is not null
        drop table sstr.ri_plain_test;

    create table sstr.ri_plain_test
    (
        [Code] nvarchar(10) not null primary key,
        [Label] nvarchar(50) not null
    );

    declare @result table
    (
        [status] varchar(20),
        [detail] nvarchar(2000),
        [identity] bigint
    );

    insert into @result
    exec $(SchemaName).record_insert @spec = N'{
        "table": "sstr.ri_plain_test",
        "data": { "code": "A1", "label": "first" }
    }';

    declare @status varchar(20);
    declare @id bigint;
    select @status = [status], @id = [identity] from @result;

    exec Assert.Equals @status, 'INSERTED', 'status is INSERTED';
    exec Assert.Equals @id, null, 'identity is null on non-identity table';

    drop table sstr.ri_plain_test;
end
go

create or alter proc sstr.record_insert_all_types
as
begin
    set nocount on;

    if object_id(N'sstr.ri_types_test', N'U') is not null
        drop table sstr.ri_types_test;

    create table sstr.ri_types_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Name] nvarchar(50) null,
        [Price] int not null,
        [Active] bit not null,
        [Note] nvarchar(50) null
    );

    declare @result table
    (
        [status] varchar(20),
        [detail] nvarchar(2000),
        [identity] bigint
    );

    insert into @result
    exec $(SchemaName).record_insert @spec = N'{
        "table": "sstr.ri_types_test",
        "data": {
            "name": "o''reilly",
            "price": 120,
            "active": false,
            "note": null
        },
        "identity": "Id"
    }';

    declare @status varchar(20);
    select @status = [status] from @result;
    exec Assert.Equals @status, 'INSERTED', 'status is INSERTED';

    declare @name nvarchar(50) = (select [Name] from sstr.ri_types_test where [Id] = 1);
    declare @active bit = (select [Active] from sstr.ri_types_test where [Id] = 1);
    declare @note nvarchar(50) = (select [Note] from sstr.ri_types_test where [Id] = 1);

    exec Assert.Equals @name, N'o''reilly', 'string with quote preserved';
    exec Assert.Equals @active, 0, 'boolean false stored as 0';
    exec Assert.Equals @note, null, 'json null stored as SQL NULL';

    drop table sstr.ri_types_test;
end
go

create or alter proc sstr.record_insert_dry_run
as
begin
    set nocount on;

    if object_id(N'sstr.ri_dry_test', N'U') is not null
        drop table sstr.ri_dry_test;

    create table sstr.ri_dry_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Name] nvarchar(50) not null
    );

    declare @result table
    (
        [status] varchar(20),
        [detail] nvarchar(2000),
        [identity] bigint
    );

    insert into @result
    exec $(SchemaName).record_insert @spec = N'{
        "table": "sstr.ri_dry_test",
        "data": { "name": "x" },
        "identity": "Id",
        "dryRun": true
    }';

    declare @status varchar(20);
    declare @detail nvarchar(2000);
    declare @id bigint;
    select @status = [status], @detail = [detail], @id = [identity] from @result;

    exec Assert.Equals @status, 'DRY RUN', 'status is DRY RUN';
    exec Assert.Equals @id, null, 'identity is null on dry run';
    -- detail should contain the generated INSERT statement
    declare @has_insert bit = case when @detail like N'%insert into%' then 1 else 0 end;
    exec Assert.Equals @has_insert, 1, 'detail contains generated SQL';

    declare @count int = (select count(*) from sstr.ri_dry_test);
    exec Assert.Equals @count, 0, 'no row inserted on dry run';

    drop table sstr.ri_dry_test;
end
go

create or alter proc sstr.record_insert_empty_spec
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_insert @spec = N'';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50004, 'empty spec rejected';
end
go

create or alter proc sstr.record_insert_null_spec
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_insert @spec = null;
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50004, 'null spec rejected';
end
go

create or alter proc sstr.record_insert_invalid_json
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_insert @spec = N'{ not json';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000, 'invalid json rejected';
end
go

create or alter proc sstr.record_insert_array_spec
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_insert @spec = N'[ { "table": "x" } ]';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000, 'array root rejected';
end
go

create or alter proc sstr.record_insert_missing_table
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_insert @spec = N'{
            "data": { "name": "x" }
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50004, 'missing table rejected';
end
go

create or alter proc sstr.record_insert_missing_data
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_insert @spec = N'{
            "table": "sstr.ri_basic_test"
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50004, 'missing data rejected';
end
go

create or alter proc sstr.record_insert_data_not_object
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_insert @spec = N'{
            "table": "sstr.ri_basic_test",
            "data": 42
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50004, 'scalar data rejected';
end
go

create or alter proc sstr.record_insert_data_empty
as
begin
    set nocount on;

    if object_id(N'sstr.ri_emptydata_test', N'U') is not null
        drop table sstr.ri_emptydata_test;
    create table sstr.ri_emptydata_test ([Id] int not null);

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_insert @spec = N'{
            "table": "sstr.ri_emptydata_test",
            "data": {}
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50004, 'empty data rejected';

    drop table sstr.ri_emptydata_test;
end
go

create or alter proc sstr.record_insert_unknown_property
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_insert @spec = N'{
            "table": "sstr.ri_plain_test",
            "data": { "code": "A1", "label": "x" },
            "bogus": true
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50004, 'unknown property rejected';
end
go

create or alter proc sstr.record_insert_table_not_found
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_insert @spec = N'{
            "table": "sstr.no_such_ri_table",
            "data": { "name": "x" }
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50004, 'missing table rejected';
end
go

create or alter proc sstr.record_insert_identity_invalid
as
begin
    set nocount on;

    if object_id(N'sstr.ri_badid_test', N'U') is not null
        drop table sstr.ri_badid_test;

    create table sstr.ri_badid_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Name] nvarchar(50) not null
    );

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_insert @spec = N'{
            "table": "sstr.ri_badid_test",
            "data": { "name": "x" },
            "identity": "Name"
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50004, 'non-identity column rejected as identity';

    drop table sstr.ri_badid_test;
end
go

create or alter proc sstr.record_insert_identity_not_string
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_insert @spec = N'{
            "table": "sstr.ri_basic_test",
            "data": { "name": "x", "price": 1, "active": true },
            "identity": 1
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50004, 'non-string identity rejected';
end
go

create or alter proc sstr.record_insert_data_value_not_primitive
as
begin
    set nocount on;

    if object_id(N'sstr.ri_objval_test', N'U') is not null
        drop table sstr.ri_objval_test;
    create table sstr.ri_objval_test ([Id] int not null);

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_insert @spec = N'{
            "table": "sstr.ri_objval_test",
            "data": { "id": { "nested": 1 } }
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50004, 'nested object value rejected';

    drop table sstr.ri_objval_test;
end
go

create or alter proc sstr.record_insert_constraint_violation
as
begin
    set nocount on;

    if object_id(N'sstr.ri_dup_test', N'U') is not null
        drop table sstr.ri_dup_test;

    create table sstr.ri_dup_test
    (
        [Code] nvarchar(10) not null primary key
    );
    insert into sstr.ri_dup_test ([Code]) values (N'A1');

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_insert @spec = N'{
            "table": "sstr.ri_dup_test",
            "data": { "code": "A1" }
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50005, 'constraint violation surfaces as 50005';

    drop table sstr.ri_dup_test;
end
go

create or alter proc sstr.record_insert_identity_advances
as
begin
    set nocount on;

    if object_id(N'sstr.ri_adv_test', N'U') is not null
        drop table sstr.ri_adv_test;

    create table sstr.ri_adv_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Name] nvarchar(50) not null
    );

    declare @result table
    (
        [status] varchar(20),
        [detail] nvarchar(2000),
        [identity] bigint
    );

    insert into @result
    exec $(SchemaName).record_insert @spec = N'{
        "table": "sstr.ri_adv_test",
        "data": { "name": "one" },
        "identity": "Id"
    }';

    declare @id1 bigint = (select [identity] from @result);

    delete from @result;

    insert into @result
    exec $(SchemaName).record_insert @spec = N'{
        "table": "sstr.ri_adv_test",
        "data": { "name": "two" },
        "identity": "Id"
    }';

    declare @id2 bigint = (select [identity] from @result);

    exec Assert.Equals @id1, 1, 'first id is 1';
    exec Assert.Equals @id2, 2, 'second id is 2';

    drop table sstr.ri_adv_test;
end
go

create or alter proc sstr.record_insert_injection_in_column
as
begin
    set nocount on;

    if object_id(N'sstr.ri_inj_test', N'U') is not null
        drop table sstr.ri_inj_test;
    create table sstr.ri_inj_test ([Id] int identity(1, 1) not null primary key, [Name] nvarchar(50) not null);

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_insert @spec = N'{
            "table": "sstr.ri_inj_test",
            "data": { "name; drop table sstr.ri_inj_test; --": "x" }
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    -- identifier validation rejects the bogus column name
    exec Assert.Equals @error, 50001, 'injection in column name rejected';

    declare @still_exists bit = $(SchemaName).table_exists(N'sstr.ri_inj_test');
    exec Assert.Equals @still_exists, 1, 'table not dropped by injection';

    drop table sstr.ri_inj_test;
end
go

create or alter proc sstr.record_insert_injection_in_value
as
begin
    set nocount on;

    if object_id(N'sstr.ri_injval_test', N'U') is not null
        drop table sstr.ri_injval_test;
    create table sstr.ri_injval_test ([Id] int identity(1, 1) not null primary key, [Name] nvarchar(200) not null);

    declare @result table
    (
        [status] varchar(20),
        [detail] nvarchar(2000),
        [identity] bigint
    );

    insert into @result
    exec $(SchemaName).record_insert @spec = N'{
        "table": "sstr.ri_injval_test",
        "data": { "name": "x''; drop table sstr.ri_injval_test; --" },
        "identity": "Id"
    }';

    declare @status varchar(20) = (select [status] from @result);
    exec Assert.Equals @status, 'INSERTED', 'value with injection payload inserted as literal';

    declare @still_exists bit = $(SchemaName).table_exists(N'sstr.ri_injval_test');
    exec Assert.Equals @still_exists, 1, 'table not dropped by value injection';

    declare @stored nvarchar(200) = (select [Name] from sstr.ri_injval_test where [Id] = 1);
    exec Assert.Equals @stored, N'x''; drop table sstr.ri_injval_test; --', 'payload stored verbatim';

    drop table sstr.ri_injval_test;
end
go

create or alter proc sstr.record_insert_temp_table
as
begin
    set nocount on;

    if object_id(N'tempdb..#ri_temp_test') is not null
        drop table #ri_temp_test;

    create table #ri_temp_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Name] nvarchar(50) not null
    );

    declare @result table
    (
        [status] varchar(20),
        [detail] nvarchar(2000),
        [identity] bigint
    );

    insert into @result
    exec $(SchemaName).record_insert @spec = N'{
        "table": "#ri_temp_test",
        "data": { "name": "t1" },
        "identity": "Id"
    }';

    declare @status varchar(20);
    declare @id bigint;
    select @status = [status], @id = [identity] from @result;

    exec Assert.Equals @status, 'INSERTED', 'temp table insert succeeded';
    exec Assert.Equals @id, 1, 'temp table identity is 1';

    drop table #ri_temp_test;
end
go

create or alter proc sstr.record_insert_onerror_return
as
begin
    set nocount on;

    if object_id(N'sstr.ri_onerr_test', N'U') is not null
        drop table sstr.ri_onerr_test;

    create table sstr.ri_onerr_test
    (
        [Code] nvarchar(10) not null primary key
    );
    insert into sstr.ri_onerr_test ([Code]) values (N'A1');

    declare @result table
    (
        [status] varchar(20),
        [detail] nvarchar(2000),
        [identity] bigint
    );

    insert into @result
    exec $(SchemaName).record_insert @spec = N'{
        "table": "sstr.ri_onerr_test",
        "data": { "code": "A1" },
        "onError": "return"
    }';

    declare @status varchar(20);
    declare @detail nvarchar(2000);
    declare @id bigint;
    select @status = [status], @detail = [detail], @id = [identity] from @result;

    exec Assert.Equals @status, 'ERROR', 'status is ERROR';
    exec Assert.Equals @id, null, 'identity is null on error';
    declare @has_prefix bit = case when @detail like N'error %:%' then 1 else 0 end;
    exec Assert.Equals @has_prefix, 1, 'detail carries error number and message';

    drop table sstr.ri_onerr_test;
end
go

create or alter proc sstr.record_insert_onerror_invalid
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_insert @spec = N'{
            "table": "sstr.ri_basic_test",
            "data": { "name": "x", "price": 1, "active": true },
            "onError": "explode"
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50004, 'invalid onError value rejected';
end
go

create or alter proc sstr.record_insert_result_table
as
begin
    set nocount on;

    if object_id(N'sstr.ri_rt_test', N'U') is not null
        drop table sstr.ri_rt_test;

    create table sstr.ri_rt_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Name] nvarchar(50) not null
    );

    if object_id(N'tempdb..#ri_rt_results') is not null
        drop table #ri_rt_results;

    create table #ri_rt_results
    (
        [status]   varchar(20),
        [detail]   nvarchar(2000),
        [identity] bigint
    );

    exec $(SchemaName).record_insert @spec = N'{
        "table": "sstr.ri_rt_test",
        "data": { "name": "x" },
        "identity": "Id",
        "resultTable": "#ri_rt_results"
    }';

    declare @count int = (select count(*) from #ri_rt_results);
    exec Assert.Equals @count, 1, 'one row written to resultTable';

    declare @status varchar(20) = (select [status] from #ri_rt_results);
    exec Assert.Equals @status, 'INSERTED', 'status is INSERTED';

    declare @id bigint = (select [identity] from #ri_rt_results);
    exec Assert.Equals @id, 1, 'identity captured in resultTable';

    -- Row is actually in the target table.
    declare @row_count int = (select count(*) from sstr.ri_rt_test where [Id] = @id);
    exec Assert.Equals @row_count, 1, 'row exists in target table';

    drop table #ri_rt_results;
    drop table sstr.ri_rt_test;
end
go

create or alter proc sstr.record_insert_result_table_dry_run
as
begin
    set nocount on;

    if object_id(N'sstr.ri_rt_dry_test', N'U') is not null
        drop table sstr.ri_rt_dry_test;

    create table sstr.ri_rt_dry_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Name] nvarchar(50) not null
    );

    if object_id(N'tempdb..#ri_rt_dry_results') is not null
        drop table #ri_rt_dry_results;

    create table #ri_rt_dry_results
    (
        [status]   varchar(20),
        [detail]   nvarchar(2000),
        [identity] bigint
    );

    exec $(SchemaName).record_insert @spec = N'{
        "table": "sstr.ri_rt_dry_test",
        "data": { "name": "x" },
        "identity": "Id",
        "dryRun": true,
        "resultTable": "#ri_rt_dry_results"
    }';

    declare @count int = (select count(*) from #ri_rt_dry_results);
    exec Assert.Equals @count, 1, 'one DRY RUN row written to resultTable';

    declare @status varchar(20) = (select [status] from #ri_rt_dry_results);
    declare @detail nvarchar(2000) = (select [detail] from #ri_rt_dry_results);
    declare @id bigint = (select [identity] from #ri_rt_dry_results);

    exec Assert.Equals @status, 'DRY RUN', 'status is DRY RUN';
    exec Assert.Equals @id, null, 'identity is null on dry run';

    declare @has_insert bit = case when @detail like N'%insert into%' then 1 else 0 end;
    exec Assert.Equals @has_insert, 1, 'detail contains generated SQL';

    declare @table_count int = (select count(*) from sstr.ri_rt_dry_test);
    exec Assert.Equals @table_count, 0, 'no row inserted on dry run';

    drop table #ri_rt_dry_results;
    drop table sstr.ri_rt_dry_test;
end
go