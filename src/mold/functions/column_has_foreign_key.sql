-- =============================================
-- $(SchemaName).column_has_foreign_key
-- =============================================
-- Returns bit
-- checks whether a column involves in a foreign key or not.
-- it expects a single column
-- for exmaple if UserRoles has a fk on UserId and RoleId
-- $(SchemaName).column_has_foreign_key('UserRoles.UserId') will return 1
--
-- Notes:
--   - does not support temp tables.
--
-- Dependens on:
--      $(SchemaName).column_foreign_keys
--      $(SchemaName).parse_column_name
-- =============================================
create or alter function $(SchemaName).column_has_foreign_key(@column $(SchemaName).object_name)
returns bit
as
begin
    return
    case when exists
        (
            select 1
            from $(SchemaName).column_foreign_keys(@column, 'out') cfk
                inner join $(SchemaName).parse_column_name(@column) pcn on
                        cfk.[child_schema]    = pcn.[schema]
                    and cfk.[child_table]     = pcn.[table]
                    and cfk.[child_column]    = pcn.[column]
        )
    then 1 else 0 end;
end;
go