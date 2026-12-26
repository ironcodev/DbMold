database: sql server 2017+
task: create new sproc: truncate_table.
schema: $(SchemaName) the schema will later be passed to the script upon execution by sqlcmd.
the sproc will have a single parameter: @spec of nvarchar(4000).
@spec contains a json spec as a string with the following structure:

{
  "name": string, -- table name
  "dryRun": bool, -- true/false (default is false). just return the ddl command.
  "timeout" number -- transaction timeout, default = 10000
}

use $(SchemaName).parse_table_name to parse @name.
use lowercase for t-sql reserved words.
use snake-case for naming of objects, variables, internal sprocs/udfs (if needed any).
prefix internal sprocs/udfs with underline character.
create a comment descriptor on top of the sproc that describes its purpose, parameters, errors, etc. use the following structure for that comment:

```sql
/*=============================================
  $(SchemaName).{sp-name}
  =============================================

  {description}

  Input (@spec nvarchar(max)):
    {
      "prop1":   example,    -- description
      "prop2":   example,    -- description
    }

  Result: one row (status, detail).
    status  'DROPPED' | 'NO CHANGE' | 'DRY RUN'
    detail  human summary, or the SQL for a dry run.

  Notes:
    - note 1
    - note 2
    - ...

  Raises:
    50000  description
    50001  description
    ...

Examples:
    exec $(SchemaName).{name} @spec = N'{
      ...
    }';

    exec $(SchemaName).{name} @spec = N'{
      ...
    }';

Depends on:
    $(SchemaName).{dependency1}
    $(SchemaName).{dependency2}
    ...
============================================= */
```

use multi-line comment for the aformentioned comment.

use the following structure for alias sproc:

```sql
/* =============================================
   $(SchemaName).{alias-sp-name}
   =============================================
   Thin wrapper; all behavior and errors are those of $(SchemaName).{main-sp-name}.

   Example:
     exec $(SchemaName).{alias-sp-name} @name = N'FK_OrderDetails_OrderId';
     exec $(SchemaName).{alias-sp-name} @name = N'dbo.OrderDetails(OrderId)';
   ============================================= */
```

no need to explain or discuss with me. just generate the code. if the code requries any changes or modifications again, just generate changed lines, not the full code.
use 50000 range of errors to throw errors. example:

```sql
        if @table_id is null
        begin
            select status = N'NO CHANGE', detail = N'foreign key does not exist';
            return;
        end;
```

put main sproc and alias in a single file (single content). put alias sproc after main sproc.
use $(SchemaName).is_empty udf to see if @name is null or empty string.
do not throw/raise error if @name is null or empty or table does not exists. just ignore and return in this situation.
the sproc should be idempotent in its  job, i.e., if it is executed multiple times, it should not have side-effect or raise error.
the sproc should return a single row at the end containing two columns: status, detail. status will be 'NOT FOUND', 'TRUNCTAED', 'DRY RUN'
the sproc should drop/re-create incoming foreign keys/schema-bound or indexed views if they prevent a table to be truncated. however, if the table has dependencies such as replication published tables, temporal tables or edge constraints, it should raise an error and says the table cannot be truncated because these dependencies.
create also a unit test file in tests/mold/procedures/table.
create relevent .md docs. refer to it in api reference docs.
