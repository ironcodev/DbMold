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
create or alter function $(SchemaName).type_info
(
	@type nvarchar(150)
)
returns table
as
return
(
    select u.* from $(SchemaName).parse_type(@type) as u
);

go
