create or alter function $(SchemaName).has_incoming_foreign_key(@name $(SchemaName).object_name)
returns bit
as
begin
    return case when exists (select 1 from $(SchemaName).column_foreign_keys(@name, 'in')) then 1 else 0 end;
end;
go

create or alter function $(SchemaName).has_outgoing_foreign_key(@name $(SchemaName).object_name)
returns bit
as
begin
    return case when exists (select 1 from $(SchemaName).column_foreign_keys(@name, 'out')) then 1 else 0 end;
end;
go

create or alter function $(SchemaName).has_primary_key(@name $(SchemaName).object_name)
returns bit
as
begin
    return case when exists (select 1 from $(SchemaName).column_info(@name) where is_primary_key = 1) then 1 else 0 end;
end;
go

create or alter function $(SchemaName).has_identity(@name $(SchemaName).object_name)
returns bit
as
begin
    return case when exists (select 1 from $(SchemaName).column_info(@name) where is_identity = 1) then 1 else 0 end;
end;
go

create or alter function $(SchemaName).has_filestream(@name $(SchemaName).object_name)
returns bit
as
begin
    return case when exists (select 1 from $(SchemaName).column_info(@name) where is_filestream = 1) then 1 else 0 end;
end;
go

create or alter function $(SchemaName).has_xml(@name $(SchemaName).object_name)
returns bit
as
begin
    return case when exists (select 1 from $(SchemaName).column_info(@name) where is_xml = 1) then 1 else 0 end;
end;
go

create or alter function $(SchemaName).has_computed_columns(@name $(SchemaName).object_name)
returns bit
as
begin
    return case when exists (select 1 from $(SchemaName).column_info(@name) where is_computed = 1) then 1 else 0 end;
end;
go

create or alter function $(SchemaName).has_sparse_columns(@name $(SchemaName).object_name)
returns bit
as
begin
    return case when exists (select 1 from $(SchemaName).column_info(@name) where is_sparse = 1) then 1 else 0 end;
end;
go

create or alter function $(SchemaName).has_persisted_columns(@name $(SchemaName).object_name)
returns bit
as
begin
    return case when exists (select 1 from $(SchemaName).column_info(@name) where is_persisted = 1) then 1 else 0 end;
end;
go

create or alter function $(SchemaName).has_column_of_type(@name $(SchemaName).object_name, @type sysname)
returns bit
as
begin
    return case when exists (select 1 from $(SchemaName).column_info(@name) where type_name = @type) then 1 else 0 end;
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