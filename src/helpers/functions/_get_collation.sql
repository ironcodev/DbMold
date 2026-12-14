create or alter function $(SchemaName)._get_collation(@collation sysname, @default_collation sysname)
returns @result table
([name] sysname null, [valid] bit)
as
begin
    declare @c sysname = isnull(trim(@collation), N'');

    if @c = 'cs'
        set @c = 'cs-as'
    else
    if @c = 'ci'
        set @c = 'ci-ai'
    
    declare @name sysname

    if datalength(@c) > 0
        select @name = [name]
        from $(SchemaName)._collation_map()
        where [name] = @c or [short_name] = @c
    else
        set @name = isnull(@default_collation, N'Latin1_General_100_CI_AS_SC');
    
    insert into @result
    values (@name, case when @name is null then 0 else 1 end)
    
    return;
end
go