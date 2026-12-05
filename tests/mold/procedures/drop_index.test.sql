-- =============================================
-- Tests for $(SchemaName).drop_index
-- =============================================

create or alter procedure dbo.drop_index_setup
as
begin
    if object_id('dbo.__sstr_di_tbl2', 'U') is not null
        drop table dbo.__sstr_di_tbl2;
    if object_id('dbo.__sstr_di_tbl1', 'U') is not null
        drop table dbo.__sstr_di_tbl1;

    create table dbo.__sstr_di_tbl1
    (
        Id    int          not null constraint PK___sstr_di_tbl1 PRIMARY KEY,
        Code  nvarchar(50) null,
        Price int          null
    );

    create UNIQUE NONCLUSTERED index UX_di_code  on dbo.__sstr_di_tbl1 (Code);
    create NONCLUSTERED index IX_di_price on dbo.__sstr_di_tbl1 (Price DESC);
    create NONCLUSTERED index IX_dup       on dbo.__sstr_di_tbl1 (Price);

    create table dbo.__sstr_di_tbl2
    (
        Id    int          not null,
        Code  nvarchar(50) null
    );

    create NONCLUSTERED index IX_dup on dbo.__sstr_di_tbl2 (Code);
end
go

create or alter procedure dbo.drop_index_teardown
as
begin
    if object_id('dbo.__sstr_di_tbl2', 'U') is not null
        drop table dbo.__sstr_di_tbl2;
    if object_id('dbo.__sstr_di_tbl1', 'U') is not null
        drop table dbo.__sstr_di_tbl1;
end
go

-- 1. Drops by name + table.
create or alter procedure sstr.drop_index_should_drop_by_name_and_table
as
begin
    exec dbo.drop_index_setup;

    exec $(SchemaName).drop_index @spec = N'{
        "name": "IX_di_price",
        "table": "dbo.__sstr_di_tbl1"
    }';

    declare @gone bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', null, N'IX_di_price');
    exec Assert.Equals @gone, 0;

    declare @kept bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', null, N'UX_di_code');
    exec Assert.Equals @kept, 1;

    exec dbo.drop_index_teardown;
end
go

-- 2. Drops by name only when the name is unique.
create or alter procedure sstr.drop_index_should_drop_by_name_only_when_unique
as
begin
    exec dbo.drop_index_setup;

    exec $(SchemaName).drop_index @spec = N'{ "name": "UX_di_code" }';

    declare @gone bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', null, N'UX_di_code');
    exec Assert.Equals @gone, 0;

    exec dbo.drop_index_teardown;
end
go

-- 3. Name only + multiple matches -> error.
create or alter procedure sstr.drop_index_should_error_when_name_only_is_ambiguous
as
begin
    exec dbo.drop_index_setup;

    declare @caught bit = 0;
    begin try
        exec $(SchemaName).drop_index @spec = N'{ "name": "IX_dup" }';
    end try
    begin catch
        set @caught = 1;
    end catch
    exec Assert.Equals @caught, 1;

    exec dbo.drop_index_teardown;
end
go

-- 4. Name + table disambiguates a shared name.
create or alter procedure sstr.drop_index_should_disambiguate_with_table
as
begin
    exec dbo.drop_index_setup;

    exec $(SchemaName).drop_index @spec = N'{
        "name": "IX_dup",
        "table": "dbo.__sstr_di_tbl2"
    }';

    declare @dropped bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl2', null, N'IX_dup');
    exec Assert.Equals @dropped, 0;

    declare @kept bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', null, N'IX_dup');
    exec Assert.Equals @kept, 1;

    exec dbo.drop_index_teardown;
end
go

