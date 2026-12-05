set ansi_nulls on;
set quoted_identifier on;
go
-- =============================================
-- Tests for $(SchemaName).create_column
-- =============================================

create or alter procedure dbo.create_column_setup
as
begin
    if object_id(N'dbo.__sstr_cc_tbl', N'U') is not null drop table dbo.__sstr_cc_tbl;
    create table dbo.__sstr_cc_tbl
    (
        Id int not null constraint PK_cc_tbl PRIMARY KEY
    );

    if object_id(N'dbo.__sstr_cc_data', N'U') is not null drop table dbo.__sstr_cc_data;
    create table dbo.__sstr_cc_data
    (
        Id    int not null constraint PK_cc_data PRIMARY KEY,
        Qty   int null,
        Price decimal(18,2) null
    );
end
go

create or alter procedure dbo.create_column_teardown
as
begin
    if object_id(N'dbo.__sstr_cc_tbl',  N'U') is not null drop table dbo.__sstr_cc_tbl;
    if object_id(N'dbo.__sstr_cc_data', N'U') is not null drop table dbo.__sstr_cc_data;
end
go

-- ---------------------------------------------
-- create path
-- ---------------------------------------------
create or alter procedure sstr.create_column_creates_simple_column
as
begin
    exec dbo.create_column_setup;

    exec $(SchemaName).create_column @spec = N'{
        "table": "dbo.__sstr_cc_tbl",
        "name": "Notes",
        "type": "nvarchar(200)",
        "nullable": true
    }';

    declare @flag bit

    set @flag = $(SchemaName).column_exists(N'dbo.__sstr_cc_tbl.Notes')

    exec Assert.Equals @flag, 1;

    declare @ci table (type_name nvarchar(500), max_length int, is_nullable bit, is_identity bit);

    insert @ci(type_name, max_length, is_nullable, is_identity)
    select type_name, max_length, is_nullable, is_identity
    from $(SchemaName).column_info(N'dbo.__sstr_cc_tbl.Notes');

    declare @tn nvarchar(500), @ml int, @null bit, @ident bit;
    select @tn = type_name, @ml = max_length, @null = is_nullable, @ident = is_identity from @ci;

    exec Assert.Equals @tn,    N'nvarchar';
    exec Assert.Equals @ml,    400;
    exec Assert.Equals @null,  1;
    exec Assert.Equals @ident, 0;
end
go

create or alter procedure sstr.create_column_creates_simple_nullable_column
as
begin
    exec dbo.create_column_setup;

    exec $(SchemaName).create_column @spec = N'{
        "table": "dbo.__sstr_cc_tbl",
        "name": "Notes",
        "type": "nvarchar(200)?"
    }';

    declare @flag bit

    set @flag = $(SchemaName).column_exists(N'dbo.__sstr_cc_tbl.Notes')

    exec Assert.Equals @flag, 1;

    declare @ci table (type_name nvarchar(500), max_length int, is_nullable bit, is_identity bit);

    insert @ci(type_name, max_length, is_nullable, is_identity)
    select type_name, max_length, is_nullable, is_identity
    from $(SchemaName).column_info(N'dbo.__sstr_cc_tbl.Notes');

    declare @tn nvarchar(500), @ml int, @null bit, @ident bit;
    select @tn = type_name, @ml = max_length, @null = is_nullable, @ident = is_identity from @ci;

    exec Assert.Equals @tn,    N'nvarchar';
    exec Assert.Equals @ml,    400;
    exec Assert.Equals @null,  1;
    exec Assert.Equals @ident, 0;
end
go

create or alter procedure sstr.create_column_creates_not_null_column
as
begin
    exec dbo.create_column_setup;
    
    exec $(SchemaName).create_column @spec = N'{
        "table": "dbo.__sstr_cc_tbl",
        "name": "Code",
        "type": "varchar(20)",
        "nullable": false,
        "default": "''x''"
    }';

    declare @ci table (is_nullable bit, default_value nvarchar(max));
    insert @ci select is_nullable, default_value
                from $(SchemaName).column_info(N'dbo.__sstr_cc_tbl.Code');

    declare @null bit, @def nvarchar(max);
    select @null = is_nullable, @def = default_value from @ci;

    exec Assert.Equals      @null, 0;
    exec Assert.MaxNotEquals @def, null;
end
go

