create or alter function $(SchemaName).has_primary_key(@table $(SchemaName).object_name)
returns bit
as
begin
    return case when exists (select 1 from $(SchemaName).column_info(@table) where is_primary_key = 1) then 1 else 0 end;
end;
go

create or alter function $(SchemaName).has_pk(@table $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).has_primary_key(@table);
end;
go

create or alter function $(SchemaName).has_columns(@table $(SchemaName).object_name, @filter varchar(200))
returns bit
as
begin
    return case when exists
    (
        select 1 from $(SchemaName).col_filter(@table, @filter)
    ) then 1 else 0 end;
end;
go

create or alter function $(SchemaName).has_cols(@table $(SchemaName).object_name, @filter varchar(200))
returns bit
as
begin
    return $(SchemaName).has_columns(@table, @filter);
end
go

create or alter function $(SchemaName).has_identity(@table $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).has_columns(@table, N'{ "identity": true }');
end;
go

create or alter function $(SchemaName).has_filestream(@table $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).has_columns(@table, N'{ "filestream": true }');
end;
go

create or alter function $(SchemaName).has_xml(@table $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).has_columns(@table, N'{ "xml": true }');
end;
go

create or alter function $(SchemaName).has_sparse(@table $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).has_columns(@table, N'{ "sparse": true }');
end;
go

create or alter function $(SchemaName).has_persisted(@table $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).has_columns(@table, N'{ "persisted": true }');
end;
go

create or alter function $(SchemaName).has_rowguid(@table $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).has_columns(@table, N'{ "rowguid": true }');
end;
go

create or alter function $(SchemaName).has_col_type(@table $(SchemaName).object_name, @type nvarchar(517))
returns bit
as
begin
    return $(SchemaName).has_columns(@table, N'{ "type": ' + isnull(@type, 'null') + ' }');
end;
go

create or alter function $(SchemaName).has_user_defined_type(@table $(SchemaName).object_name)
returns bit
as
begin
    return case when exists (select 1 from $(SchemaName).column_info(@table) where has_user_defined_type = 1) then 1 else 0 end;
end;
go

create or alter function $(SchemaName).has_udt(@table $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).has_user_defined_type(@table);
end;
go


create or alter function $(SchemaName).table_summary(@table $(SchemaName).object_name)
returns table
as
    return
    (
        select * from $(SchemaName).column_summary(@table)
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
    return (select * from $(SchemaName).table_foreign_keys(@table, @dir));
go

create or alter function $(SchemaName).table_constraints(@table $(SchemaName).object_name, @type varchar(200) = 'All')
returns table
as
    return
    (
        select * from $(SchemaName).column_constraints(@table, @type)
    );
go

create or alter function $(SchemaName).table_default_constraints(@table $(SchemaName).object_name)
returns table
as
    return
    (
        select * from $(SchemaName).column_constraints(@table, 'D')
    );
go

create or alter function $(SchemaName).table_defs(@table $(SchemaName).object_name)
returns table
as
    return
    (
        select * from $(SchemaName).table_default_constraints(@table)
    );
go

create or alter function $(SchemaName).table_check_constraints(@table $(SchemaName).object_name)
returns table
as
    return
    (
        select * from $(SchemaName).column_constraints(@table, 'CC')
    );
go

create or alter function $(SchemaName).table_ccs(@table $(SchemaName).object_name)
returns table
as
    return
    (
        select * from $(SchemaName).table_check_constraints(@table)
    );
go

create or alter function $(SchemaName).table_unique_constraints(@table $(SchemaName).object_name)
returns table
as
    return
    (
        select * from $(SchemaName).column_constraints(@table, 'UC')
    );
go



create or alter function $(SchemaName).table_ucs(@table $(SchemaName).object_name)
returns table
as
    return
    (
        select * from $(SchemaName).table_unique_constraints(@table)
    );
go
