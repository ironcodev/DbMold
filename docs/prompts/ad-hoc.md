task: implement tvf udf named column_foreign_keys.

contracts:
- target database is SQL Server 2017+.

rules:
- use $(SchemaName) instead of dbo for schema of DbMold's sp/udf helpers
- use $(SchemaName) for all internal helpers starting with underscore as top-level helpers such as default_equals, check_constraint_equals
- use single underscore instead of double underscore for internal udf/sprocs
- generate unit tests for the requested sp/udf
- use separate unit test file for each udf.
- also generate unit tests for any internal udfs/sprocs if created one.
- use snake-case for naming.
- use all lowercase for T-SQL reserved words.
- use comment on top of created sp/udf with the following sections:
    - name
    - description/goal
    - parameters
    - return type (if udf)
    - notes
    - examples
    - dependencies

notes:
- give me only the changed line(s), no need to full rewrite.

unit test rules:
- use sstr for schema of unit test procedures, .e.g sstr.default_equals_test1
- use meaningful names for unit test procedures if possible; e.g. sstr.default_equals_single_literal_and_parenthesis
- generate setup/teardown procedures to be called at the begining/ending unit test if needed. use 'dbo' for schema of setup/teardown sprocs.
- do not pass expressions to assertion procedures directly. declare a variable, set it with the expression, pass the variable to the assertion. example:

instead of:

```sql
Assert.MaxEquals $(SchemaName)._normalize_default(N'((10))'), N'10'
```

use:

```sql
declare @a nvarchar(max) = $(SchemaName)._normalize_default(N'((10))');

Assert.MaxEquals @a, N'10'
```

- use labels (last parameters for the assertions) as a helper string that is reflected in test runner output and is helpful in finding which assertion failed if there are multiple Asserts in a single unit test.
example:

```sql
create or alter procedure sstr.table_columns_should_not_return_zero
as
begin
    exec dbo.table_columns_setup

    declare @ti = $(SchemaName).table_exists(N'dbo.__ti_tbl1');
    
    Assert.IsTrue @ti, N'check table existence'

    declare @count = (select count(*) from $(SchemaName).column_summary(N'dbo.__ti_tbl1'))
    
    Assert.IsGT @count, 0, N'columns count'

    exec dbo.table_columns_teardown
end
```

- use Assert.Raises for unit tests that is expected to fail. use 'dbo' schema for internal unit test and sstr schema for the real unit test. 
example:

```sql
create or alter procedure dbo.create_table_invalid_json_spec_should_fail_internal
as
begin
    exec $(SchemaName).create_table @spec = N'{ invalid json '
end
go

create or alter procedure sstr.create_table_invalid_json_spec_should_fail
as
begin
    Assert.Raises N'dbo.create_table_invalid_json_spec_should_fail_internal'
end
```

assertion procedures:
- Assert.Equals @a, @b, 'some label' -- for varchar(4000)/nvarchar(4000)/int/numeric/decimal/bit
- Assert.MaxEquals @a, @b, 'some label' -- for varchar(max)/nvarchar(max)
- Assert.IsFalse @eq
- Assert.IsTrue @eq
- Assert.IsGT @a, 10
- Assert.IsLT @a, 10
- Assert.IsGTE @a, 10
- Assert.IsLTE @a, 10
