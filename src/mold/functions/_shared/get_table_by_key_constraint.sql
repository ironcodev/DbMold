create or alter function $(SchemaName).get_table_by_key_constraint(@constraint_name sysname, @constraint_type varchar(2))
returns $(SchemaName).object_name
as
begin
    return
    (
        select quotename(s.name) + '.' + quotename(t.name)
        from            sys.key_constraints     kc
            inner join  sys.tables              t   on kc.parent_object_id = t.object_id
            inner join  sys.schemas             s   on t.schema_id = s.schema_id
            inner join  $(SchemaName).parse_object_name(@constraint_name, @constraint_type)
                                                pon on kc.object_id = pon.object_id
        where pon.object_id is not null
    )
end
go