if not exists (select 1 from sys.schemas where name = N'$(SchemaName)')
    exec(N'create schema [$(SchemaName)]');
go
if '$(SchemaName)' = 'mold' and not exists (select 1 from sys.tables where name = 'config' and schema_id = schema_id('$(SchemaName)'))
    create table $(SchemaName).config([key] varchar(100) PRIMARY KEY, [value] nvarchar(1000));
go

if not exists (select 1 from sys.types where name = 'object_name' and schema_id = schema_id('$(SchemaName)'))
    create type $(SchemaName).object_name from nvarchar(1035); -- 4 * 258 (return type of quotename) + 3 (dots)

go
