set ansi_nulls on;
set quoted_identifier on;
go
-- =============================================
-- Tests for $(SchemaName).record_delete
-- =============================================

create or alter proc sstr.record_delete_basic
as
begin
    set nocount on;

    if object_id(N'sstr.rd_basic_test', N'U') is not null
        drop table sstr.rd_basic_test;

    create table sstr.rd_basic_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Price] int not null,
        [Active] bit not null
    );
    insert into sstr.rd_basic_test ([Price], [Active]) values
        (50, 1), (150, 0), (250, 1), (150, 1);

    declare @result table ([status] varchar(20), [detail] nvarchar(max), [deleted_rows] int);

    insert into @result
    exec $(SchemaName).record_delete @spec = N'{
        "table": "sstr.rd_basic_test",
        "predicate": { "price": { ">": 100 } }
    }';

    declare @status varchar(20) = (select [status] from @result);
    declare @deleted int = (select [deleted_rows] from @result);

    exec Assert.Equals @status, 'DELETED', 'status is DELETED';
    exec Assert.Equals @deleted, 3, 'three rows deleted (150, 250, 150)';

    declare @count int = (select count(*) from sstr.rd_basic_test);
    exec Assert.Equals @count, 1, 'only price=50 row remains';

    drop table sstr.rd_basic_test;
end
go

create or alter proc sstr.record_delete_zero_rows
as
begin
    set nocount on;

    if object_id(N'sstr.rd_zero_test', N'U') is not null
        drop table sstr.rd_zero_test;

    create table sstr.rd_zero_test ([Id] int identity(1, 1) not null primary key, [Price] int not null);
    insert into sstr.rd_zero_test ([Price]) values (50);

    declare @result table ([status] varchar(20), [detail] nvarchar(max), [deleted_rows] int);

    insert into @result
    exec $(SchemaName).record_delete @spec = N'{
        "table": "sstr.rd_zero_test",
        "predicate": { "price": { ">": 1000 } }
    }';

    declare @status varchar(20) = (select [status] from @result);
    declare @deleted int = (select [deleted_rows] from @result);

    exec Assert.Equals @status, 'DELETED', 'status is DELETED';
    exec Assert.Equals @deleted, 0, 'zero rows deleted';

    declare @count int = (select count(*) from sstr.rd_zero_test);
    exec Assert.Equals @count, 1, 'row survives';

    drop table sstr.rd_zero_test;
end
go

create or alter proc sstr.record_delete_multiple_conditions
as
begin
    set nocount on;

    if object_id(N'sstr.rd_multi_test', N'U') is not null
        drop table sstr.rd_multi_test;

    create table sstr.rd_multi_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Price] int not null,
        [Active] bit not null
    );
    insert into sstr.rd_multi_test ([Price], [Active]) values
        (50, 1), (150, 0), (250, 0), (150, 1);

    declare @result table ([status] varchar(20), [detail] nvarchar(max), [deleted_rows] int);

    -- Object predicate = AND-connected
    insert into @result
    exec $(SchemaName).record_delete @spec = N'{
        "table": "sstr.rd_multi_test",
        "predicate": { "price": { ">": 100 }, "active": false }
    }';

    declare @deleted int = (select [deleted_rows] from @result);
    exec Assert.Equals @deleted, 2, 'two rows match (150/0 and 250/0)';

    drop table sstr.rd_multi_test;
end
go

create or alter proc sstr.record_delete_logical_or
as
begin
    set nocount on;

    if object_id(N'sstr.rd_or_test', N'U') is not null
        drop table sstr.rd_or_test;

    create table sstr.rd_or_test ([Id] int identity(1, 1) not null primary key, [Price] int not null);
    insert into sstr.rd_or_test ([Price]) values (50), (150), (250);

    declare @result table ([status] varchar(20), [detail] nvarchar(max), [deleted_rows] int);

    insert into @result
    exec $(SchemaName).record_delete @spec = N'{
        "table": "sstr.rd_or_test",
        "predicate": [
            { "price": 50 },
            "or",
            { "price": 250 }
        ]
    }';

    declare @deleted int = (select [deleted_rows] from @result);
    exec Assert.Equals @deleted, 2, 'two rows match via OR';

    declare @remaining int = (select count(*) from sstr.rd_or_test);
    exec Assert.Equals @remaining, 1, 'one row remains';

    drop table sstr.rd_or_test;
