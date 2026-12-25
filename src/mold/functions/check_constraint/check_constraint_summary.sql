/*=============================================
  $(SchemaName).check_constraint_summary
  =============================================

  Returns summarized check constraint information as a table when the given
  table has a CHECK CONSTRAINT matching the given column/table/constraint
  name; otherwise returns no rows.

  Input:
    @name  $(SchemaName).object_name  column/table/constraint name

  Result: table with one row per matching check constraint:
    constraint_object_id, constraint_name, parent_object, parent_column,
    definition (normalized), disabled, options (JSON).

  Notes:
    - Current database only; temp tables not supported.
    - Check is done against rows in sys.check_constraints.
    - @name may be a column name (with its table), a table name, or a
      check-constraint name.
    - "definition" is normalized via
      $(SchemaName)._normalize_check_constraint_for_compare.
    - "options" is a JSON object with the boolean flags ms_shipped,
      not_for_replication, not_trusted, published, schema_published,
      system_named, and uses_database_collation.

  Raises:
    None.

  Examples:
    select * from $(SchemaName).check_constraint_summary(N'dbo.Users.Age');

  Depends on:
    $(SchemaName).check_constraint_info
    $(SchemaName)._normalize_check_constraint_for_compare
============================================= */
create or alter function $(SchemaName).check_constraint_summary
(
    @name      $(SchemaName).object_name
)
returns table
as
return
    (
        select
            constraint_object_id,
            constraint_name,
            parent_object,
            parent_column,

            $(SchemaName)._normalize_check_constraint_for_compare(definition) as [definition],

            disabled,

            options                 = N'{' +
                 N' "ms_shipped": '              + case when ms_shipped = 1              then 'true' else 'false' end +
                N', "not_for_replication": '     + case when not_for_replication = 1     then 'true' else 'false' end +
                N', "not_trusted": '             + case when not_trusted = 1             then 'true' else 'false' end +
                N', "published": '               + case when published = 1               then 'true' else 'false' end +
                N', "schema_published": '        + case when schema_published = 1        then 'true' else 'false' end +
                N', "system_named": '            + case when system_named = 1            then 'true' else 'false' end +
                N', "uses_database_collation": ' + case when uses_database_collation = 1 then 'true' else 'false' end +
            N' }'
        from $(SchemaName).check_constraint_info(@name)
    )
go

/*=============================================
  $(SchemaName).cc_summary
  =============================================

  Thin wrapper; all behavior and errors are those of
  $(SchemaName).check_constraint_summary.

  Example:
    select * from $(SchemaName).cc_summary(N'dbo.Users');
============================================= */
create or alter function $(SchemaName).cc_summary
(
    @name $(SchemaName).object_name
)
returns table
as
    return (select * from $(SchemaName).check_constraint_summary(@name));
go