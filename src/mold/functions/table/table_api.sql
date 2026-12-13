create or alter function $(SchemaName).has_primary_key(@name $(SchemaName).object_name)
returns bit
as
begin
    return case when exists (select 1 from $(SchemaName).column_info(@name) where is_primary_key = 1) then 1 else 0 end;
end;
go

create or alter function $(SchemaName).has_pk(@name $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).has_primary_key(@name);
end;
go

create or alter function $(SchemaName).has_columns(@name $(SchemaName).object_name, @filter varchar(200))
returns bit
as
begin
    return case when exists
    (
        select 1 from $(SchemaName).col_filter(@name, @filter)
    ) then 1 else 0 end;
end;
go

create or alter function $(SchemaName).has_cols(@name $(SchemaName).object_name, @filter varchar(200))
returns bit
as
begin
    return $(SchemaName).has_columns(@name, @filter);
end
go

create or alter function $(SchemaName).has_identity(@name $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).has_columns(@name, N'{ "identity": true }');
end;
go

create or alter function $(SchemaName).has_filestream(@name $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).has_columns(@name, N'{ "filestream": true }');
end;
go

create or alter function $(SchemaName).has_xml(@name $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).has_columns(@name, N'{ "xml": true }');
end;
go

create or alter function $(SchemaName).has_sparse(@name $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).has_columns(@name, N'{ "sparse": true }');
end;
go

create or alter function $(SchemaName).has_persisted(@name $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).has_columns(@name, N'{ "persisted": true }');
end;
go

create or alter function $(SchemaName).has_rowguid(@name $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).has_columns(@name, N'{ "rowguid": true }');
end;
go

create or alter function $(SchemaName).has_col_of_type(@name $(SchemaName).object_name, @type nvarchar(517))
returns bit
as
begin
    return $(SchemaName).has_columns(@name, N'{ "type": ' + isnull(@type, '') + ' }');
end;
go

create or alter function $(SchemaName).table_summary(@name $(SchemaName).object_name)
returns table
as
    return
    (
        select * from $(SchemaName).column_summary(@name)
    );
go

create or alter function $(SchemaName).table_foreign_keys
(
    @table $(SchemaName).object_name,
    @dir    varchar(8)
)
returns table
as
    return (select * from $(SchemaName).column_foreign_keys(@table, @dir));
go

create or alter function $(SchemaName).table_fks
(
    @table $(SchemaName).object_name,
    @dir    varchar(8)
)
returns table
as
    return (select * from $(SchemaName).column_foreign_keys(@table, @dir));
go

create or alter function $(SchemaName).table_constraints(@name $(SchemaName).object_name, @type varchar(200) = 'All')
returns table
as
    return
    (
        select * from $(SchemaName).column_constraints(@name, @type)
    );
go

create or alter function $(SchemaName).table_default_constraints(@name $(SchemaName).object_name)
returns table
as
    return
    (
        select * from $(SchemaName).column_constraints(@name, 'D')
    );
go

create or alter function $(SchemaName).table_check_constraints(@name $(SchemaName).object_name)
returns table
as
    return
    (
        select * from $(SchemaName).column_constraints(@name, 'CC')
    );
go