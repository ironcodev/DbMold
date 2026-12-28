set ansi_nulls on;
set quoted_identifier on;
go
-- =============================================
-- Tests for $(SchemaName).record_exists
-- =============================================

create or alter proc sstr.record_exists_basic
as
begin
    set nocount on;

    if object_id(N'sstr.re_basic_test', N'U') is not null
        drop table sstr.re_basic_test;

    create table sstr.re_basic_test ([Id] int not null, [Price] int not null);
    insert into sstr.re_basic_test ([Id], [Price]) values (1, 50), (2, 150), (3, 250);

    declare @exists bit;

    exec $(SchemaName).record_exists @spec = N'{
        "table": "sstr.re_basic_test",
        "condition": { "price": { ">": 100 } }
    }', @result = @exists out;

    exec Assert.Equals @exists, 1, 'a row with price > 100 exists';

    exec $(SchemaName).record_exists @spec = N'{
        "table": "sstr.re_basic_test",
        "condition": { "price": { ">": 1000 } }
    }', @result = @exists out;

    exec Assert.Equals @exists, 0, 'no row with price > 1000 exists';

    drop table sstr.re_basic_test;
end
go

create or alter proc sstr.record_exists_equality
as
begin
    set nocount on;

    if object_id(N'sstr.re_eq_test', N'U') is not null
        drop table sstr.re_eq_test;

    create table sstr.re_eq_test ([Id] int not null, [Name] nvarchar(50) not null);
    insert into sstr.re_eq_test ([Id], [Name]) values (1, N'alpha'), (2, N'beta');

    declare @exists bit;

    exec $(SchemaName).record_exists @spec = N'{
        "table": "sstr.re_eq_test",
        "condition": { "name": "beta" }
    }', @result = @exists out;

    exec Assert.Equals @exists, 1, 'name = beta exists';

    exec $(SchemaName).record_exists @spec = N'{
        "table": "sstr.re_eq_test",
        "condition": { "name": "gamma" }
    }', @result = @exists out;

    exec Assert.Equals @exists, 0, 'name = gamma does not exist';

    drop table sstr.re_eq_test;
end
go

create or alter proc sstr.record_exists_multiple_conditions
as
begin
    set nocount on;

    if object_id(N'sstr.re_multi_test', N'U') is not null
        drop table sstr.re_multi_test;

    create table sstr.re_multi_test ([Id] int not null, [Price] int not null, [Active] bit not null);
    insert into sstr.re_multi_test ([Id], [Price], [Active]) values
        (1, 50, 1), (2, 150, 0), (3, 250, 1);

    declare @exists bit;

    -- Object conditions are AND-connected.
    exec $(SchemaName).record_exists @spec = N'{
        "table": "sstr.re_multi_test",
        "condition": { "price": { ">": 100 }, "active": true }
    }', @result = @exists out;

    exec Assert.Equals @exists, 1, 'price > 100 AND active = true exists (row 3)';

    exec $(SchemaName).record_exists @spec = N'{
        "table": "sstr.re_multi_test",
        "condition": { "price": { ">": 100 }, "active": false, "id": 3 }
    }', @result = @exists out;

    exec Assert.Equals @exists, 0, 'no row matches all three conditions';

    drop table sstr.re_multi_test;
end
go

create or alter proc sstr.record_exists_logical_or
as
begin
    set nocount on;

    if object_id(N'sstr.re_or_test', N'U') is not null
        drop table sstr.re_or_test;

    create table sstr.re_or_test ([Id] int not null, [Price] int not null);
    insert into sstr.re_or_test ([Id], [Price]) values (1, 50), (2, 150);

    declare @exists bit;

    -- Array with explicit OR connector.
    exec $(SchemaName).record_exists @spec = N'{
        "table": "sstr.re_or_test",
        "condition": [
            { "id": 1 },
            "or",
            { "price": 999 }
        ]
    }', @result = @exists out;

    exec Assert.Equals @exists, 1, 'id = 1 OR price = 999 exists';

    exec $(SchemaName).record_exists @spec = N'{
        "table": "sstr.re_or_test",
        "condition": [
            { "id": 99 },
            "or",
            { "price": 999 }
        ]
    }', @result = @exists out;

    exec Assert.Equals @exists, 0, 'id = 99 OR price = 999 does not exist';

    drop table sstr.re_or_test;
end
go