create or alter procedure sstr.create_column_creates_identity_column
as
begin
    exec dbo.create_column_setup;
    
    exec $(SchemaName).create_column @spec = N'{
        "table": "dbo.__sstr_cc_tbl",
        "name": "Seq",
        "type": "int",
        "identity": { "seed": 1, "increment": 1 }
    }';

    declare @ci table (is_identity bit);
    insert @ci select is_identity from $(SchemaName).column_info(N'dbo.__sstr_cc_tbl.Seq');

    declare @ident bit;
    select @ident = is_identity from @ci;

    exec Assert.Equals @ident, 1;
end
go

create or alter procedure sstr.create_column_creates_computed_column
as
begin
    exec dbo.create_column_setup;
    
    exec $(SchemaName).create_column @spec = N'{
        "table": "dbo.__sstr_cc_data",
        "name": "Total",
        "computed": { "expression": "Qty * Price", "persisted": true }
    }';

    declare @ci table (is_computed bit, computed_definition nvarchar(max));
    insert @ci select is_computed, computed_definition
                from $(SchemaName).column_info(N'dbo.__sstr_cc_data.Total');

    declare @comp bit, @def nvarchar(max);
    select @comp = is_computed, @def = computed_definition from @ci;

    exec Assert.Equals      @comp, 1;
    exec Assert.MaxNotEquals @def,  null;
end
go

-- ---------------------------------------------
-- Idempotency: second call is NO CHANGE
-- ---------------------------------------------
create or alter procedure sstr.create_column_second_call_is_no_change
as
begin
    exec dbo.create_column_setup;
    
    declare @spec nvarchar(max) = N'{
        "table": "dbo.__sstr_cc_tbl",
        "name": "Notes",
        "type": "nvarchar(200)",
        "nullable": true
    }';

    exec $(SchemaName).create_column @spec = @spec;
    exec $(SchemaName).create_column @spec = @spec;

    declare @ci table (type_name nvarchar(500), max_length int, is_nullable bit);
    insert @ci select type_name, max_length, is_nullable
                from $(SchemaName).column_info(N'dbo.__sstr_cc_tbl.Notes');

    declare @tn nvarchar(500), @ml int, @null bit;
    select @tn = type_name, @ml = max_length, @null = is_nullable from @ci;

    exec Assert.Equals @tn,   N'nvarchar';
    exec Assert.Equals @ml,   400;
    exec Assert.Equals @null, 1;
end
go

-- ---------------------------------------------
-- alter path: widening type
-- ---------------------------------------------
create or alter procedure sstr.create_column_alters_varchar_to_wider
as
begin
    exec dbo.create_column_setup;
    
    exec $(SchemaName).create_column @spec = N'{
        "table": "dbo.__sstr_cc_tbl",
        "name": "Tmp",
        "type": "varchar(50)"
    }';

    exec $(SchemaName).create_column @spec = N'{
        "table": "dbo.__sstr_cc_tbl",
        "name": "Tmp",
        "type": "varchar(200)"
    }';

    declare @ci table (max_length int);
    insert @ci select max_length from $(SchemaName).column_info(N'dbo.__sstr_cc_tbl.Tmp');

    declare @ml int;
    select @ml = max_length from @ci;

    exec Assert.Equals @ml, 200;
end
go

-- ---------------------------------------------
-- alter path: nullable flip (empty table -> allowed)
-- ---------------------------------------------
create or alter procedure sstr.create_column_alters_nullable_to_not_null_on_empty_table
as
begin
    exec dbo.create_column_setup;
    
    exec $(SchemaName).create_column @spec = N'{
        "table": "dbo.__sstr_cc_tbl",
        "name": "Tmp",
        "type": "int",
        "nullable": true
    }';

    exec $(SchemaName).create_column @spec = N'{
        "table": "dbo.__sstr_cc_tbl",
        "name": "Tmp",
        "type": "int",
        "nullable": false
    }';

    declare @ci table (is_nullable bit);
    insert @ci select is_nullable from $(SchemaName).column_info(N'dbo.__sstr_cc_tbl.Tmp');

    declare @null bit;
    select @null = is_nullable from @ci;

    exec Assert.Equals @null, 0;
end
go

-- ---------------------------------------------
-- alter path: narrowing with no offending data
-- ---------------------------------------------
create or alter procedure sstr.create_column_alters_varchar_to_narrower_when_data_fits
as
begin
    exec dbo.create_column_setup;
    
    exec $(SchemaName).create_column @spec = N'{
        "table": "dbo.__sstr_cc_tbl",
        "name": "Tmp",
        "type": "varchar(100)"
    }';

    exec $(SchemaName).create_column @spec = N'{
        "table": "dbo.__sstr_cc_tbl",
        "name": "Tmp",
        "type": "varchar(50)"
    }';

    declare @ci table (max_length int);
    insert @ci select max_length from $(SchemaName).column_info(N'dbo.__sstr_cc_tbl.Tmp');

    declare @ml int;
    select @ml = max_length from @ci;

    exec Assert.Equals @ml, 50;
