# `server_version`

Inline table-valued function that returns a single row describing the SQL Server
instance version and edition.

---

## Signature

```sql
create or alter function $(SchemaName).server_version()
returns table
```

No parameters.

**Returns:** a table with one row and the following columns.

| Column                | Type          | Description                                                        |
|-----------------------|---------------|--------------------------------------------------------------------|
| `product_version`     | `sql_variant` | Raw `serverproperty('ProductVersion')` value.                      |
| `version`             | `int`         | Major version year derived from the major version number, or `-1`. |
| `version_name`        | `varchar`     | `'2008 R2'` for major 10 / minor 5; otherwise the year as text.    |
| `major`               | `sql_variant` | `serverproperty('ProductMajorVersion')`, or parsed from `product_version`. |
| `minor`               | `sql_variant` | `serverproperty('ProductMinorVersion')`, or parsed from `product_version`. |
| `edition`             | `sql_variant` | `serverproperty('Edition')`.                                       |
| `edition_id`          | `sql_variant` | `serverproperty('EditionID')`.                                     |
| `edition_name`        | `varchar`     | Friendly edition name decoded from `edition_id`.                   |
| `engine_edition_name` | `varchar`     | Friendly engine edition name decoded from `engine_edition`.        |
| `is_localdb`          | `sql_variant` | `serverproperty('IsLocalDB')`.                                     |
| `level`               | `sql_variant` | `serverproperty('ProductLevel')`.                                  |
| `update_level`        | `sql_variant` | `serverproperty('ProductUpdateLevel')`.                            |
| `cpu_architecture`    | `varchar`     | `'x64'` when `edition` contains `64-bit`, otherwise `'x32'`.       |

---

## Behavior

- `major` and `minor` use `serverproperty` values when present, otherwise they
  are parsed from `product_version` with `parsename` (positions 4 and 3,
  respectively).
- `version` maps the major version number to a year:

  | Major | `version` |
  |-------|-----------|
  | `8`   | `2000`    |
  | `9`   | `2005`    |
  | `10`  | `2008`    |
  | `11`  | `2012`    |
  | `12`  | `2014`    |
  | `13`  | `2016`    |
  | `14`  | `2017`    |
  | `15`  | `2019`    |
  | `16`  | `2022`    |
  | `17`  | `2025`    |
  | other | `-1`      |

- `version_name` is `'2008 R2'` when `major = 10` and `minor = 5`; otherwise it
  is `version` cast to `varchar(5)`.
- `engine_edition_name` maps `EngineEdition`:

  | `engine_edition` | `engine_edition_name`              |
  |------------------|------------------------------------|
  | `1`              | `Personal/Desktop`                 |
  | `2`              | `Standard`                         |
  | `3`              | `Enterprise`                       |
  | `4`              | `Express`                          |
  | `5`              | `SQL Database`                     |
  | `6`              | `Azure Synapse Analytics`          |
  | `8`              | `Azure SQL Managed Instance`       |
  | `9`              | `Azure SQL Edge`                   |
  | `11`             | `Azure Synapse serverless SQL pool`|
  | `12`             | `Microsoft Fabric SQL database`    |
  | other            | `Unknown`                          |

- `edition_name` maps `EditionID`:

  | `edition_id` | `edition_name`                             |
  |--------------|--------------------------------------------|
  | `1804890536` | `Enterprise`                               |
  | `1872460670` | `Enterprise Edition: Core-based Licensing` |
  | `610778273`  | `Enterprise Evaluation`                    |
  | `284895786`  | `Business Intelligence`                    |
  | `-2117995310`| `Developer or Developer Enterprise`        |
  | `-1785266663`| `Developer Standard`                       |
  | `-1592396055`| `Express`                                  |
  | `-133711905` | `Express with Advanced Services`           |
  | `-1534726760`| `Standard`                                 |
  | `1293598313` | `Web`                                      |
  | `1674378470` | `SQL Database or Azure Synapse Analytics`  |
  | `-1461570097`| `Azure SQL Edge Developer`                 |
  | `1994083197` | `Azure SQL Edge`                           |
  | other        | `Unknown`                                  |

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select * from m.server_version();

select
    version_name,
    edition_name,
    engine_edition_name,
    cpu_architecture
from m.server_version();
```

---

## Related

- [`string_compare`](string_compare.md) - collation-aware string comparison helper
