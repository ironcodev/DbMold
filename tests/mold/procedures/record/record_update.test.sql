set ansi_nulls on;
set quoted_identifier on;
go
-- =============================================
-- Tests for $(SchemaName).record_update
-- =============================================

create or alter proc sstr.record_update_basic
as
begin
    set nocount on;

    if object_id(N'sstr.ru_basic_test', N'U') is not null
        drop table sstr.ru_basic_test;

    create table sstr.ru_basic_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Price] int not null,
        [Active] bit not null
    );
    insert into sstr.ru_basic_test ([Price], [Active]) values (50, 1), (150, 0), (250, 0), (150, 1);

    declare @result table ([status] varchar(20), [detail] nvarchar(max), [updated_rows] int);

    insert into @result
    exec $(SchemaName).record_update @spec = N'{
        "table": "sstr.ru_basic_test",
        "predicate": { "price": { ">": 100 } },
        "set": { "active": true }
    }';

    declare @status varchar(20) = (select [status] from @result);
    declare @updated int = (select [updated_rows] from @result);

    exec Assert.Equals @status, 'UPDATED', 'status is UPDATED';
    exec Assert.Equals @updated, 3, 'three rows updated';

    declare @inactive int = (select count(*) from sstr.ru_basic_test where [Active] = 0);
    exec Assert.Equals @inactive, 0, 'all active now';

    drop table sstr.ru_basic_test;
end
go

create or alter proc sstr.record_update_zero_rows
as
begin
    set nocount on;

    if object_id(N'sstr.ru_zero_test', N'U') is not null
        drop table sstr.ru_zero_test;

    create table sstr.ru_zero_test ([Id] int identity(1, 1) not null primary key, [Price] int not null);
    insert into sstr.ru_zero_test ([Price]) values (50);

    declare @result table ([status] varchar(20), [detail] nvarchar(max), [updated_rows] int);

    insert into @result
    exec $(SchemaName).record_update @spec = N'{
        "table": "sstr.ru_zero_test",
        "predicate": { "price": { ">": 1000 } },
        "set": { "price": 999 }
    }';

    declare @status varchar(20) = (select [status] from @result);
    declare @updated int = (select [updated_rows] from @result);

    exec Assert.Equals @status, 'UPDATED', 'status is UPDATED';
    exec Assert.Equals @updated, 0, 'zero rows updated';

    drop table sstr.ru_zero_test;
end
go

create or alter proc sstr.record_update_expression_string
as
begin
    set nocount on;

    if object_id(N'sstr.ru_expr_test', N'U') is not null
        drop table sstr.ru_expr_test;

    create table sstr.ru_expr_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Price] int not null,
        [ModifiedDate] datetime2 null
    );
    insert into sstr.ru_expr_test ([Price]) values (1000), (1500);

    declare @result table ([status] varchar(20), [detail] nvarchar(max), [updated_rows] int);

    -- Backtick-wrapped expression: getdate()
    insert into @result
    exec $(SchemaName).record_update @spec = N'{
        "table": "sstr.ru_expr_test",
        "predicate": { "price": { "between": [1000, 1500] } },
        "set": { "modifiedDate": "`getdate()`" }
    }';

    declare @updated int = (select [updated_rows] from @result);
    exec Assert.Equals @updated, 2, 'two rows updated';

    declare @has_date int = (select count(*) from sstr.ru_expr_test where [ModifiedDate] is not null);
    exec Assert.Equals @has_date, 2, 'modified date populated';

    drop table sstr.ru_expr_test;
end
go

create or alter proc sstr.record_update_expression_arithmetic
as
begin
    set nocount on;

    if object_id(N'sstr.ru_expr2_test', N'U') is not null
        drop table sstr.ru_expr2_test;

    create table sstr.ru_expr2_test ([Id] int identity(1, 1) not null primary key, [Price] int not null);
    insert into sstr.ru_expr2_test ([Price]) values (100);

    declare @result table ([status] varchar(20), [detail] nvarchar(max), [updated_rows] int);

    -- Price increases by 10%
    insert into @result
    exec $(SchemaName).record_update @spec = N'{
        "table": "sstr.ru_expr2_test",
        "predicate": { "price": 100 },
        "set": { "price": "`price + price * 0.10`" }
    }';

    declare @new_price int = (select [Price] from sstr.ru_expr2_test where [Id] = 1);
    exec Assert.Equals @new_price, 110, 'price increased by 10%';

    drop table sstr.ru_expr2_test;