end
go

-- ---------------------------------------------
-- alter path: sparse toggle
-- ---------------------------------------------
create or alter procedure sstr.create_column_toggles_sparse
as
begin
    exec dbo.create_column_setup;
    
    exec $(SchemaName).create_column @spec = N'{
        "table": "dbo.__sstr_cc_tbl",
        "name": "Tmp",
        "type": "int",
        "nullable": true
    }';

    exec $(SchemaName).create_column @spec = N'{
        "table": "dbo.__sstr_cc_tbl",
        "name": "Tmp",
        "type": "int",
        "nullable": true,
        "sparse": true
    }';

    declare @ci table (is_sparse bit);
    insert @ci select is_sparse from $(SchemaName).column_info(N'dbo.__sstr_cc_tbl.Tmp');

    declare @sp bit;
    select @sp = is_sparse from @ci;

    exec Assert.Equals @sp, 1;
end
go

-- ---------------------------------------------
-- Default handling
-- ---------------------------------------------
create or alter procedure sstr.create_column_does_not_touch_default_when_absent
as
begin
    exec dbo.create_column_setup;
    
    exec $(SchemaName).create_column @spec = N'{
        "table": "dbo.__sstr_cc_tbl",
        "name": "Tmp",
        "type": "int",
        "nullable": true,
        "default": "42"
    }';

    -- no "default" in this call; must not drop the existing one
    exec $(SchemaName).create_column @spec = N'{
        "table": "dbo.__sstr_cc_tbl",
        "name": "Tmp",
        "type": "int",
        "nullable": true
    }';

    declare @ci table (default_value nvarchar(max));
    insert @ci select default_value from $(SchemaName).column_info(N'dbo.__sstr_cc_tbl.Tmp');

    declare @def nvarchar(max);
    select @def = default_value from @ci;

    exec Assert.MaxNotEquals @def, null;
end
go

create or alter procedure sstr.create_column_replaces_default_when_value_differs
as
begin
    exec dbo.create_column_setup;
    
    exec $(SchemaName).create_column @spec = N'{
        "table": "dbo.__sstr_cc_tbl",
        "name": "Tmp",
        "type": "int",
        "nullable": true,
        "default": "1"
    }';

    exec $(SchemaName).create_column @spec = N'{
        "table": "dbo.__sstr_cc_tbl",
        "name": "Tmp",
        "type": "int",
        "nullable": true,
        "default": "2"
    }';

    declare @ci table (default_value nvarchar(max));
    insert @ci select default_value from $(SchemaName).column_info(N'dbo.__sstr_cc_tbl.Tmp');

    declare @def nvarchar(max);
    select @def = default_value from @ci;

    declare @ok bit = case when $(SchemaName)._normalize_default(@def) = N'2' then 1 else 0 end;
    exec Assert.IsTrue @ok;
end
go

-- ---------------------------------------------
-- Dry run: no side effect
-- ---------------------------------------------
create or alter procedure sstr.create_column_dry_run_does_not_create
as
begin
    exec dbo.create_column_setup;
    
    declare @spec nvarchar(max) = N'{
        "table": "dbo.__sstr_cc_tbl",
        "name": "Ghost",
        "type": "int",
        "nullable": true,
        "dryRun": true
    }';

    exec $(SchemaName).create_column @spec = @spec;

    declare @exists bit = $(SchemaName).column_exists(N'dbo.__sstr_cc_tbl.Ghost')

    exec Assert.Equals @exists, 0;
end
go

-- ---------------------------------------------
-- throw cases
-- ---------------------------------------------
create or alter procedure sstr.create_column_throws_on_unknown_type
as
begin
    exec dbo.create_column_setup;
    
    declare @err int = 0;
    begin try
        exec $(SchemaName).create_column @spec = N'{
            "table": "dbo.__sstr_cc_tbl",
            "name": "Bad",
            "type": "not_a_type"
        }';
    end try
    begin catch
        set @err = ERROR_NUMBER();
    end catch

    exec Assert.Equals @err, 50002;
end
go

create or alter procedure sstr.create_column_throws_on_nullabality_conflict
as
begin
    exec dbo.create_column_setup;

    declare @err int = 0;
    begin try
        exec $(SchemaName).create_column @spec = N'{
            "table": "dbo.__sstr_cc_tbl",
            "name": "Notes",
            "type": "nvarchar(200)?",
            "nullable": false
        }';
    end try
    begin catch
        set @err = ERROR_NUMBER();
    end catch

    exec Assert.Equals @err, 50002;
