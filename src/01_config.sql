create or alter proc $(SchemaName).set_config(@key nvarchar(150), @value nvarchar(max))
as
begin
    set nocount on;

    set @key = trim(isnull(@key, ''))

    if @key = ''
        raiserror('$(SchemaName) set config: key is required', 16, 1)

    if not exists (select 1 from $(SchemaName).config where [key] = @key)
        insert into $(SchemaName).config([key], [value])
        values (@key, @value)
    else
        update $(SchemaName).config set [value] = @value where [key] = @key
end
go

create or alter function $(SchemaName).get_config(@key nvarchar(150))
returns nvarchar(max)
as
begin
    return (select [value] from $(SchemaName).config where [key] = @key)
end
go

-- ================== compare collations ===================
declare @collations nvarchar(max) =
    N'Latin1_General_100_CS_AS_SC:cs-as,' +
    N'Latin1_General_100_CI_AS_SC:ci-as,' +
    N'Latin1_General_100_CS_AI_SC:cs-ai,' +
    N'Latin1_General_100_CI_AI_SC:ci-ai,' +
    N'Latin1_General_100_BIN2:bin,' +
    N'Latin1_General_100_BIN2:bin-ci'

exec $(SchemaName).set_config 'compare-collations', @collations

go
