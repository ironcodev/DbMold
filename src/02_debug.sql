
/*
    debugging levels:
        query  , q :  dynamic queries
        nquery , qn:  nested queries
        dquery , qd:  deep queries
        lquery , ql:  loop queries
        vars   , v :  local variables
        dvars  , vd:  deep variables
        lvars  , vl:  loop variables
        debug  , d :  debug
        log    , l :  log
        warning, w :  warnings
        trace  , t :  trace
        errors , e :  show error_message()
        result , r :  results
        config , c :  configs
        setting, s :  settings
        procedure,p:  procedures
        all   , * :  everything
*/
create or alter function $(SchemaName)._debug_map()
returns table
as
    return
    (
        select 'query'      as category, 'q'    as code, 'dynamic queries' as description
        union all
        select 'nquery'     as category, 'qn'   as code, 'nested queries' as description
        union all
        select 'dquery'     as category, 'qd'   as code, 'deep queries' as description
        union all
        select 'lquery'     as category, 'ql'   as code, 'loop queries' as description
        union all
        select 'vars'       as category, 'v'    as code, 'local variables' as description
        union all
        select 'dvars'      as category, 'vd'   as code, 'deep variables' as description
        union all
        select 'lvars'      as category, 'vl'   as code, 'loop variables' as description
        union all
        select 'debug'      as category, 'd'    as code, 'debug' as description
        union all
        select 'log'        as category, 'l'    as code, 'log' as description
        union all
        select 'warning'    as category, 'w'    as code, 'warnings' as description
        union all
        select 'trace'      as category, 't'    as code, 'trace' as description
        union all
        select 'errors'     as category, 'e'    as code, 'show error_message()' as description
        union all
        select 'result'     as category, 'r'    as code, 'results' as description
        union all
        select 'config'     as category, 'c'    as code, 'configs' as description
        union all
        select 'setting'    as category, 's'    as code, 'settings' as description
        union all
        select 'procedure'  as category, 'p'    as code, 'procedures' as description
        union all
        select 'all'        as category, '*'    as code, 'everything' as description
    );
go

create or alter proc $(SchemaName).set_debugging(@category varchar(50), @value bit = null)
as
begin
    set nocount on;

    if @category = '*'
        set @category = 'all'

    set @category = 'debug.' + @category
    set @value = isnull(cast(@value as varchar(1)), '0')

    exec $(SchemaName).set_config @category, @value
end
go

create or alter proc $(SchemaName).enable_debugging(@category varchar(50))
as
begin
    set nocount on;

    exec $(SchemaName).set_debugging @category, 1
end
go

create or alter proc $(SchemaName).disable_debugging(@category varchar(50))
as
begin
    set nocount on;

    exec $(SchemaName).set_debugging @category, 0
end
go

create or alter function $(SchemaName).get_debugging(@category varchar(50))
returns bit
as
begin
    declare @result bit

    if @category = '*'
        set @category = 'all'

    set @category = 'debug.' + @category

    set @result = case when $(SchemaName).get_config(@category) = '1' then 1 else 0 end

    return @result
end
go

create or alter function $(SchemaName).is_debugging(@category varchar(500)) returns bit
as
begin
    return (case when exists
    (
        select 1 from string_split(@category, ',')
        where $(SchemaName).get_debugging([value]) = 1
    ) or $(SchemaName).get_debugging('all') = 1 then 1 else 0 end)
end
go

create or alter procedure $(SchemaName).print_if
(
    @category varchar(500),
    @data nvarchar(max) = null
)
as
begin
    set nocount on

    if $(SchemaName).is_debugging(@category) = 1
        exec $(SchemaName).printl @data
end
go