end
go

create or alter proc sstr.record_update_string_literal
as
begin
    set nocount on;

    if object_id(N'sstr.ru_str_test', N'U') is not null
        drop table sstr.ru_str_test;

    create table sstr.ru_str_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Desc] nvarchar(100) null
    );
    insert into sstr.ru_str_test ([Desc]) values (N'old');

    declare @result table ([status] varchar(20), [detail] nvarchar(max), [updated_rows] int);

    -- Double-backtick wraps a string literal
    insert into @result
    exec $(SchemaName).record_update @spec = N'{
        "table": "sstr.ru_str_test",
        "predicate": { "id": 1 },
        "set": { "desc": "``move to stock``" }
    }';

    declare @desc nvarchar(100) = (select [Desc] from sstr.ru_str_test where [Id] = 1);
    exec Assert.Equals @desc, N'move to stock', 'string literal with backtick pair';

    drop table sstr.ru_str_test;
end
go

create or alter proc sstr.record_update_string_literal_with_quotes
as
begin
    set nocount on;

    if object_id(N'sstr.ru_str2_test', N'U') is not null
        drop table sstr.ru_str2_test;

    create table sstr.ru_str2_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Desc] nvarchar(100) null
    );
    insert into sstr.ru_str2_test ([Desc]) values (N'old');

    declare @result table ([status] varchar(20), [detail] nvarchar(max), [updated_rows] int);

    insert into @result
    exec $(SchemaName).record_update @spec = N'{
        "table": "sstr.ru_str2_test",
        "predicate": { "id": 1 },
        "set": { "desc": "``o''reilly``" }
    }';

    declare @desc nvarchar(100) = (select [Desc] from sstr.ru_str2_test where [Id] = 1);
    exec Assert.Equals @desc, N'o''reilly', 'quotes escaped inside literal';

    drop table sstr.ru_str2_test;
end
go

create or alter proc sstr.record_update_null_value
as
begin
    set nocount on;

    if object_id(N'sstr.ru_null_test', N'U') is not null
        drop table sstr.ru_null_test;

    create table sstr.ru_null_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Note] nvarchar(50) null
    );
    insert into sstr.ru_null_test ([Note]) values (N'has value');

    declare @result table ([status] varchar(20), [detail] nvarchar(max), [updated_rows] int);

    insert into @result
    exec $(SchemaName).record_update @spec = N'{
        "table": "sstr.ru_null_test",
        "predicate": { "id": 1 },
        "set": { "note": null }
    }';

    declare @note nvarchar(50) = (select [Note] from sstr.ru_null_test where [Id] = 1);
    exec Assert.Equals @note, null, 'null value set';

    drop table sstr.ru_null_test;
end
go

create or alter proc sstr.record_update_multiple_assignments
as
begin
    set nocount on;

    if object_id(N'sstr.ru_multi_test', N'U') is not null
        drop table sstr.ru_multi_test;

    create table sstr.ru_multi_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Price] int not null,
        [Active] bit not null,
        [Desc] nvarchar(50) null
    );
    insert into sstr.ru_multi_test ([Price], [Active], [Desc]) values (100, 1, N'old');

    declare @result table ([status] varchar(20), [detail] nvarchar(max), [updated_rows] int);

    insert into @result
    exec $(SchemaName).record_update @spec = N'{
        "table": "sstr.ru_multi_test",
        "predicate": { "id": 1 },
        "set": {
            "price": 200,
            "active": false,
            "desc": "``new``"
        }
    }';

    declare @updated int = (select [updated_rows] from @result);
    exec Assert.Equals @updated, 1, 'one row updated';

    declare @price int = (select [Price] from sstr.ru_multi_test where [Id] = 1);
    declare @active bit = (select [Active] from sstr.ru_multi_test where [Id] = 1);
    declare @desc nvarchar(50) = (select [Desc] from sstr.ru_multi_test where [Id] = 1);

    exec Assert.Equals @price, 200, 'price set';
    exec Assert.Equals @active, 0, 'active set false';
    exec Assert.Equals @desc, N'new', 'desc set';

    drop table sstr.ru_multi_test;
