create or alter function $(SchemaName).foreign_key_summary
(
	@name $(SchemaName).object_name,
    @dir    varchar(8)
)
returns table
as
    return
    (
        select
            direction,
            constraint_object_id,
            constraint_name,
            child,
            case when charindex(N',', child_column) > 0 then N'(' + child_column + N')' else child_column end as child_column,
            parent,
            case when charindex(N',', parent_column) > 0 then N'(' + parent_column + N')' else parent_column end as parent_column,
            disabled,
            options,
            delete_rule,
            update_rule
        from
        (
            select
                direction,
                constraint_object_id,
                constraint_name,
                child                   = child_schema + '.' + child_table,
                string_agg(child_column, ', ') as child_column,

                parent                  = parent_schema + '.' + parent_table,
                string_agg(parent_column, ', ') as parent_column,

                disabled,

                options                 = N'{' +
                     N' "ms_shipped": '          + case when ms_shipped = 1          then 'true' else 'false' end +
                    N', "not_for_replication": ' + case when not_for_replication = 1 then 'true' else 'false' end +
                    N', "not_trusted": '         + case when not_trusted = 1         then 'true' else 'false' end +
                    N', "published": '           + case when published = 1           then 'true' else 'false' end +
                    N', "schema_published": '    + case when schema_published = 1    then 'true' else 'false' end +
                    N', "system_named": '        + case when system_named = 1        then 'true' else 'false' end +
                N' }',
                delete_rule,
                update_rule
            from $(SchemaName).foreign_key_info(@name, @dir)
            group by
                direction,
                constraint_object_id,
                constraint_name,
                child_schema,
                child_table,
                parent_schema,
                parent_table,
                disabled,
                ms_shipped,
                not_for_replication,
                not_trusted,
                published,
                schema_published,
                system_named,
                delete_rule,
                update_rule
        ) q
    )

go

create or alter function $(SchemaName).fk_summary
(
	@name $(SchemaName).object_name,
    @dir    varchar(8)
)
returns table
as
    return (select * from $(SchemaName).foreign_key_summary(@name, @dir));
go