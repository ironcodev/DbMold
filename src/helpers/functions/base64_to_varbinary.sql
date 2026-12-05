set ansi_nulls on
go

set quoted_identifier on
go
-- =============================================
-- $(SchemaName).base64_to_varbinary
-- =============================================
-- Decodes a base64 string to varbinary.
--
-- Examples:
--   base64_to_varbinary(N'aGVsbG8=') -> 0x68656C6C6F
--   base64_to_varbinary(N'')         -> 0x
--   base64_to_varbinary(null)        -> null
-- =============================================
create or alter function [$(SchemaName)].[base64_to_varbinary]
(
	 @s		varchar(max)
) 
returns varbinary(max)
as
begin
	if @s is null return null;

    -- SQL Server 2022+: return cast(N'' as xml).value('xs:base64Binary(sql:variable("@s"))', 'varbinary(max)');
    return cast(N'' as xml).value('xs:base64Binary(sql:variable("@s"))', 'varbinary(max)');
end

go