-- 5. Name + table when the index is missing -> silent no-op.
create or alter procedure sstr.drop_index_should_be_noop_when_index_missing
as
begin
    exec dbo.drop_index_setup;

    exec $(SchemaName).drop_index @spec = N'{
        "name": "IX_no_such",
        "table": "dbo.__sstr_di_tbl1"
    }';

    -- Reaching here proves no error was thrown.
    declare @kept bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', null, N'UX_di_code');
    exec Assert.Equals @kept, 1;

    exec dbo.drop_index_teardown;
end
go

-- 6. Name only when the name is missing -> silent no-op.
create or alter procedure sstr.drop_index_should_be_noop_when_name_missing
as
begin
    exec dbo.drop_index_setup;

    exec $(SchemaName).drop_index @spec = N'{ "name": "IX_no_such" }';

    declare @kept bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', null, N'UX_di_code');
    exec Assert.Equals @kept, 1;

    exec dbo.drop_index_teardown;
end
go

-- 7. Drops by table + columns.
create or alter procedure sstr.drop_index_should_drop_by_columns
as
begin
    exec dbo.drop_index_setup;

    exec $(SchemaName).drop_index @spec = N'{
        "table": "dbo.__sstr_di_tbl1",
        "columns": [ { "name": "Price", "sort": "desc" } ]
    }';

    declare @gone bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', null, N'IX_di_price');
    exec Assert.Equals @gone, 0;

    declare @kept bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', null, N'IX_dup');
    exec Assert.Equals @kept, 1;

    exec dbo.drop_index_teardown;
end
go

-- 8. Columns with no matching index -> silent no-op.
create or alter procedure sstr.drop_index_should_be_noop_when_columns_do_not_match
as
begin
    exec dbo.drop_index_setup;

    exec $(SchemaName).drop_index @spec = N'{
        "table": "dbo.__sstr_di_tbl1",
        "columns": [ "NoSuchColumn" ]
    }';

    declare @kept bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', null, N'UX_di_code');
    exec Assert.Equals @kept, 1;

    exec dbo.drop_index_teardown;
end
go

-- 9. Refuses to drop a primary-key backing index.
create or alter procedure sstr.drop_index_should_refuse_primary_key
as
begin
    exec dbo.drop_index_setup;

    declare @caught bit = 0;
    begin try
        exec $(SchemaName).drop_index @spec = N'{
            "name": "PK___sstr_di_tbl1",
            "table": "dbo.__sstr_di_tbl1"
        }';
    end try
    begin catch
        set @caught = 1;
    end catch
    exec Assert.Equals @caught, 1;

    exec dbo.drop_index_teardown;
end
go

-- 10. Neither name nor columns -> error.
create or alter procedure sstr.drop_index_should_error_when_neither_name_nor_columns
as
begin
    declare @caught bit = 0;
    begin try
        exec $(SchemaName).drop_index @spec = N'{}';
    end try
    begin catch
        set @caught = 1;
    end catch
    exec Assert.Equals @caught, 1;
end
go

-- 11. Columns without table -> error.
create or alter procedure sstr.drop_index_should_error_when_columns_without_table
as
begin
    declare @caught bit = 0;
    begin try
        exec $(SchemaName).drop_index @spec = N'{ "columns": [ "Code" ] }';
    end try
    begin catch
        set @caught = 1;
    end catch
    exec Assert.Equals @caught, 1;
end
go

-- 12. Name and columns together -> error.
create or alter procedure sstr.drop_index_should_error_when_name_and_columns
as
begin
    declare @caught bit = 0;
    begin try
        exec $(SchemaName).drop_index @spec = N'{
            "name": "IX_di_price",
            "table": "dbo.__sstr_di_tbl1",
            "columns": [ "Price" ]
        }';
    end try
    begin catch
        set @caught = 1;
    end catch
    exec Assert.Equals @caught, 1;
end
go

-- 13. Dry run does not drop.
create or alter procedure sstr.drop_index_should_dry_run_without_dropping
as
begin
    exec dbo.drop_index_setup;

    exec $(SchemaName).drop_index @spec = N'{
        "name": "UX_di_code",
        "table": "dbo.__sstr_di_tbl1",
        "dryRun": true
    }';

    declare @still_there bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', null, N'UX_di_code');
    exec Assert.Equals @still_there, 1;

    exec dbo.drop_index_teardown;