create or alter proc sstr.record_exists_in_operator
as
begin
    set nocount on;

    if object_id(N'sstr.re_in_test', N'U') is not null
        drop table sstr.re_in_test;

    create table sstr.re_in_test ([Id] int not null, [Name] nvarchar(50) not null);
    insert into sstr.re_in_test ([Id], [Name]) values (1, N'a'), (2, N'b'), (3, N'c');

    declare @exists bit;

    exec $(SchemaName).record_exists @spec = N'{
        "table": "sstr.re_in_test",
        "condition": { "name": { "in": ["a", "z"] } }
    }', @result = @exists out;

    exec Assert.Equals @exists, 1, 'name in (a, z) exists';

    exec $(SchemaName).record_exists @spec = N'{
        "table": "sstr.re_in_test",
        "condition": { "name": { "in": ["x", "y"] } }
    }', @result = @exists out;

    exec Assert.Equals @exists, 0, 'name in (x, y) does not exist';

    drop table sstr.re_in_test;
end
go

create or alter proc sstr.record_exists_between_operator
as
begin
    set nocount on;

    if object_id(N'sstr.re_between_test', N'U') is not null
        drop table sstr.re_between_test;

    create table sstr.re_between_test ([Id] int not null, [Price] int not null);
    insert into sstr.re_between_test ([Id], [Price]) values (1, 50), (2, 150), (3, 250);

    declare @exists bit;

    exec $(SchemaName).record_exists @spec = N'{
        "table": "sstr.re_between_test",
        "condition": { "price": { "between": [100, 200] } }
    }', @result = @exists out;

    exec Assert.Equals @exists, 1, 'price between 100 and 200 exists';

    exec $(SchemaName).record_exists @spec = N'{
        "table": "sstr.re_between_test",
        "condition": { "price": { "between": [300, 400] } }
    }', @result = @exists out;

    exec Assert.Equals @exists, 0, 'price between 300 and 400 does not exist';

    drop table sstr.re_between_test;
end
go

create or alter proc sstr.record_exists_like_operator
as
begin
    set nocount on;

    if object_id(N'sstr.re_like_test', N'U') is not null
        drop table sstr.re_like_test;

    create table sstr.re_like_test ([Id] int not null, [Name] nvarchar(50) not null);
    insert into sstr.re_like_test ([Id], [Name]) values (1, N'alpha'), (2, N'beta'), (3, N'alphabet');

    declare @exists bit;

    exec $(SchemaName).record_exists @spec = N'{
        "table": "sstr.re_like_test",
        "condition": { "name": { "like": "alpha%" } }
    }', @result = @exists out;

    exec Assert.Equals @exists, 1, 'name like alpha% exists';

    exec $(SchemaName).record_exists @spec = N'{
        "table": "sstr.re_like_test",
        "condition": { "name": { "like": "gamma%" } }
    }', @result = @exists out;

    exec Assert.Equals @exists, 0, 'name like gamma% does not exist';

    drop table sstr.re_like_test;
end
go

create or alter proc sstr.record_exists_null_condition
as
begin
    set nocount on;

    if object_id(N'sstr.re_null_test', N'U') is not null
        drop table sstr.re_null_test;

    create table sstr.re_null_test ([Id] int not null, [Note] nvarchar(50) null);
    insert into sstr.re_null_test ([Id], [Note]) values (1, N'x'), (2, null);

    declare @exists bit;

    -- JSON null -> "is null"
    exec $(SchemaName).record_exists @spec = N'{
        "table": "sstr.re_null_test",
        "condition": { "note": null }
    }', @result = @exists out;

    exec Assert.Equals @exists, 1, 'a row with note is null exists';

    -- not null check is expressed as { "note": { "not": null } }? No:
    -- The node builder maps "not" with operand_type 0 to "is not null".
    exec $(SchemaName).record_exists @spec = N'{
        "table": "sstr.re_null_test",
        "condition": { "note": { "not": null } }
    }', @result = @exists out;

    exec Assert.Equals @exists, 1, 'a row with note is not null exists';

    drop table sstr.re_null_test;
end
go

create or alter proc sstr.record_exists_empty_table
as
begin
    set nocount on;

    if object_id(N'sstr.re_empty_test', N'U') is not null
        drop table sstr.re_empty_test;

    create table sstr.re_empty_test ([Id] int not null);

    declare @exists bit;

    exec $(SchemaName).record_exists @spec = N'{
        "table": "sstr.re_empty_test",
        "condition": { "id": 1 }
    }', @result = @exists out;

    exec Assert.Equals @exists, 0, 'empty table has no matching row';

    drop table sstr.re_empty_test;
end
go