end
go

create or alter proc sstr.record_update_dry_run
as
begin
    set nocount on;

    if object_id(N'sstr.ru_dry_test', N'U') is not null
        drop table sstr.ru_dry_test;

    create table sstr.ru_dry_test ([Id] int identity(1, 1) not null primary key, [Price] int not null);
    insert into sstr.ru_dry_test ([Price]) values (50);

    declare @result table ([status] varchar(20), [detail] nvarchar(max), [updated_rows] int);

    insert into @result
    exec $(SchemaName).record_update @spec = N'{
        "table": "sstr.ru_dry_test",
        "predicate": { "price": 50 },
        "set": { "price": 100 },
        "dryRun": true
    }';

    declare @status varchar(20) = (select [status] from @result);
    declare @detail nvarchar(max) = (select [detail] from @result);
    declare @updated int = (select [updated_rows] from @result);

    exec Assert.Equals @status, 'DRY RUN', 'status is DRY RUN';
    exec Assert.Equals @updated, null, 'updated_rows is null';

    declare @has_update bit = case when @detail like N'%update %' then 1 else 0 end;
    exec Assert.Equals @has_update, 1, 'detail contains UPDATE';

    declare @price int = (select [Price] from sstr.ru_dry_test where [Id] = 1);
    exec Assert.Equals @price, 50, 'row not modified on dry run';

    drop table sstr.ru_dry_test;
end
go

