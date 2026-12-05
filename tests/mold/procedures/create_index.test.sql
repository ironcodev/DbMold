-- =============================================
-- Tests for $(SchemaName).create_index
-- =============================================

create or alter procedure dbo.create_index_setup
as
begin
    if object_id('dbo.__sstr_ci_tbl', 'U') is not null
        drop table dbo.__sstr_ci_tbl;

    create table dbo.__sstr_ci_tbl
    (
        Id        int           not null,
        Code      nvarchar(50)  null,
        Price     int           null,
        CreatedAt datetime2(0)  not null
    );
end
go

create or alter procedure dbo.create_index_teardown
as
begin
    if object_id('dbo.__sstr_ci_tbl', 'U') is not null
        drop table dbo.__sstr_ci_tbl;
end
go

-- 1. Creates a nonclustered index.
create or alter procedure sstr.create_index_should_create_nonclustered_index
as
begin
    exec dbo.create_index_setup;

    exec $(SchemaName).create_index @spec = N'{
        "name": "IX_ci_code",
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ "Code" ]
    }';

    declare @exists bit = $(SchemaName).index_exists(N'dbo.__sstr_ci_tbl', null, N'IX_ci_code');
    exec Assert.Equals @exists, 1;

    declare @is_unique bit =
        (select is_unique from sys.indexes
         where object_id = object_id('dbo.__sstr_ci_tbl') and name = N'IX_ci_code');
    exec Assert.Equals @is_unique, 0;

    exec dbo.create_index_teardown;
end
go

-- 2. Creates a unique index.
create or alter procedure sstr.create_index_should_create_unique_index
as
begin
    exec dbo.create_index_setup;

    exec $(SchemaName).create_index @spec = N'{
        "name": "UX_ci_id",
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ "Id" ],
        "unique": true
    }';

    declare @is_unique bit =
        (select is_unique from sys.indexes
         where object_id = object_id('dbo.__sstr_ci_tbl') and name = N'UX_ci_id');
    exec Assert.Equals @is_unique, 1;

    exec dbo.create_index_teardown;
end
go

-- 3. Creates a clustered index.
create or alter procedure sstr.create_index_should_create_clustered_index
as
begin
    exec dbo.create_index_setup;

    exec $(SchemaName).create_index @spec = N'{
        "name": "CIX_ci_id",
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ "Id" ],
        "clustered": true
    }';

    declare @type tinyint =
        (select [type] from sys.indexes
         where object_id = object_id('dbo.__sstr_ci_tbl') and name = N'CIX_ci_id');
    exec Assert.Equals @type, 1;

    exec dbo.create_index_teardown;
end
go

-- 4. Derives the default name when omitted.
create or alter procedure sstr.create_index_should_use_default_name
as
begin
    exec dbo.create_index_setup;

    exec $(SchemaName).create_index @spec = N'{
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ "Code" ]
    }';

    declare @exists bit = $(SchemaName).index_exists(N'dbo.__sstr_ci_tbl', null, N'IX___sstr_ci_tbl_Code');
    exec Assert.Equals @exists, 1;

    exec dbo.create_index_teardown;
end
go

-- 5. Adds INCLUDE columns.
create or alter procedure sstr.create_index_should_add_include_columns
as
begin
    exec dbo.create_index_setup;

    exec $(SchemaName).create_index @spec = N'{
        "name": "IX_ci_code",
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ "Code" ],
        "include": [ "Price" ]
    }';

    declare @included int =
    (
        select count(*)
        from sys.indexes i
        join sys.index_columns ic
          on ic.object_id = i.object_id and ic.index_id = i.index_id
        join sys.columns c
          on c.object_id = ic.object_id and c.column_id = ic.column_id
        where i.object_id = object_id('dbo.__sstr_ci_tbl')
          and i.name = N'IX_ci_code'
          and ic.is_included_column = 1
          and c.name = N'Price'
    );
    exec Assert.Equals @included, 1;

    exec dbo.create_index_teardown;
end
go

-- 6. Supports a descending key column.
create or alter procedure sstr.create_index_should_support_descending_key
as
begin
    exec dbo.create_index_setup;

    exec $(SchemaName).create_index @spec = N'{
        "name": "IX_ci_created",
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ { "name": "CreatedAt", "sort": "desc" } ]
    }';

    declare @is_desc bit =
    (
        select ic.is_descending_key
        from sys.indexes i
        join sys.index_columns ic
          on ic.object_id = i.object_id and ic.index_id = i.index_id
        join sys.columns c
          on c.object_id = ic.object_id and c.column_id = ic.column_id
        where i.object_id = object_id('dbo.__sstr_ci_tbl')
          and i.name = N'IX_ci_created'
          and c.name = N'CreatedAt'
    );
    exec Assert.Equals @is_desc, 1;

    exec dbo.create_index_teardown;
end
go

-- 7. Idempotent: re-running the same spec is a NO CHANGE.
create or alter procedure sstr.create_index_should_be_idempotent
as
begin
    exec dbo.create_index_setup;

    declare @idx_spec nvarchar(max) = N'{
        "name": "IX_ci_code",
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ "Code" ]
    }';

    exec $(SchemaName).create_index @spec = @idx_spec;

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_index @spec = @idx_spec;

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'NO CHANGE';
    drop table #r;

    declare @count int =
        (select count(*) from sys.indexes
         where object_id = object_id('dbo.__sstr_ci_tbl') and name = N'IX_ci_code');
    exec Assert.Equals @count, 1;

    exec dbo.create_index_teardown;
