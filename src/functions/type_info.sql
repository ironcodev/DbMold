SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
/*
example:

select dbo.type_info('int')

*/
create or alter function dbo.type_info
(
	@type nvarchar(4000)
)
RETURNS TABLE
as
RETURN
(
    SELECT pt.*
    FROM $(SchemaName).parse_type(@name) AS pt
);

GO

----------------------------------------------------------------------------------------------------
