-- =============================================
-- $(SchemaName).has_foreign_key
-- =============================================
-- Returns bit
-- checks whether a column involves in a foreign key or not.
-- it expects a single column
-- for exmaple if UserRoles has a fk on UserId and RoleId
-- $(SchemaName).has_foreign_key('UserRoles.UserId') will return 1
--
-- Notes:
--   - does not support temp tables.
--
-- Dependens on:
--      $(SchemaName).column_foreign_keys
-- =============================================
create or alter function $(SchemaName).has_foreign_key(@table_or_column_name $(SchemaName).object_name, @dir varchar(8))
returns bit
as
begin
    return (
        case when exists
            (
                select 1
                from $(SchemaName).column_foreign_keys(@table_or_column_name, @dir) cfk
            )
        then 1 else 0 end
    );
end;
go

create or alter function $(SchemaName).has_fk(@table_or_column_name $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).has_foreign_key(@table_or_column_name, null);
end;
go

create or alter function $(SchemaName).has_fk_out(@table_or_column_name $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).has_foreign_key(@table_or_column_name, 'out');
end;
go

create or alter function $(SchemaName).has_fk_in(@table_or_column_name $(SchemaName).object_name)
returns bit
as
begin
    return $(SchemaName).has_foreign_key(@table_or_column_name, 'in');
end;
go

