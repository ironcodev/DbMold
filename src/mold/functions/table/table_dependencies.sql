
-- =============================================
-- $(SchemaName).table_dependencies
-- =============================================
-- Returns catalog-discoverable objects that depend on a table.
--
-- Input formats:
--   'Table'                 -> dbo.Table
--   'Schema.Table'          -> Schema.Table
--   'Db.Schema.Table'       -> Db.Schema.Table
--   '[sales].[My.Table]'    -> sales.[My.Table]
--
-- Parameters:
--   @table             Table name.
--   @dependency_type   Optional filter:
--                        null       -> all dependencies
--                        structural -> structural dependencies
--                        logical    -> logical dependencies
--
-- Returns:
--   dependency         nvarchar(1000) -- object name, schema-qualified
--   type               nvarchar(64)   -- dependency object type
--   dependency_type    nvarchar(10)   -- structural | logical
--   direction          nvarchar(16)   -- incoming | outgoing | both |
--                                     -- attached | references
--   is_schema_bound    bit            -- schema-bound SQL reference
--   object_id                int      -- dependent's object_id (null for constraints/indexes)
--   type_desc                sysname  -- sys.objects.type_desc, when available
--   is_dml_trigger_on_target bit      -- 1 for triggers attached to the target table
--   references_old_name      bit          -- null when the dependent has no
--                                         -- SQL body; otherwise 1 if the body
--                                         -- contains the table name as a
--                                         -- substring (case-insensitive,
--                                         -- conservative: may over-report)
--
-- Dependency types:
--   foreign key, default, check, primary key, unique,
--   index, trigger, security policy, view, module
--
-- Structural dependencies:
--   Objects represented by actual schema relationships or objects
--   attached to the target table, including constraints, indexes,
--   triggers, and schema-bound SQL references.
--
-- Logical dependencies:
--   Non-schema-bound SQL references to the target table.
--
-- Direction:
--   incoming   - foreign key references the target table.
--   outgoing   - foreign key belongs to the target table.
--   both       - self-referencing foreign key.
--   attached   - object belongs to or is associated with the target table.
--   references - SQL object references the target table.
--
-- Notes:
--   - Foreign keys are reported once, identified by their child table
--     and constraint name.
--   - Primary keys and unique constraints are reported separately
--     from ordinary indexes.
--   - DML triggers attached to the table are reported as structural.
--   - Triggers on other tables referencing the target are reported
--     as logical dependencies.
--   - SQL modules include views, procedures, functions, and triggers.
--   - CLR modules are included where catalog dependency information
--     is available.
--   - Indexes, constraints, and triggers are structural associations,
--     but do not necessarily prevent drop table.
--   - Dynamic SQL references and application-level dependencies
--     cannot be discovered reliably.
--   - Synonyms and cross-database references are not resolved.
--   - Only dependencies in the current database are reported.
--   - Invalid @dependency_type values return no rows.
--
-- Depends on:
--      $(SchemaName).parse_table_name
-- =============================================
create or alter function $(SchemaName).table_dependencies
(
    @table              $(SchemaName).object_name,
    @dependency_type    varchar(10) = null
)
returns table
as
return
(
    with
    parsed as
    (
        select
            [object_id],
            [db],
            [schema],
            [table]
        from $(SchemaName).parse_table_name(@table)
        where [db] = db_name() and [table] is not null
    ),
    -- Foreign keys: incoming, outgoing, and self-referencing.
    foreign_keys as
    (
        select
            dependency = quotename(object_schema_name(fk.parent_object_id))
                       + N'.' + quotename(object_name(fk.parent_object_id))
                       + N'.' + quotename(fk.name),
            type            = fk.type,
            type_name       = N'foreign key',
            dependency_type = N'structural',
            direction       = case
                                  when fk.parent_object_id = fk.referenced_object_id
                                      then N'both'
                                  when fk.referenced_object_id = p.object_id
                                      then N'incoming'
                                  else N'outgoing'
                              end,
            is_schema_bound = cast(0 as bit),
            object_id       = cast(null as int),
            type_desc       = fk.type_desc,
            is_dml_trigger_on_target = cast(0 as bit)
        from            parsed              p
            inner join  sys.foreign_keys    fk on fk.referenced_object_id = p.object_id or fk.parent_object_id = p.object_id
    ),
    -- Default constraints.
    defaults as
    (
        select
            dependency = quotename(object_schema_name(dc.parent_object_id))
                       + N'.' + quotename(object_name(dc.parent_object_id))
                       + N'.' + quotename(dc.name),
            type            = dc.type,
            type_name       = N'default',
            dependency_type = N'structural',
            direction       = N'attached',
            is_schema_bound = cast(0 as bit),
            object_id       = cast(null as int),
            type_desc       = dc.type_desc,
            is_dml_trigger_on_target = cast(0 as bit)
        from            parsed                  p
            inner join  sys.default_constraints dc on dc.parent_object_id = p.object_id
    ),
    -- CHECK constraints.
    checks as
    (
        select
            dependency = quotename(object_schema_name(cc.parent_object_id))
                       + N'.' + quotename(object_name(cc.parent_object_id))
                       + N'.' + quotename(cc.name),
            type            = cc.type,
            type_name       = N'check',
            dependency_type = N'structural',
            direction       = N'attached',
            is_schema_bound = cast(0 as bit),
            object_id       = cast(null as int),
            type_desc       = cc.type_desc,
            is_dml_trigger_on_target = cast(0 as bit)
        from            parsed                  p
            inner join  sys.check_constraints   cc on cc.parent_object_id = p.object_id
    ),
    -- Primary-key and unique constraints.
    key_constraints as
    (
        select
            dependency = quotename(object_schema_name(kc.parent_object_id))
                       + N'.' + quotename(object_name(kc.parent_object_id))
                       + N'.' + quotename(kc.name),
            type            = kc.type,
            type_name       = case kc.type
                                  when N'PK' then N'primary key'
                                  when N'UQ' then N'unique'
                              end,
            dependency_type = N'structural',
            direction       = N'attached',
            is_schema_bound = cast(0 as bit),
            object_id       = cast(null as int),
            type_desc       = kc.type_desc,
            is_dml_trigger_on_target = cast(0 as bit)
        from            parsed              p
            inner join  sys.key_constraints kc on kc.parent_object_id = p.object_id
    ),
    -- Ordinary indexes, excluding indexes backing PK/unique constraints.
    indexes as
    (
        select
            dependency = quotename(object_schema_name(i.object_id))
                       + N'.' + quotename(object_name(i.object_id))
                       + N'.' + quotename(i.name),
            type            = 'IX',
            type_name       = N'index',
            dependency_type = N'structural',
            direction       = N'attached',
            is_schema_bound = cast(0 as bit),
            object_id       = cast(null as int),
            type_desc       = i.type_desc,
            is_dml_trigger_on_target = cast(0 as bit)
        from            parsed          p
            inner join  sys.indexes     i on i.object_id = p.object_id
        where i.index_id > 0
          and i.is_hypothetical = 0
          and i.is_primary_key = 0
          and i.is_unique_constraint = 0
    ),
    -- DML triggers attached to the target table.
    triggers as
    (
        select
            dependency = quotename(object_schema_name(tr.parent_id))
                       + N'.' + quotename(object_name(tr.parent_id))
                       + N'.' + quotename(tr.name),
            object_id       = tr.object_id,
            type            = tr.type,
            type_name       = N'trigger',
            type_desc       = tr.type_desc,
            dependency_type = N'structural',
            direction       = N'attached',
            is_schema_bound = cast(0 as bit),
            is_dml_trigger_on_target = cast(1 as bit)
        from            parsed          p
            inner join  sys.triggers    tr  on tr.parent_id = p.object_id
            inner join  sys.objects     o   on o.object_id = tr.object_id
    ),
    -- Security policies with predicates targeting the table.
    security_policies as
    (
        select distinct
            dependency                  = quotename(schema_name(sp.schema_id)) + N'.' + quotename(sp.name),
            type                        = sp.type               ,
            type_name                   = N'security policy'    ,
            dependency_type             = N'structural'         ,
            direction                   = N'attached'           ,
            is_schema_bound             = cast(0 as bit)        ,
            object_id                   = cast(null as int)     ,
            type_desc                   = sp.type_desc          ,
            is_dml_trigger_on_target    = cast(0 as bit)
        from            parsed                  p
            inner join  sys.security_predicates pred on pred.target_object_id = p.object_id
            inner join  sys.security_policies   sp  on sp.object_id = pred.object_id
    ),
    -- Views and other SQL modules referencing the target table.
        -- Views and other SQL modules referencing the target table.
    modules as
    (
        select distinct
            dependency = quotename(object_schema_name(d.referencing_id))
                       + N'.' + quotename(object_name(d.referencing_id)),
            object_id       = d.referencing_id,
            type            = o.type,
            type_name       = case o.type
                                  when N'V' then N'view'
                                  when N'TR' then N'trigger'
                                  when N'TA' then N'trigger'
                                  else N'module'
                              end,
            type_desc       = o.type_desc,
            dependency_type = case d.is_schema_bound_reference
                                  when 1 then N'structural'
                                  else N'logical'
                              end,
            direction       = N'references',
            is_schema_bound = d.is_schema_bound_reference,
            is_dml_trigger_on_target =
                case when exists
                     (
                         select 1
                         from sys.triggers tr
                         where tr.object_id = d.referencing_id
                           and tr.parent_id = p.object_id
                     )
                     then 1 else 0 end
        from            parsed                          p
            inner join  sys.sql_expression_dependencies d on d.referenced_id = p.object_id and d.referenced_class = 1
            inner join  sys.objects                     o on o.object_id = d.referencing_id
        where o.type in
              (
                  N'V',   -- SQL view
                  N'P',   -- SQL stored procedure
                  N'FN',  -- SQL scalar function
                  N'if',  -- SQL inline table-valued function
                  N'TF',  -- SQL table-valued function
                  N'PC',  -- CLR stored procedure
                  N'FS',  -- CLR scalar function
                  N'FT',  -- CLR table-valued function
                  N'TR',  -- SQL DML trigger
                  N'TA'   -- CLR DML trigger
              )
          -- Avoid reporting triggers attached to the target twice.
          and not exists
              (
                  select 1 from sys.triggers tr
                  where tr.object_id = d.referencing_id
                    and tr.parent_id = p.object_id
              )
    ),
    all_deps as
    (
        select dependency, object_id, type, type_name, type_desc,
               dependency_type, direction, is_schema_bound,
               is_dml_trigger_on_target
        from foreign_keys

        union all

        select dependency, object_id, type, type_name, type_desc,
               dependency_type, direction, is_schema_bound,
               is_dml_trigger_on_target
        from defaults

        union all

        select dependency, object_id, type, type_name, type_desc,
               dependency_type, direction, is_schema_bound,
               is_dml_trigger_on_target
        from checks

        union all

        select dependency, object_id, type, type_name, type_desc,
               dependency_type, direction, is_schema_bound,
               is_dml_trigger_on_target
        from key_constraints

        union all

        select dependency, object_id, type, type_name, type_desc,
               dependency_type, direction, is_schema_bound,
               is_dml_trigger_on_target
        from indexes

        union all

        select dependency, object_id, type, type_name, type_desc,
               dependency_type, direction, is_schema_bound,
               is_dml_trigger_on_target
        from triggers

        union all

        select dependency, object_id, type, type_name, type_desc,
               dependency_type, direction, is_schema_bound,
               is_dml_trigger_on_target
        from security_policies

        union all

        select dependency, object_id, type, type_name, type_desc,
               dependency_type, direction, is_schema_bound,
               is_dml_trigger_on_target
        from modules
    )
    select
        dependency               = cast(d.dependency as nvarchar(1000)),
        object_id                = d.object_id,
        type                     = d.type,
        type_name                = cast(d.type_name as nvarchar(64)),
        type_desc                = cast(d.type_desc as sysname),
        dependency_type          = cast(d.dependency_type as nvarchar(10)),
        direction                = cast(d.direction as nvarchar(16)),
        is_schema_bound          = d.is_schema_bound,
        is_dml_trigger_on_target = d.is_dml_trigger_on_target,
        references_old_name      =
            case
                when m.definition is null then null
                when m.definition collate Latin1_General_CI_AS
                     like N'%' + p.[table] + N'%' collate Latin1_General_CI_AS
                    then cast(1 as bit)
                else cast(0 as bit)
            end
    from            all_deps        d
        cross join  parsed          p
        left join   sys.sql_modules m on m.object_id = d.object_id
    where d.dependency is not null
      and
      (
             @dependency_type is null
          or @dependency_type = ''
          or d.dependency_type = @dependency_type
      )
);
go

create or alter function $(SchemaName).table_deps
(
    @table              $(SchemaName).object_name,
    @dependency_type    varchar(10) = null
)
returns table
as
    return (select * from $(SchemaName).table_dependencies(@table, @dependency_type));
go