set ansi_nulls on
go
set quoted_identifier on
go
/*
example:

select dbo.type_info('int')
--
-- Depends on:
--      $(SchemaName).parse_type
*/
create or alter function dbo.type_info
(
	@type nvarchar(4000)
)
returns table
as
return
(
    select pt.*
    from $(SchemaName).parse_type(@type) as pt
);

go