end
go

create or alter proc sstr.record_delete_between_predicate
as
begin
    set nocount on;

    if object_id(N'sstr.rd_between_test', N'U') is not null
        drop table sstr.rd_between_test;

    create table sstr.rd_between_test ([Id] int identity(1, 1) not null primary key, [Price] int not null);
    insert into sstr.rd_between_test ([Price]) values (500), (1000), (1200), (1500), (2000);

    declare @result table ([status] varchar(20), [detail] nvarchar(max), [deleted_rows] int);

    insert into @result
    exec $(SchemaName).record_delete @spec = N'{
        "table": "sstr.rd_between_test",
        "predicate": { "price": { "between": [1000, 1500] } }
    }';

    declare @deleted int = (select [deleted_rows] from @result);
    exec Assert.Equals @deleted, 3, 'rows 1000, 1200, 1500 deleted';

    drop table sstr.rd_between_test;
end
go

create or alter proc sstr.record_delete_in_predicate
as
begin
    set nocount on;

    if object_id(N'sstr.rd_in_test', N'U') is not null
        drop table sstr.rd_in_test;

    create table sstr.rd_in_test ([Id] int identity(1, 1) not null primary key, [Code] nvarchar(10) not null);
    insert into sstr.rd_in_test ([Code]) values (N'A'), (N'B'), (N'C'), (N'D');

    declare @result table ([status] varchar(20), [detail] nvarchar(max), [deleted_rows] int);

    insert into @result
    exec $(SchemaName).record_delete @spec = N'{
        "table": "sstr.rd_in_test",
        "predicate": { "code": { "in": ["A", "C"] } }
    }';

    declare @deleted int = (select [deleted_rows] from @result);
    exec Assert.Equals @deleted, 2, 'two rows deleted';

    declare @remaining int = (select count(*) from sstr.rd_in_test);
    exec Assert.Equals @remaining, 2, 'two rows remain';

    drop table sstr.rd_in_test;
end
go

create or alter proc sstr.record_delete_dry_run
as
begin
    set nocount on;

    if object_id(N'sstr.rd_dry_test', N'U') is not null
        drop table sstr.rd_dry_test;

    create table sstr.rd_dry_test ([Id] int identity(1, 1) not null primary key, [Price] int not null);
    insert into sstr.rd_dry_test ([Price]) values (50), (150);

    declare @result table ([status] varchar(20), [detail] nvarchar(max), [deleted_rows] int);

    insert into @result
    exec $(SchemaName).record_delete @spec = N'{
        "table": "sstr.rd_dry_test",
        "predicate": { "price": { ">": 100 } },
        "dryRun": true
    }';

    declare @status varchar(20) = (select [status] from @result);
    declare @detail nvarchar(max) = (select [detail] from @result);
    declare @deleted int = (select [deleted_rows] from @result);

    exec Assert.Equals @status, 'DRY RUN', 'status is DRY RUN';
    exec Assert.Equals @deleted, null, 'deleted_rows is null on dry run';

    declare @has_delete bit = case when @detail like N'%delete from%' then 1 else 0 end;
    exec Assert.Equals @has_delete, 1, 'detail contains generated DELETE';

    declare @count int = (select count(*) from sstr.rd_dry_test);
    exec Assert.Equals @count, 2, 'no rows deleted on dry run';

    drop table sstr.rd_dry_test;
end
go

