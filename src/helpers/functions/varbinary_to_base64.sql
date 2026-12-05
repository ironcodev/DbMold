set ansi_nulls on;
go

set quoted_identifier on;
go
-- =============================================
-- $(SchemaName).varbinary_to_base64
-- =============================================
-- Encodes varbinary to a base64 string.
--
-- Examples:
--   varbinary_to_base64(0x68656C6C6F) -> N'aGVsbG8='
--   varbinary_to_base64(0x)           -> N''
--   varbinary_to_base64(null)         -> null
-- =============================================
create or alter function [$(SchemaName)].[varbinary_to_base64]
(
	 @Value		varbinary(max)
) 
returns varchar(max)
as
begin
	if @value is null return null;

    return cast(N'' as xml).value('xs:base64Binary(sql:variable("@value"))', 'nvarchar(max)');
end
go