end
go

-- 14. forceDrop: true drops a primary key.
create or alter procedure sstr.drop_index_should_force_drop_primary_key
as
begin
    exec dbo.drop_index_setup;

    exec $(SchemaName).drop_index @spec = N'{
        "name": "PK___sstr_di_tbl1",
        "table": "dbo.__sstr_di_tbl1",
        "forceDrop": true
    }';

    declare @gone bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', null, N'PK___sstr_di_tbl1');
    exec Assert.Equals @gone, 0;

    exec dbo.drop_index_teardown;
end
go

-- 15. forceDrop: true drops a unique constraint.
create or alter procedure sstr.drop_index_should_force_drop_unique_constraint
as
begin
    exec dbo.drop_index_setup;

    alter table dbo.__sstr_di_tbl1 ADD constraint UQ___sstr_di_tbl1_Price UNIQUE (Price);

    exec $(SchemaName).drop_index @spec = N'{
        "name": "UQ___sstr_di_tbl1_Price",
        "table": "dbo.__sstr_di_tbl1",
        "forceDrop": true
    }';

    declare @gone bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', null, N'UQ___sstr_di_tbl1_Price');
    exec Assert.Equals @gone, 0;

    exec dbo.drop_index_teardown;
end
go

-- 16. Columns matching a PK with forceDrop: false -> refused.
create or alter procedure sstr.drop_index_should_refuse_pk_by_columns
as
begin
    exec dbo.drop_index_setup;

    declare @caught bit = 0;
    begin try
        exec $(SchemaName).drop_index @spec = N'{
            "table": "dbo.__sstr_di_tbl1",
            "columns": [ "Id" ]
        }';
    end try
    begin catch
        set @caught = 1;
    end catch
    exec Assert.Equals @caught, 1;

    exec dbo.drop_index_teardown;
end
go

-- 17. Columns matching a PK with forceDrop: true -> dropped.
create or alter procedure sstr.drop_index_should_force_drop_pk_by_columns
as
begin
    exec dbo.drop_index_setup;

    exec $(SchemaName).drop_index @spec = N'{
        "table": "dbo.__sstr_di_tbl1",
        "columns": [ "Id" ],
        "forceDrop": true
    }';

    declare @gone bit = $(SchemaName).index_exists(N'dbo.__sstr_di_tbl1', null, N'PK___sstr_di_tbl1');
    exec Assert.Equals @gone, 0;

    exec dbo.drop_index_teardown;
end
go

-- 18. Columns matching both a PK and a plain index -> ambiguous error.
create or alter procedure sstr.drop_index_should_error_when_columns_match_multiple
as
begin
    exec dbo.drop_index_setup;

    create NONCLUSTERED index IX_di_id on dbo.__sstr_di_tbl1 (Id);

    declare @caught bit = 0;
    begin try
        exec $(SchemaName).drop_index @spec = N'{
            "table": "dbo.__sstr_di_tbl1",
            "columns": [ "Id" ]
        }';
    end try
    begin catch
        set @caught = 1;
    end catch
    exec Assert.Equals @caught, 1;

    exec dbo.drop_index_teardown;
end
go

-- 19. Invalid sort order -> error.
create or alter procedure sstr.drop_index_should_error_for_invalid_sort
as
begin
    exec dbo.drop_index_setup;

    declare @caught bit = 0;
    begin try
        exec $(SchemaName).drop_index @spec = N'{
            "table": "dbo.__sstr_di_tbl1",
            "columns": [ { "name": "Price", "sort": "bogus" } ]
        }';
    end try
    begin catch
        set @caught = 1;
    end catch
    exec Assert.Equals @caught, 1;

    exec dbo.drop_index_teardown;
end
go
