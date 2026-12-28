set ansi_nulls on;
set quoted_identifier on;
go

create or alter proc sstr.record_bulk_insert_basic
as
begin
    set nocount on;

    if object_id(N'sstr.rbi_basic_test', N'U') is not null
        drop table sstr.rbi_basic_test;

    create table sstr.rbi_basic_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Name] nvarchar(50) not null,
        [Price] int not null
    );

    declare @result table ([status] varchar(20), [detail] nvarchar(2000), [identity] bigint);

    insert into @result
    exec $(SchemaName).record_bulk_insert @spec = N'{
        "table": "sstr.rbi_basic_test",
        "data": [
            { "name": "a", "price": 10 },
            { "name": "b", "price": 20 },
            { "name": "c", "price": 30 }
        ],
        "identity": "Id"
    }';

    declare @count int = (select count(*) from @result);
    exec Assert.Equals @count, 3, '3 result rows returned';

    declare @statuses int = (select count(*) from @result where [status] = 'INSERTED');
    exec Assert.Equals @statuses, 3, 'all rows INSERTED';

    declare @ids int = (select count(distinct [identity]) from @result);
    exec Assert.Equals @ids, 3, '3 distinct identities';

    declare @table_count int = (select count(*) from sstr.rbi_basic_test);
    exec Assert.Equals @table_count, 3, '3 rows in table';

    drop table sstr.rbi_basic_test;
end
go

create or alter proc sstr.record_bulk_insert_no_identity
as
begin
    set nocount on;

    if object_id(N'sstr.rbi_noid_test', N'U') is not null
        drop table sstr.rbi_noid_test;

    create table sstr.rbi_noid_test ([Code] nvarchar(10) not null primary key, [Label] nvarchar(50) not null);

    declare @result table ([status] varchar(20), [detail] nvarchar(2000), [identity] bigint);

    insert into @result
    exec $(SchemaName).record_bulk_insert @spec = N'{
        "table": "sstr.rbi_noid_test",
        "data": [
            { "code": "A1", "label": "first" },
            { "code": "A2", "label": "second" }
        ]
    }';

    declare @count int = (select count(*) from @result);
    exec Assert.Equals @count, 2, '2 result rows';

    declare @non_null int = (select count(*) from @result where [identity] is not null);
    exec Assert.Equals @non_null, 0, 'identity is null when not requested';

    drop table sstr.rbi_noid_test;
end
go

create or alter proc sstr.record_bulk_insert_dry_run
as
begin
    set nocount on;

    if object_id(N'sstr.rbi_dry_test', N'U') is not null
        drop table sstr.rbi_dry_test;

    create table sstr.rbi_dry_test ([Id] int identity(1, 1) not null primary key, [Name] nvarchar(50) not null);

    declare @result table ([status] varchar(20), [detail] nvarchar(2000), [identity] bigint);

    insert into @result
    exec $(SchemaName).record_bulk_insert @spec = N'{
        "table": "sstr.rbi_dry_test",
        "data": [ { "name": "a" }, { "name": "b" } ],
        "identity": "Id",
        "dryRun": true
    }';

    declare @count int = (select count(*) from @result);
    exec Assert.Equals @count, 2, '2 DRY RUN rows';

    declare @dry int = (select count(*) from @result where [status] = 'DRY RUN');
    exec Assert.Equals @dry, 2, 'all rows DRY RUN';

    declare @table_count int = (select count(*) from sstr.rbi_dry_test);
    exec Assert.Equals @table_count, 0, 'no rows inserted on dry run';

    declare @has_sql int = (select count(*) from @result where [detail] like N'%insert into%');
    exec Assert.Equals @has_sql, 2, 'each row carries generated SQL';

    drop table sstr.rbi_dry_test;
end
go

create or alter proc sstr.record_bulk_insert_transaction_rollback
as
begin
    set nocount on;

    if object_id(N'sstr.rbi_txn_test', N'U') is not null
        drop table sstr.rbi_txn_test;

    create table sstr.rbi_txn_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Code] nvarchar(10) not null unique
    );
    insert into sstr.rbi_txn_test ([Code]) values (N'DUP');

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_bulk_insert @spec = N'{
            "table": "sstr.rbi_txn_test",
            "data": [
                { "code": "NEW1" },
                { "code": "DUP" },
                { "code": "NEW2" }
            ]
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    -- Default transaction rolls back on second row failure.
    exec Assert.Equals @error, 50007, 'bulk insert failed and rolled back';

    declare @count int = (select count(*) from sstr.rbi_txn_test);
    exec Assert.Equals @count, 1, 'only original row remains after rollback';

    drop table sstr.rbi_txn_test;