end
go

-- 8. Converges an existing index when the definition changes.
create or alter procedure sstr.create_index_should_converge_definition
as
begin
    exec dbo.create_index_setup;

    exec $(SchemaName).create_index @spec = N'{
        "name": "IX_ci_code",
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ "Code" ]
    }';

    exec $(SchemaName).create_index @spec = N'{
        "name": "IX_ci_code",
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ "Code" ],
        "unique": true
    }';

    declare @is_unique bit =
        (select is_unique from sys.indexes
         where object_id = object_id('dbo.__sstr_ci_tbl') and name = N'IX_ci_code');
    exec Assert.Equals @is_unique, 1;

    declare @count int =
        (select count(*) from sys.indexes
         where object_id = object_id('dbo.__sstr_ci_tbl') and name = N'IX_ci_code');
    exec Assert.Equals @count, 1;

    exec dbo.create_index_teardown;
end
go

-- 9. "rebuild": true forces a rebuild even when nothing changed.
create or alter procedure sstr.create_index_should_force_rebuild
as
begin
    exec dbo.create_index_setup;

    declare @idx_spec nvarchar(max) = N'{
        "name": "IX_ci_code",
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ "Code" ]
    }';

    exec $(SchemaName).create_index @spec = @idx_spec;

    declare @rebuild_spec nvarchar(max) = N'{
        "name": "IX_ci_code",
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ "Code" ],
        "rebuild": true
    }';

    create table #r (status nvarchar(20), detail nvarchar(max));
    insert #r exec $(SchemaName).create_index @spec = @rebuild_spec;

    declare @status nvarchar(20) = (select status from #r);
    exec Assert.Equals @status, N'ALTERED';
    drop table #r;

    exec dbo.create_index_teardown;
end
go

-- 10. Missing table -> error.
create or alter procedure sstr.create_index_should_error_for_missing_table
as
begin
    declare @caught bit = 0;
    begin try
        exec $(SchemaName).create_index @spec = N'{
            "name": "IX_ci_code",
            "table": "dbo.__sstr_no_such_table",
            "columns": [ "Code" ]
        }';
    end try
    begin catch
        set @caught = 1;
    end catch
    exec Assert.Equals @caught, 1;
end
go

-- 11. "include" with a clustered index -> error.
create or alter procedure sstr.create_index_should_error_include_with_clustered
as
begin
    exec dbo.create_index_setup;

    declare @caught bit = 0;
    begin try
        exec $(SchemaName).create_index @spec = N'{
            "name": "CIX_ci_id",
            "table": "dbo.__sstr_ci_tbl",
            "columns": [ "Id" ],
            "clustered": true,
            "include": [ "Price" ]
        }';
    end try
    begin catch
        set @caught = 1;
    end catch
    exec Assert.Equals @caught, 1;

    exec dbo.create_index_teardown;
end
go

-- 12. "ignore_dup_key" without "unique" -> error.
create or alter procedure sstr.create_index_should_error_ignore_dup_key_without_unique
as
begin
    exec dbo.create_index_setup;

    declare @caught bit = 0;
    begin try
        exec $(SchemaName).create_index @spec = N'{
            "name": "IX_ci_code",
            "table": "dbo.__sstr_ci_tbl",
            "columns": [ "Code" ],
            "options": { "ignore_dup_key": true }
        }';
    end try
    begin catch
        set @caught = 1;
    end catch
    exec Assert.Equals @caught, 1;

    exec dbo.create_index_teardown;
end
go

-- 13. Invalid data_compression -> error.
create or alter procedure sstr.create_index_should_error_invalid_compression
as
begin
    exec dbo.create_index_setup;

    declare @caught bit = 0;
    begin try
        exec $(SchemaName).create_index @spec = N'{
            "name": "IX_ci_code",
            "table": "dbo.__sstr_ci_tbl",
            "columns": [ "Code" ],
            "options": { "data_compression": "BOGUS" }
        }';
    end try
    begin catch
        set @caught = 1;
    end catch
    exec Assert.Equals @caught, 1;

    exec dbo.create_index_teardown;
end
go

-- 14. Accepts an object-form column with an explicit ascending sort.
create or alter procedure sstr.create_index_should_accept_object_form_column
as
begin
    exec dbo.create_index_setup;

    exec $(SchemaName).create_index @spec = N'{
        "name": "IX_ci_price",
        "table": "dbo.__sstr_ci_tbl",
        "columns": [ { "name": "Price", "sort": "asc" } ]
    }';

    declare @exists bit = $(SchemaName).index_exists(N'dbo.__sstr_ci_tbl', null, N'IX_ci_price');
    exec Assert.Equals @exists, 1;

    exec dbo.create_index_teardown;
end
go

-- 15. Invalid sort order -> error.
create or alter procedure sstr.create_index_should_error_for_invalid_sort
as
begin
    exec dbo.create_index_setup;

    declare @caught bit = 0;
    begin try
        exec $(SchemaName).create_index @spec = N'{
            "name": "IX_ci_price",
            "table": "dbo.__sstr_ci_tbl",
            "columns": [ { "name": "Price", "sort": "bogus" } ]
        }';
    end try
    begin catch
        set @caught = 1;
    end catch
    exec Assert.Equals @caught, 1;

    exec dbo.create_index_teardown;
end
go
