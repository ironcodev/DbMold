create or alter function $(SchemaName).column_check_constraints
(
    @column $(SchemaName).object_name
)
returns table
as
return
(
    select
        constraint_name     ,
        constraint_object_id,
        definition          ,
        create_date         ,
        modify_date         ,
        ms_shipped          ,
        published           ,
        schema_published    ,
        disabled            ,
        not_for_replication ,
        not_trusted         ,
        uses_db_collation   ,
        system_named
    from    $(SchemaName).column_constraints(@column, 'CC')
);
go
create or alter function $(SchemaName).col_ccs
(
    @column $(SchemaName).object_name
)
returns table
as
    return (select * from $(SchemaName).column_check_constraints(@column));
go