end
go

create or alter proc sstr.record_bulk_insert_no_transaction
as
begin
    set nocount on;

    if object_id(N'sstr.rbi_notxn_test', N'U') is not null
        drop table sstr.rbi_notxn_test;

    create table sstr.rbi_notxn_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Code] nvarchar(10) not null unique
    );
    insert into sstr.rbi_notxn_test ([Code]) values (N'DUP');

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_bulk_insert @spec = N'{
            "table": "sstr.rbi_notxn_test",
            "data": [
                { "code": "NEW1" },
                { "code": "DUP" }
            ],
            "transaction": false
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50007, 'bulk insert failed without transaction';

    -- Without transaction, the first row survives.
    declare @count int = (select count(*) from sstr.rbi_notxn_test where [Code] = N'NEW1');
    exec Assert.Equals @count, 1, 'first row survives without transaction';

    drop table sstr.rbi_notxn_test;
end
go

create or alter proc sstr.record_bulk_insert_empty_spec
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_bulk_insert @spec = N'';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50006, 'empty spec rejected';
end
go

create or alter proc sstr.record_bulk_insert_data_not_array
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_bulk_insert @spec = N'{
            "table": "sstr.rbi_basic_test",
            "data": { "name": "a" }
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50006, 'object data rejected';
end
go

create or alter proc sstr.record_bulk_insert_data_empty_array
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_bulk_insert @spec = N'{
            "table": "sstr.rbi_basic_test",
            "data": []
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50006, 'empty data array rejected';
end
go

create or alter proc sstr.record_bulk_insert_unknown_property
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_bulk_insert @spec = N'{
            "table": "sstr.rbi_basic_test",
            "data": [ { "name": "a", "price": 1 } ],
            "bogus": true
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50006, 'unknown property rejected';
end
go

create or alter proc sstr.record_bulk_insert_invalid_transaction
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_bulk_insert @spec = N'{
            "table": "sstr.rbi_basic_test",
            "data": [ { "name": "a", "price": 1 } ],
            "transaction": "yes"
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50006, 'non-boolean transaction rejected';
end
go

create or alter proc sstr.record_bulk_insert_invalid_timeout
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_bulk_insert @spec = N'{
            "table": "sstr.rbi_basic_test",
            "data": [ { "name": "a", "price": 1 } ],
            "timeout": "fast"
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50006, 'non-numeric timeout rejected';
end
go

create or alter proc sstr.record_bulk_insert_temp_table
as
begin
    set nocount on;

    if object_id(N'tempdb..#rbi_temp_test') is not null
        drop table #rbi_temp_test;

    create table #rbi_temp_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Name] nvarchar(50) not null
    );

    declare @result table ([status] varchar(20), [detail] nvarchar(2000), [identity] bigint);

    insert into @result
    exec $(SchemaName).record_bulk_insert @spec = N'{
        "table": "#rbi_temp_test",
        "data": [ { "name": "t1" }, { "name": "t2" } ],
        "identity": "Id"
    }';

    declare @count int = (select count(*) from @result where [status] = 'INSERTED');
    exec Assert.Equals @count, 2, 'temp table bulk insert succeeded';

    drop table #rbi_temp_test;
end
go

create or alter proc sstr.record_bulk_insert_stops_on_error_row
as
begin
    set nocount on;

    if object_id(N'sstr.rbi_errrow_test', N'U') is not null
        drop table sstr.rbi_errrow_test;

    create table sstr.rbi_errrow_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Code] nvarchar(10) not null unique
    );

    -- Insert three items where the second violates the unique constraint.
    -- record_bulk_insert must stop at the second item and not attempt the third.
    declare @error int = 0;
    begin try
        exec $(SchemaName).record_bulk_insert @spec = N'{
            "table": "sstr.rbi_errrow_test",
            "data": [
                { "code": "A1" },
                { "code": "A1" },
                { "code": "A3" }
            ],
            "transaction": false
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50007, 'bulk insert raised 50007 on duplicate row';

    -- First row inserted; second failed; third was never attempted.
    declare @a1 int = (select count(*) from sstr.rbi_errrow_test where [Code] = N'A1');
    declare @a3 int = (select count(*) from sstr.rbi_errrow_test where [Code] = N'A3');

    exec Assert.Equals @a1, 1, 'first row inserted';
    exec Assert.Equals @a3, 0, 'loop stopped before third row';

    drop table sstr.rbi_errrow_test;
end
go