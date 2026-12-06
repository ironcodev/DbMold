set nocount on;
go
create or alter procedure dbo.__guard_probe
    @spec nvarchar(max)
as
begin
    select @spec as spec_value, len(@spec) as spec_len, isjson(@spec) as is_json;
    if @spec is null or isjson(@spec) <> 1
        throw 50000, N'invalid', 1;
    select 'after' as a;
end
go
exec dbo.__guard_probe @spec = N'{ not valid json';
go