create or alter proc sstr.record_exists_qualified_table
as
begin
    set nocount on;

    if object_id(N'sstr.re_qual_test', N'U') is not null
        drop table sstr.re_qual_test;

    create table sstr.re_qual_test ([Id] int not null);
    insert into sstr.re_qual_test ([Id]) values (42);

    declare @exists bit;

        -- Fully qualified name: db.schema.table
    declare @spec nvarchar(max) = N'{
        "table": "' + db_name() + N'.sstr.re_qual_test",
        "condition": { "id": 42 }
    }';

    exec $(SchemaName).record_exists @spec = @spec, @result = @exists out;

    exec Assert.Equals @exists, 1, 'qualified db.schema.table resolves and matches';

    -- Schema-qualified name
    exec $(SchemaName).record_exists @spec = N'{
        "table": "sstr.re_qual_test",
        "condition": { "id": 42 }
    }', @result = @exists out;

    exec Assert.Equals @exists, 1, 'schema.table resolves and matches';

    drop table sstr.re_qual_test;
end
go

create or alter proc sstr.record_exists_temp_table
as
begin
    set nocount on;

    if object_id(N'tempdb..#re_temp_test') is not null
        drop table #re_temp_test;

    create table #re_temp_test ([Id] int not null, [Price] int not null);
    insert into #re_temp_test ([Id], [Price]) values (1, 200);

    declare @exists bit;

    exec $(SchemaName).record_exists @spec = N'{
        "table": "#re_temp_test",
        "condition": { "price": { ">": 100 } }
    }', @result = @exists out;

    exec Assert.Equals @exists, 1, 'temp table row matches';

    drop table #re_temp_test;
end
go

create or alter proc sstr.record_exists_missing_table_property
as
begin
    set nocount on;

    declare @exists bit;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_exists @spec = N'{
            "condition": { "id": 1 }
        }', @result = @exists out;
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50004, 'missing table property rejected';
end
go

create or alter proc sstr.record_exists_missing_condition_property
as
begin
    set nocount on;

    declare @exists bit;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_exists @spec = N'{
            "table": "sstr.re_basic_test"
        }', @result = @exists out;
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50004, 'missing condition property rejected';
end
go

create or alter proc sstr.record_exists_unknown_property
as
begin
    set nocount on;

    declare @exists bit;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_exists @spec = N'{
            "table": "sstr.re_basic_test",
            "condition": { "id": 1 },
            "bogus": true
        }', @result = @exists out;
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50004, 'unknown property rejected';
end
go

create or alter proc sstr.record_exists_empty_spec
as
begin
    set nocount on;

    declare @exists bit;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_exists @spec = N'', @result = @exists out;
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50004, 'empty spec rejected';
end
go

create or alter proc sstr.record_exists_null_spec
as
begin
    set nocount on;

    declare @exists bit;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_exists @spec = null, @result = @exists out;
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50004, 'null spec rejected';
end
go

create or alter proc sstr.record_exists_invalid_json
as
begin
    set nocount on;

    declare @exists bit;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_exists @spec = N'{ not json', @result = @exists out;
    end try
    begin catch
        set @error = error_number();
    end catch;

    -- _validate_json_spec throws 50000 for invalid JSON.
    exec Assert.Equals @error, 50000, 'invalid json rejected by _validate_json_spec';
end
go

create or alter proc sstr.record_exists_array_spec
as
begin
    set nocount on;

    declare @exists bit;

    declare @error int = 0;
    begin try
        -- Root must be an object; _validate_json_spec with @type = 'object' rejects arrays.
        exec $(SchemaName).record_exists @spec = N'[ { "table": "x" } ]', @result = @exists out;
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50000, 'array root rejected';
end
go

create or alter proc sstr.record_exists_table_not_string
as
begin
    set nocount on;

    declare @exists bit;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_exists @spec = N'{
            "table": 123,
            "condition": { "id": 1 }
        }', @result = @exists out;
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50004, 'non-string table rejected';
end
go

create or alter proc sstr.record_exists_table_not_found
as
begin
    set nocount on;

    declare @exists bit;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_exists @spec = N'{
            "table": "sstr.no_such_re_table",
            "condition": { "id": 1 }
        }', @result = @exists out;
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50004, 'missing table rejected';
end
go

create or alter proc sstr.record_exists_condition_not_object_or_array
as
begin
    set nocount on;

    declare @exists bit;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_exists @spec = N'{
            "table": "sstr.re_basic_test",
            "condition": 42
        }', @result = @exists out;
    end try
    begin catch
        set @error = error_number();
    end catch;

    exec Assert.Equals @error, 50004, 'scalar condition rejected';
end
go

create or alter proc sstr.record_exists_empty_condition_object
as
begin
    set nocount on;

    if object_id(N'sstr.re_ec_test', N'U') is not null
        drop table sstr.re_ec_test;
    create table sstr.re_ec_test ([Id] int not null);

    declare @exists bit;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_exists @spec = N'{
            "table": "sstr.re_ec_test",
            "condition": {}
        }', @result = @exists out;
    end try
    begin catch
        set @error = error_number();
    end catch;

    -- _build_where_node throws 50002 for empty object.
    exec Assert.Equals @error, 50002, 'empty condition object rejected';

    drop table sstr.re_ec_test;