end
go

create or alter procedure sstr.create_column_throws_on_missing_table
as
begin
    exec dbo.create_column_setup;
    
    declare @err int = 0;
    begin try
        exec $(SchemaName).create_column @spec = N'{
            "table": "dbo.__sstr_no_such_table",
            "name": "X",
            "type": "int"
        }';
    end try
    begin catch
        set @err = ERROR_NUMBER();
    end catch

    exec Assert.Equals @err, 50001;
end
go

create or alter procedure sstr.create_column_throws_on_identity_change
as
begin
    exec dbo.create_column_setup;
    
    exec $(SchemaName).create_column @spec = N'{
        "table": "dbo.__sstr_cc_tbl",
        "name": "Tmp",
        "type": "int",
        "identity": { "seed": 1, "increment": 1 }
    }';

    -- try to remove identity: must throw
    declare @err int = 0;
    begin try
        exec $(SchemaName).create_column @spec = N'{
            "table": "dbo.__sstr_cc_tbl",
            "name": "Tmp",
            "type": "int"
        }';
    end try
    begin catch
        set @err = ERROR_NUMBER();
    end catch

    exec Assert.Equals @err, 50011;
end
go

create or alter procedure sstr.create_column_throws_on_computed_change
as
begin
    exec dbo.create_column_setup;
    
    exec $(SchemaName).create_column @spec = N'{
        "table": "dbo.__sstr_cc_data",
        "name": "Total2",
        "computed": { "expression": "Qty * Price", "persisted": true }
    }';

    declare @err int = 0;
    begin try
        exec $(SchemaName).create_column @spec = N'{
            "table": "dbo.__sstr_cc_data",
            "name": "Total2",
            "computed": { "expression": "Qty + Price", "persisted": true }
        }';
    end try
    begin catch
        set @err = ERROR_NUMBER();
    end catch

    exec Assert.Equals @err, 50015;
end
go

create or alter procedure sstr.create_column_throws_on_forbidden_type_change
as
begin
    exec dbo.create_column_setup;
    
    exec $(SchemaName).create_column @spec = N'{
        "table": "dbo.__sstr_cc_tbl",
        "name": "Tmp",
        "type": "int"
    }';

    declare @err int = 0;
    begin try
        exec $(SchemaName).create_column @spec = N'{
            "table": "dbo.__sstr_cc_tbl",
            "name": "Tmp",
            "type": "varchar(50)"
        }';
    end try
    begin catch
        set @err = ERROR_NUMBER();
    end catch

    exec Assert.Equals @err, 50016;
end
go

create or alter procedure sstr.create_column_throws_on_narrowing_with_data
as
begin
    exec dbo.create_column_setup;
    
    exec $(SchemaName).create_column @spec = N'{
        "table": "dbo.__sstr_cc_data",
        "name": "Tmp",
        "type": "varchar(100)",
        "nullable": true
    }';

    insert dbo.__sstr_cc_data (Id, Qty, Price, Tmp)
    values (1, 10, 1.00, REPLICATE(N'x', 80));

    declare @err int = 0;
    begin try
        exec $(SchemaName).create_column @spec = N'{
            "table": "dbo.__sstr_cc_data",
            "name": "Tmp",
            "type": "varchar(50)",
            "nullable": true
        }';
    end try
    begin catch
        set @err = ERROR_NUMBER();
    end catch

    exec Assert.Equals @err, 50017;

    -- cleanup so the next test starts clean
    delete dbo.__sstr_cc_data where Id = 1;
end
go

create or alter procedure sstr.create_column_throws_on_not_null_with_nulls
as
begin
    exec dbo.create_column_setup;
    
    exec $(SchemaName).create_column @spec = N'{
        "table": "dbo.__sstr_cc_data",
        "name": "Tmp",
        "type": "int",
        "nullable": true
    }';

    insert dbo.__sstr_cc_data (Id, Qty, Price, Tmp)
    values (1, 10, 1.00, null);

    declare @err int = 0;
    begin try
        exec $(SchemaName).create_column @spec = N'{
            "table": "dbo.__sstr_cc_data",
            "name": "Tmp",
            "type": "int",
            "nullable": false
        }';
    end try
    begin catch
        set @err = ERROR_NUMBER();
    end catch

    exec Assert.Equals @err, 50017;

    delete dbo.__sstr_cc_data where Id = 1;
end
go