create or alter proc sstr.record_update_result_table
as
begin
    set nocount on;

    if object_id(N'sstr.ru_rt_test', N'U') is not null
        drop table sstr.ru_rt_test;

    create table sstr.ru_rt_test ([Id] int identity(1, 1) not null primary key, [Price] int not null);
    insert into sstr.ru_rt_test ([Price]) values (50), (150);

    if object_id(N'tempdb..#ru_results') is not null
        drop table #ru_results;

    create table #ru_results
    (
        [status] varchar(20),
        [detail] nvarchar(max),
        [updated_rows] int
    );

    exec $(SchemaName).record_update @spec = N'{
        "table": "sstr.ru_rt_test",
        "predicate": { "price": { ">": 100 } },
        "set": { "price": 100 },
        "resultTable": "#ru_results"
    }';

    declare @count int = (select count(*) from #ru_results);
    exec Assert.Equals @count, 1, 'one row written to resultTable';

    declare @status varchar(20) = (select [status] from #ru_results);
    exec Assert.Equals @status, 'UPDATED', 'status in resultTable';

    declare @updated int = (select [updated_rows] from #ru_results);
    exec Assert.Equals @updated, 1, 'updated_rows reported';

    drop table #ru_results;
    drop table sstr.ru_rt_test;
end
go

create or alter proc sstr.record_update_empty_spec
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_update @spec = N'';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50008, 'empty spec rejected';
end
go

create or alter proc sstr.record_update_null_spec
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_update @spec = null;
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50008, 'null spec rejected';
end
go

create or alter proc sstr.record_update_invalid_json
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_update @spec = N'{ not json';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000, 'invalid json rejected';
end
go

create or alter proc sstr.record_update_missing_table
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_update @spec = N'{
            "predicate": { "id": 1 },
            "set": { "price": 1 }
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50008, 'missing table rejected';
end
go

create or alter proc sstr.record_update_missing_predicate
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_update @spec = N'{
            "table": "sstr.ru_basic_test",
            "set": { "price": 1 }
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50008, 'missing predicate rejected';
end
go

create or alter proc sstr.record_update_missing_set
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_update @spec = N'{
            "table": "sstr.ru_basic_test",
            "predicate": { "price": 1 }
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50008, 'missing set rejected';
end
go

create or alter proc sstr.record_update_set_not_object
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_update @spec = N'{
            "table": "sstr.ru_basic_test",
            "predicate": { "price": 1 },
            "set": 42
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50008, 'scalar set rejected';
end
go

create or alter proc sstr.record_update_set_empty
as
begin
    set nocount on;

    if object_id(N'sstr.ru_es_test', N'U') is not null
        drop table sstr.ru_es_test;
    create table sstr.ru_es_test ([Id] int not null);

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_update @spec = N'{
            "table": "sstr.ru_es_test",
            "predicate": { "id": 1 },
            "set": {}
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50008, 'empty set rejected';

    drop table sstr.ru_es_test;
end
go

create or alter proc sstr.record_update_unknown_property
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_update @spec = N'{
            "table": "sstr.ru_basic_test",
            "predicate": { "id": 1 },
            "set": { "price": 1 },
            "bogus": true
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50008, 'unknown property rejected';
end
go

create or alter proc sstr.record_update_table_not_found
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_update @spec = N'{
            "table": "sstr.no_such_ru_table",
            "predicate": { "id": 1 },
            "set": { "price": 1 }
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50008, 'missing table rejected';
end
go

create or alter proc sstr.record_update_empty_predicate
as
begin
    set nocount on;

    if object_id(N'sstr.ru_ep_test', N'U') is not null
        drop table sstr.ru_ep_test;
    create table sstr.ru_ep_test ([Id] int not null);

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_update @spec = N'{
            "table": "sstr.ru_ep_test",
            "predicate": {},
            "set": { "id": 2 }
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50002, 'empty predicate rejected';

    drop table sstr.ru_ep_test;
end
go

create or alter proc sstr.record_update_invalid_onerror
as
begin
    set nocount on;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_update @spec = N'{
            "table": "sstr.ru_basic_test",
            "predicate": { "id": 1 },
            "set": { "price": 1 },
            "onError": "explode"
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50008, 'invalid onError rejected';
end
go

create or alter proc sstr.record_update_constraint_violation_throw
as
begin
    set nocount on;

    if object_id(N'sstr.ru_cv_test', N'U') is not null
        drop table sstr.ru_cv_test;

    create table sstr.ru_cv_test
    (
        [Id] int not null primary key,
        [Code] nvarchar(10) not null
    );
    insert into sstr.ru_cv_test ([Id], [Code]) values (1, N'A'), (2, N'B');

    declare @error int = 0;
    begin try
        -- Updating id 1 to 2 collides with the existing id 2 row.
        exec $(SchemaName).record_update @spec = N'{
            "table": "sstr.ru_cv_test",
            "predicate": { "id": 1 },
            "set": { "id": 2 }
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50009, 'PK violation surfaces as 50009';

    drop table sstr.ru_cv_test;
end
go

create or alter proc sstr.record_update_constraint_violation_return
as
begin
    set nocount on;

    if object_id(N'sstr.ru_cv2_test', N'U') is not null
        drop table sstr.ru_cv2_test;

    create table sstr.ru_cv2_test
    (
        [Id] int not null primary key,
        [Code] nvarchar(10) not null
    );
    insert into sstr.ru_cv2_test ([Id], [Code]) values (1, N'A'), (2, N'B');

    declare @result table ([status] varchar(20), [detail] nvarchar(max), [updated_rows] int);

    insert into @result
    exec $(SchemaName).record_update @spec = N'{
        "table": "sstr.ru_cv2_test",
        "predicate": { "id": 1 },
        "set": { "id": 2 },
        "onError": "return"
    }';

    declare @status varchar(20) = (select [status] from @result);
    declare @detail nvarchar(max) = (select [detail] from @result);
    declare @updated int = (select [updated_rows] from @result);

    exec Assert.Equals @status, 'ERROR', 'status is ERROR';
    exec Assert.Equals @updated, null, 'updated_rows is null';

    declare @has_prefix bit = case when @detail like N'error %:%' then 1 else 0 end;
    exec Assert.Equals @has_prefix, 1, 'detail carries error info';

    drop table sstr.ru_cv2_test;
end
go

create or alter proc sstr.record_update_injection_in_column
as
begin
    set nocount on;

    if object_id(N'sstr.ru_inj_test', N'U') is not null
        drop table sstr.ru_inj_test;
    create table sstr.ru_inj_test ([Id] int not null, [Price] int not null);
    insert into sstr.ru_inj_test ([Id], [Price]) values (1, 100);

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_update @spec = N'{
            "table": "sstr.ru_inj_test",
            "predicate": { "id": 1 },
            "set": { "price; drop table sstr.ru_inj_test; --": 200 }
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50001, 'injection in column rejected';

    declare @still_exists int = (select count(*) from sstr.ru_inj_test);
    exec Assert.Equals @still_exists, 1, 'table not dropped';

    drop table sstr.ru_inj_test;
end
go

create or alter proc sstr.record_update_temp_table
as
begin
    set nocount on;

    if object_id(N'tempdb..#ru_temp_test') is not null
        drop table #ru_temp_test;

    create table #ru_temp_test ([Id] int not null, [Price] int not null);
    insert into #ru_temp_test ([Id], [Price]) values (1, 50), (2, 150);

    declare @result table ([status] varchar(20), [detail] nvarchar(max), [updated_rows] int);

    insert into @result
    exec $(SchemaName).record_update @spec = N'{
        "table": "#ru_temp_test",
        "predicate": { "price": { ">": 100 } },
        "set": { "price": 100 }
    }';

    declare @status varchar(20) = (select [status] from @result);
    declare @updated int = (select [updated_rows] from @result);

    exec Assert.Equals @status, 'UPDATED', 'temp table update succeeded';
    exec Assert.Equals @updated, 1, 'one row updated';

    drop table #ru_temp_test;
end
go

create or alter proc sstr.record_update_plain_string_on_text_column
as
begin
    set nocount on;

    if object_id(N'sstr.ru_plaintext_test', N'U') is not null
        drop table sstr.ru_plaintext_test;

    create table sstr.ru_plaintext_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Title] nvarchar(100) null
    );
    insert into sstr.ru_plaintext_test ([Title]) values (N'old');

    declare @result table ([status] varchar(20), [detail] nvarchar(max), [updated_rows] int);

    -- No backticks; the column is nvarchar, so the value is treated
    -- as a string literal automatically.
    insert into @result
    exec $(SchemaName).record_update @spec = N'{
        "table": "sstr.ru_plaintext_test",
        "predicate": { "id": 1 },
        "set": { "title": "some title" }
    }';

    declare @title nvarchar(100) = (select [Title] from sstr.ru_plaintext_test where [Id] = 1);
    exec Assert.Equals @title, N'some title', 'plain string stored as literal';

    drop table sstr.ru_plaintext_test;