end
go

create or alter proc sstr.record_exists_empty_condition_array
as
begin
    set nocount on;

    if object_id(N'sstr.re_eca_test', N'U') is not null
        drop table sstr.re_eca_test;
    create table sstr.re_eca_test ([Id] int not null);

    declare @exists bit;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_exists @spec = N'{
            "table": "sstr.re_eca_test",
            "condition": []
        }', @result = @exists out;
    end try
    begin catch
        set @error = error_number();
    end catch;

    -- _build_where_node throws 50002 for empty logical array.
    exec Assert.Equals @error, 50002, 'empty condition array rejected';

    drop table sstr.re_eca_test;
end
go

create or alter proc sstr.record_exists_dangling_connector
as
begin
    set nocount on;

    if object_id(N'sstr.re_dc_test', N'U') is not null
        drop table sstr.re_dc_test;
    create table sstr.re_dc_test ([Id] int not null);

    declare @exists bit;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_exists @spec = N'{
            "table": "sstr.re_dc_test",
            "condition": [
                { "id": 1 },
                "or"
            ]
        }', @result = @exists out;
    end try
    begin catch
        set @error = error_number();
    end catch;

    -- _build_where_node throws 50002 for trailing connector.
    exec Assert.Equals @error, 50002, 'trailing connector rejected';

    drop table sstr.re_dc_test;
end
go

create or alter proc sstr.record_exists_leading_connector
as
begin
    set nocount on;

    if object_id(N'sstr.re_lc_test', N'U') is not null
        drop table sstr.re_lc_test;
    create table sstr.re_lc_test ([Id] int not null);

    declare @exists bit;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_exists @spec = N'{
            "table": "sstr.re_lc_test",
            "condition": [
                "and",
                { "id": 1 }
            ]
        }', @result = @exists out;
    end try
    begin catch
        set @error = error_number();
    end catch;

    -- _build_where_node throws 50002 for leading connector.
    exec Assert.Equals @error, 50002, 'leading connector rejected';

    drop table sstr.re_lc_test;
end
go

create or alter proc sstr.record_exists_injection_attempt
as
begin
    set nocount on;

    declare @exists bit;

    declare @error int = 0;
    begin try
        -- table name with injection payload; parse_table_name / quote_name must neutralize it.
        exec $(SchemaName).record_exists @spec = N'{
            "table": "sstr.re_basic_test; drop table sstr.re_basic_test; --",
            "condition": { "id": 1 }
        }', @result = @exists out;
    end try
    begin catch
        set @error = error_number();
    end catch;

    -- Either it resolves to a non-existent object (50004) or fails validation; must not execute the injected DDL.
    exec Assert.Equals @error, 50004, 'injection attempt rejected';
end
go

create or alter proc sstr.record_exists_injection_in_expression
as
begin
    set nocount on;

    if object_id(N'sstr.re_inj_test', N'U') is not null
        drop table sstr.re_inj_test;
    create table sstr.re_inj_test ([Id] int not null);
    insert into sstr.re_inj_test ([Id]) values (1);

    declare @exists bit;

    declare @error int = 0;
    begin try
        exec $(SchemaName).record_exists @spec = N'{
            "table": "sstr.re_inj_test",
            "condition": { "id; drop table sstr.re_inj_test; --": 1 }
        }', @result = @exists out;
    end try
    begin catch
        set @error = error_number();
    end catch;

    -- _validate_where_expression throws 50001 for unsupported characters.
    exec Assert.Equals @error, 50001, 'injection in expression rejected';

    declare @still_exists bit = $(SchemaName).table_exists(N'sstr.re_inj_test');
    exec Assert.Equals @still_exists, 1, 'table not dropped by injection';

    drop table sstr.re_inj_test;
end
go

create or alter proc sstr.record_exists_returns_bit
as
begin
    set nocount on;

    if object_id(N'sstr.re_bit_test', N'U') is not null
        drop table sstr.re_bit_test;
    create table sstr.re_bit_test ([Id] int not null);
    insert into sstr.re_bit_test ([Id]) values (1);

    declare @exists bit;

    exec $(SchemaName).record_exists @spec = N'{
        "table": "sstr.re_bit_test",
        "condition": { "id": 1 }
    }', @result = @exists out;

    -- Result must be exactly 1, not just non-null.
    exec Assert.Equals @exists, 1, 'result is bit 1';

    exec $(SchemaName).record_exists @spec = N'{
        "table": "sstr.re_bit_test",
        "condition": { "id": 2 }
    }', @result = @exists out;

    exec Assert.Equals @exists, 0, 'result is bit 0';

    drop table sstr.re_bit_test;
end
go