create or alter proc sstr.record_delete_result_table
as
begin
    set nocount on;

    if object_id(N'sstr.rd_rt_test', N'U') is not null
        drop table sstr.rd_rt_test;

    create table sstr.rd_rt_test ([Id] int identity(1, 1) not null primary key, [Price] int not null);
    insert into sstr.rd_rt_test ([Price]) values (50), (150), (250);

    if object_id(N'tempdb..#rd_results') is not null
        drop table #rd_results;

    create table #rd_results
    (
        [status] varchar(20),
        [detail] nvarchar(max),
        [deleted_rows] int
    );

    exec $(SchemaName).record_delete @spec = N'{
        "table": "sstr.rd_rt_test",
        "predicate": { "price": { ">": 100 } },
        "resultTable": "#rd_results"
    }';

    declare @count int = (select count(*) from #rd_results);
    exec Assert.Equals @count, 1, 'one row written to resultTable';

    declare @status varchar(20) = (select [status] from #rd_results);
    exec Assert.Equals @status, 'DELETED', 'status in resultTable';

    declare @deleted int = (select [deleted_rows] from #rd_results);
    exec Assert.Equals @deleted, 2, 'two rows reported in resultTable';

    drop table #rd_results;
    drop table sstr.rd_rt_test;
end
go

create or alter proc sstr.record_delete_result_table_dry_run
as
begin
    set nocount on;

    if object_id(N'sstr.rd_rt_dry_test', N'U') is not null
        drop table sstr.rd_rt_dry_test;

    create table sstr.rd_rt_dry_test ([Id] int identity(1, 1) not null primary key, [Price] int not null);
    insert into sstr.rd_rt_dry_test ([Price]) values (50);

    if object_id(N'tempdb..#rd_dry_results') is not null
        drop table #rd_dry_results;

    create table #rd_dry_results
    (
        [status] varchar(20),
        [detail] nvarchar(max),
        [deleted_rows] int
    );

    exec $(SchemaName).record_delete @spec = N'{
        "table": "sstr.rd_rt_dry_test",
        "predicate": { "price": { ">": 100 } },
        "dryRun": true,
        "resultTable": "#rd_dry_results"
    }';

    declare @status varchar(20) = (select [status] from #rd_dry_results);
    declare @deleted int = (select [deleted_rows] from #rd_dry_results);

    exec Assert.Equals @status, 'DRY RUN', 'status is DRY RUN';
    exec Assert.Equals @deleted, null, 'deleted_rows is null';

    drop table #rd_dry_results;
    drop table sstr.rd_rt_dry_test;
end
go

create or alter proc sstr.record_delete_empty_spec
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_delete @spec = N'';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50008, 'empty spec rejected';
end
go

create or alter proc sstr.record_delete_null_spec
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_delete @spec = null;
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50008, 'null spec rejected';
end
go

create or alter proc sstr.record_delete_invalid_json
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_delete @spec = N'{ not json';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000, 'invalid json rejected';
end
go

create or alter proc sstr.record_delete_array_spec
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_delete @spec = N'[ { "table": "x" } ]';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000, 'array root rejected';
end
go

create or alter proc sstr.record_delete_missing_table
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_delete @spec = N'{
            "predicate": { "id": 1 }
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50008, 'missing table rejected';
end
go

create or alter proc sstr.record_delete_missing_predicate
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_delete @spec = N'{
            "table": "sstr.rd_basic_test"
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50008, 'missing predicate rejected';
end
go

create or alter proc sstr.record_delete_predicate_not_object
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_delete @spec = N'{
            "table": "sstr.rd_basic_test",
            "predicate": 42
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50008, 'scalar predicate rejected';
end
go

create or alter proc sstr.record_delete_unknown_property
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_delete @spec = N'{
            "table": "sstr.rd_basic_test",
            "predicate": { "price": 1 },
            "bogus": true
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50008, 'unknown property rejected';
end
go

create or alter proc sstr.record_delete_table_not_found
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_delete @spec = N'{
            "table": "sstr.no_such_rd_table",
            "predicate": { "id": 1 }
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50008, 'missing table rejected';
end
go

create or alter proc sstr.record_delete_empty_predicate
as
begin
    set nocount on;

    if object_id(N'sstr.rd_ep_test', N'U') is not null
        drop table sstr.rd_ep_test;
    create table sstr.rd_ep_test ([Id] int not null);

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_delete @spec = N'{
            "table": "sstr.rd_ep_test",
            "predicate": {}
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50002, 'empty predicate object rejected';

    drop table sstr.rd_ep_test;
end
go

create or alter proc sstr.record_delete_invalid_onerror
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_delete @spec = N'{
            "table": "sstr.rd_basic_test",
            "predicate": { "price": 1 },
            "onError": "explode"
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50008, 'invalid onError value rejected';
end
go

create or alter proc sstr.record_delete_constraint_violation_throw
as
begin
    set nocount on;

    if object_id(N'sstr.rd_fk_child_test', N'U') is not null
        drop table sstr.rd_fk_child_test;
    if object_id(N'sstr.rd_fk_parent_test', N'U') is not null
        drop table sstr.rd_fk_parent_test;

    create table sstr.rd_fk_parent_test ([Id] int not null primary key);
    create table sstr.rd_fk_child_test
    (
        [Id] int not null,
        [ParentId] int null,
        constraint [FK_rd_test] foreign key ([ParentId]) references sstr.rd_fk_parent_test([Id])
    );

    insert into sstr.rd_fk_parent_test ([Id]) values (1);
    insert into sstr.rd_fk_child_test ([Id], [ParentId]) values (1, 1);

    declare @error int = 0;
    begin try
        -- FK prevents deleting the parent row while child exists.
        exec $(SchemaName).record_delete @spec = N'{
            "table": "sstr.rd_fk_parent_test",
            "predicate": { "id": 1 }
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50009, 'FK violation surfaces as 50009';

    declare @parent_exists int = (select count(*) from sstr.rd_fk_parent_test where [Id] = 1);
    exec Assert.Equals @parent_exists, 1, 'parent row still exists';

    drop table sstr.rd_fk_child_test;
    drop table sstr.rd_fk_parent_test;
end
go

create or alter proc sstr.record_delete_constraint_violation_return
as
begin
    set nocount on;

    if object_id(N'sstr.rd_fk2_child_test', N'U') is not null
        drop table sstr.rd_fk2_child_test;
    if object_id(N'sstr.rd_fk2_parent_test', N'U') is not null
        drop table sstr.rd_fk2_parent_test;

    create table sstr.rd_fk2_parent_test ([Id] int not null primary key);
    create table sstr.rd_fk2_child_test
    (
        [Id] int not null,
        [ParentId] int null,
        constraint [FK_rd2_test] foreign key ([ParentId]) references sstr.rd_fk2_parent_test([Id])
    );

    insert into sstr.rd_fk2_parent_test ([Id]) values (1);
    insert into sstr.rd_fk2_child_test ([Id], [ParentId]) values (1, 1);

    declare @result table ([status] varchar(20), [detail] nvarchar(max), [deleted_rows] int);

    insert into @result
    exec $(SchemaName).record_delete @spec = N'{
        "table": "sstr.rd_fk2_parent_test",
        "predicate": { "id": 1 },
        "onError": "return"
    }';

    declare @status varchar(20) = (select [status] from @result);
    declare @detail nvarchar(max) = (select [detail] from @result);
    declare @deleted int = (select [deleted_rows] from @result);

    exec Assert.Equals @status, 'ERROR', 'status is ERROR';
    exec Assert.Equals @deleted, null, 'deleted_rows is null on error';

    declare @has_prefix bit = case when @detail like N'error %:%' then 1 else 0 end;
    exec Assert.Equals @has_prefix, 1, 'detail carries error number and message';

    drop table sstr.rd_fk2_child_test;
    drop table sstr.rd_fk2_parent_test;
end
go

create or alter proc sstr.record_delete_injection_in_predicate
as
begin
    set nocount on;

    if object_id(N'sstr.rd_inj_test', N'U') is not null
        drop table sstr.rd_inj_test;
    create table sstr.rd_inj_test ([Id] int not null);
    insert into sstr.rd_inj_test ([Id]) values (1);

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_delete @spec = N'{
            "table": "sstr.rd_inj_test",
            "predicate": { "id; drop table sstr.rd_inj_test; --": 1 }
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50001, 'injection in predicate rejected';

    declare @still_exists int = (select count(*) from sstr.rd_inj_test);
    exec Assert.Equals @still_exists, 1, 'table not dropped';

    drop table sstr.rd_inj_test;
end
go

create or alter proc sstr.record_delete_temp_table
as
begin
    set nocount on;

    if object_id(N'tempdb..#rd_temp_test') is not null
        drop table #rd_temp_test;

    create table #rd_temp_test ([Id] int not null, [Price] int not null);
    insert into #rd_temp_test ([Id], [Price]) values (1, 50), (2, 150);

    declare @result table ([status] varchar(20), [detail] nvarchar(max), [deleted_rows] int);

    insert into @result
    exec $(SchemaName).record_delete @spec = N'{
        "table": "#rd_temp_test",
        "predicate": { "price": { ">": 100 } }
    }';

    declare @status varchar(20) = (select [status] from @result);
    declare @deleted int = (select [deleted_rows] from @result);

    exec Assert.Equals @status, 'DELETED', 'temp table delete succeeded';
    exec Assert.Equals @deleted, 1, 'one row deleted from temp table';

    drop table #rd_temp_test;
end
go