end
go

create or alter proc sstr.record_update_plain_expression_on_numeric_column
as
begin
    set nocount on;

    if object_id(N'sstr.ru_plainnum_test', N'U') is not null
        drop table sstr.ru_plainnum_test;

    create table sstr.ru_plainnum_test
    (
        [Id] int identity(1, 1) not null primary key,
        [Price] int not null
    );
    insert into sstr.ru_plainnum_test ([Price]) values (100);

    declare @result table ([status] varchar(20), [detail] nvarchar(max), [updated_rows] int);

    -- No backticks; column is int, so the value is validated as an expression.
    insert into @result
    exec $(SchemaName).record_update @spec = N'{
        "table": "sstr.ru_plainnum_test",
        "predicate": { "id": 1 },
        "set": { "price": "price * 2" }
    }';

    declare @price int = (select [Price] from sstr.ru_plainnum_test where [Id] = 1);
    exec Assert.Equals @price, 200, 'plain expression applied to numeric column';

    drop table sstr.ru_plainnum_test;
end
go

create or alter proc sstr.record_update_plain_string_injection_rejected
as
begin
    set nocount on;

    if object_id(N'sstr.ru_injplain_test', N'U') is not null
        drop table sstr.ru_injplain_test;
    create table sstr.ru_injplain_test ([Id] int not null, [Price] int not null);
    insert into sstr.ru_injplain_test ([Id], [Price]) values (1, 100);

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_update @spec = N'{
            "table": "sstr.ru_injplain_test",
            "predicate": { "id": 1 },
            "set": { "price": "100; drop table sstr.ru_injplain_test; --" }
        }';
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50010, 'injection payload rejected on numeric column';

    declare @still_exists int = (select count(*) from sstr.ru_injplain_test);
    exec Assert.Equals @still_exists, 1, 'table not dropped';

    drop table sstr.ru_injplain_test;
end
go