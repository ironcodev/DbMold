# Schema Management API Reference

Schema-management helpers live under `src/mold/`. They are idempotent and focused on SQL Server schema operations.

> Naming rule: procedures use `verb_noun` (e.g. `create_column`), functions use `noun_verb` (e.g. `column_exists`).
> Internal helpers (names starting with `_`) are not listed.

## Procedures

### Create / Alter
| Name | Purpose |
|------|---------|
| [`create_check_constraint`](mold/procedures/check_constraint/create_check_constraint.md) | Creates/updates a check constraint. |
| [`create_column`](mold/procedures/column/create_column.md) | Creates/updates a column (type, nullability, default, identity, etc.). |
| [`create_default`](mold/procedures/default/create_default.md) | Creates/updates a default constraint. |
| [`create_foreign_key`](mold/procedures/foreign_key/create_foreign_key.md) | Creates/updates a foreign key. |
| [`create_index`](mold/procedures/index/create_index.md) | Creates/updates an index. |
| [`create_primary_key`](mold/procedures/primary_key/create_primary_key.md) | Creates/updates a primary key. |
| [`create_sequence`](mold/procedures/sequence/create_sequence.md) | Creates/updates a sequence. |
| [`create_table`](mold/procedures/table/create_table.md) | Creates/updates a table (columns, primary key, filegroups). |
| [`create_type`](mold/procedures/type/create_type.md) | Creates/updates a user-defined alias or table type. |
| [`create_unique_constraint`](mold/procedures/unique_constraint/create_unique_constraint.md) | Creates/updates a unique constraint. |

#### Create / Alter aliases
| Alias | Target |
|-------|--------|
| [`create_cc`](mold/procedures/check_constraint/create_check_constraint.md) | [`create_check_constraint`](mold/procedures/check_constraint/create_check_constraint.md) |
| [`create_col`](mold/procedures/column/create_column.md) | [`create_column`](mold/procedures/column/create_column.md) |
| [`create_def`](mold/procedures/default/create_default.md) | [`create_default`](mold/procedures/default/create_default.md) |
| [`create_fk`](mold/procedures/foreign_key/create_foreign_key.md) | [`create_foreign_key`](mold/procedures/foreign_key/create_foreign_key.md) |
| [`create_ix`](mold/procedures/index/create_index.md) | [`create_index`](mold/procedures/index/create_index.md) |
| [`create_pk`](mold/procedures/primary_key/create_primary_key.md) | [`create_primary_key`](mold/procedures/primary_key/create_primary_key.md) |
| [`create_seq`](mold/procedures/sequence/create_sequence.md) | [`create_sequence`](mold/procedures/sequence/create_sequence.md) |
| [`create_uc`](mold/procedures/unique_constraint/create_unique_constraint.md) | [`create_unique_constraint`](mold/procedures/unique_constraint/create_unique_constraint.md) |

### Enable / Disable
| Name | Purpose |
|------|---------|
| [`disable_foreign_key`](mold/procedures/foreign_key/disable_foreign_key.md) | Disables a foreign key if it exists and is enabled. |
| [`enable_foreign_key`](mold/procedures/foreign_key/enable_foreign_key.md) | Enables (and revalidates) a foreign key if it exists and is disabled. |

#### Enable / Disable aliases
| Alias | Target |
|-------|--------|
| [`disable_fk`](mold/procedures/foreign_key/disable_foreign_key.md) | [`disable_foreign_key`](mold/procedures/foreign_key/disable_foreign_key.md) |
| [`enable_fk`](mold/procedures/foreign_key/enable_foreign_key.md) | [`enable_foreign_key`](mold/procedures/foreign_key/enable_foreign_key.md) |

### Rename
| Name | Purpose |
|------|---------|
| [`rename_column`](mold/procedures/column/rename_column.md) | Renames a column, updating dependent computed columns and related constraint/index names. |
| [`rename_table`](mold/procedures/table/rename_table.md) | Renames a table. |

#### Rename aliases
| Alias | Target |
|-------|--------|
| [`ren_col`](mold/procedures/column/rename_column.md) | [`rename_column`](mold/procedures/column/rename_column.md) |

### Drop
| Name | Purpose |
|------|---------|
| [`drop_check_constraint`](mold/procedures/check_constraint/drop_check_constraint.md) | Drops a check constraint if it exists. |
| [`drop_column`](mold/procedures/column/drop_column.md) | Drops a column if it exists. |
| [`drop_default`](mold/procedures/default/drop_default.md) | Drops a column's default constraint if it exists. |
| [`drop_foreign_key`](mold/procedures/foreign_key/drop_foreign_key.md) | Drops a foreign key if it exists. |
| [`drop_index`](mold/procedures/index/drop_index.md) | Drops an index if it exists. |
| [`drop_primary_key`](mold/procedures/primary_key/drop_primary_key.md) | Drops a primary key if it exists. |
| [`drop_sequence`](mold/procedures/sequence/drop_sequence.md) | Drops a sequence if it exists. |
| [`drop_table`](mold/procedures/table/drop_table.md) | Drops a table if it exists. |
| [`drop_type`](mold/procedures/type/drop_type.md) | Drops a user-defined type if it exists. |
| [`drop_unique_constraint`](mold/procedures/unique_constraint/drop_unique_constraint.md) | Drops a unique constraint if it exists. |

#### Drop aliases
| Alias | Target |
|-------|--------|
| [`drop_cc`](mold/procedures/check_constraint/drop_check_constraint.md) | [`drop_check_constraint`](mold/procedures/check_constraint/drop_check_constraint.md) |
| [`drop_col`](mold/procedures/column/drop_column.md) | [`drop_column`](mold/procedures/column/drop_column.md) |
| [`drop_def`](mold/procedures/default/drop_default.md) | [`drop_default`](mold/procedures/default/drop_default.md) |
| [`drop_fk`](mold/procedures/foreign_key/drop_foreign_key.md) | [`drop_foreign_key`](mold/procedures/foreign_key/drop_foreign_key.md) |
| [`drop_ix`](mold/procedures/index/drop_index.md) | [`drop_index`](mold/procedures/index/drop_index.md) |
| [`drop_pk`](mold/procedures/primary_key/drop_primary_key.md) | [`drop_primary_key`](mold/procedures/primary_key/drop_primary_key.md) |
| [`drop_seq`](mold/procedures/sequence/drop_sequence.md) | [`drop_sequence`](mold/procedures/sequence/drop_sequence.md) |
| [`drop_uc`](mold/procedures/unique_constraint/drop_unique_constraint.md) | [`drop_unique_constraint`](mold/procedures/unique_constraint/drop_unique_constraint.md) |

### Truncate
| Name | Purpose |
|------|---------|
| [`truncate_table`](mold/procedures/table/truncate_table.md) | Truncates a table, dropping and re-creating blocking incoming foreign keys and schema-bound/indexed views. |

#### Truncate aliases
| Alias | Target |
|-------|--------|
| [`truncate_tbl`](mold/procedures/table/truncate_table.md) | [`truncate_table`](mold/procedures/table/truncate_table.md) |

## Functions

### Existence checks
| Name | Returns | Purpose |
|------|---------|---------|
| [`check_constraint_exists`](mold/functions/check_constraint/check_constraint_exists.md) | `bit` | Checks whether the given check constraint exists. |
| [`column_exists`](mold/functions/column/column_exists.md) | `bit` | Checks whether the given column exists. |
| [`default_exists`](mold/functions/default/default_exists.md) | `bit` | Checks whether a default constraint exists for the given column/name. |
| [`foreign_key_exists`](mold/functions/foreign_key/foreign_key_exists.md) | `bit` | Checks whether the given foreign key exists. |
| [`index_exists`](mold/functions/index/index_exists.md) | `bit` | Checks whether the given index exists. |
| [`primary_key_exists`](mold/functions/primary_key/primary_key_exists.md) | `bit` | Checks whether the given primary key exists. |
| [`sequence_exists`](mold/functions/sequence/sequence_exists.md) | `bit` | Checks whether the given sequence exists. |
| [`table_exists`](mold/functions/table/table_exists.md) | `bit` | Checks whether the given table (or temp table) exists. |
| [`type_exists`](mold/functions/type/type_exists.md) | `bit` | Checks whether the given user-defined type exists. |
| [`unique_constraint_exists`](mold/functions/unique_constraint/unique_constraint_exists.md) | `bit` | Checks whether the given unique constraint exists. |

#### Existence check aliases
| Alias | Target |
|-------|--------|
| [`cc_exists`](mold/functions/check_constraint/check_constraint_exists.md) | [`check_constraint_exists`](mold/functions/check_constraint/check_constraint_exists.md) |
| [`col_exists`](mold/functions/column/column_exists.md) | [`column_exists`](mold/functions/column/column_exists.md) |
| [`def_exists`](mold/functions/default/default_exists.md) | [`default_exists`](mold/functions/default/default_exists.md) |
| [`fk_exists`](mold/functions/foreign_key/foreign_key_exists.md) | [`foreign_key_exists`](mold/functions/foreign_key/foreign_key_exists.md) |
| [`ix_exists`](mold/functions/index/index_exists.md) | [`index_exists`](mold/functions/index/index_exists.md) |
| [`pk_exists`](mold/functions/primary_key/primary_key_exists.md) | [`primary_key_exists`](mold/functions/primary_key/primary_key_exists.md) |
| [`seq_exists`](mold/functions/sequence/sequence_exists.md) | [`sequence_exists`](mold/functions/sequence/sequence_exists.md) |
| [`uc_exists`](mold/functions/unique_constraint/unique_constraint_exists.md) | [`unique_constraint_exists`](mold/functions/unique_constraint/unique_constraint_exists.md) |

### Getting information

#### `*_info` (full)
`*_info` functions return full/detailed metadata.

| Name | Returns | Purpose |
|------|---------|---------|
| [`check_constraint_info`](mold/functions/check_constraint/check_constraint_info.md) | `table` | Returns check-constraint definition and metadata. |
| [`column_info`](mold/functions/column/column_info.md) | `table` | Returns detailed column metadata (type, nullability, identity, default, computed, key info, etc.). |
| [`column_type_info`](mold/functions/column/column_type_info.md) | `table` | Returns type metadata for a column. |
| [`column_xml_info`](mold/functions/column/column_xml_info.md) | `table` | Returns XML-schema metadata for an XML column. |
| [`default_info`](mold/functions/default/default_info.md) | `table` | Returns default-constraint definition and metadata. |
| [`foreign_key_info`](mold/functions/foreign_key/foreign_key_info.md) | `table` | Returns foreign-key definition and metadata. |
| [`index_info`](mold/functions/index/index_info.md) | `table` | Returns index definition and options. |
| [`primary_key_info`](mold/functions/primary_key/primary_key_info.md) | `table` | Returns a table's primary key definition and options. |
| [`sequence_info`](mold/functions/sequence/sequence_info.md) | `table` | Returns sequence definition and options. |
| [`type_info`](mold/functions/type/type_info.md) | `table` | Returns detailed metadata for a type (built-in or user-defined). |
| [`unique_constraint_info`](mold/functions/unique_constraint/unique_constraint_info.md) | `table` | Returns unique-constraint definition and metadata. |

#### Info aliases
| Alias | Target |
|-------|--------|
| [`cc_info`](mold/functions/check_constraint/check_constraint_info.md) | [`check_constraint_info`](mold/functions/check_constraint/check_constraint_info.md) |
| [`col_info`](mold/functions/column/column_info.md) | [`column_info`](mold/functions/column/column_info.md) |
| [`col_type_info`](mold/functions/column/column_type_info.md) | [`column_type_info`](mold/functions/column/column_type_info.md) |
| [`col_xml_info`](mold/functions/column/column_xml_info.md) | [`column_xml_info`](mold/functions/column/column_xml_info.md) |
| [`def_info`](mold/functions/default/default_info.md) | [`default_info`](mold/functions/default/default_info.md) |
| [`fk_info`](mold/functions/foreign_key/foreign_key_info.md) | [`foreign_key_info`](mold/functions/foreign_key/foreign_key_info.md) |
| [`ix_info`](mold/functions/index/index_info.md) | [`index_info`](mold/functions/index/index_info.md) |
| [`pk_info`](mold/functions/primary_key/primary_key_info.md) | [`primary_key_info`](mold/functions/primary_key/primary_key_info.md) |
| [`seq_info`](mold/functions/sequence/sequence_info.md) | [`sequence_info`](mold/functions/sequence/sequence_info.md) |
| [`uc_info`](mold/functions/unique_constraint/unique_constraint_info.md) | [`unique_constraint_info`](mold/functions/unique_constraint/unique_constraint_info.md) |

#### `*_summary` (compact)
`*_summary` functions return a compact/summarized view of the same objects.

| Name | Returns | Purpose |
|------|---------|---------|
| [`check_constraint_summary`](mold/functions/check_constraint/check_constraint_summary.md) | `table` | Returns summarized check-constraint metadata. |
| [`column_summary`](mold/functions/column/column_summary.md) | `table` | Returns summarized column metadata (also supports a table name to list columns). |
| [`default_summary`](mold/functions/default/default_summary.md) | `table` | Returns summarized default-constraint metadata. |
| [`foreign_key_summary`](mold/functions/foreign_key/foreign_key_summary.md) | `table` | Returns summarized foreign-key metadata. |
| [`index_summary`](mold/functions/index/index_summary.md) | `table` | Returns summarized index metadata. |
| [`primary_key_summary`](mold/functions/primary_key/primary_key_summary.md) | `table` | Returns summarized primary-key metadata. |
| [`sequence_summary`](mold/functions/sequence/sequence_summary.md) | `table` | Returns summarized sequence metadata. |
| [`table_pk_summary`](mold/functions/table/table_primary_key.md) | `table` | Returns summarized primary-key metadata for a table. |
| `table_summary` | `table` | Returns summarized table metadata. |
| [`table_primary_key`](mold/functions/table/table_primary_key.md) | `table` | Returns primary-key details for a table (full). |
| [`unique_constraint_summary`](mold/functions/unique_constraint/unique_constraint_summary.md) | `table` | Returns summarized unique-constraint metadata. |

#### Summary aliases
| Alias | Target |
|-------|--------|
| [`cc_summary`](mold/functions/check_constraint/check_constraint_summary.md) | [`check_constraint_summary`](mold/functions/check_constraint/check_constraint_summary.md) |
| [`col_summary`](mold/functions/column/column_summary.md) | [`column_summary`](mold/functions/column/column_summary.md) |
| [`def_summary`](mold/functions/default/default_summary.md) | [`default_summary`](mold/functions/default/default_summary.md) |
| [`fk_summary`](mold/functions/foreign_key/foreign_key_summary.md) | [`foreign_key_summary`](mold/functions/foreign_key/foreign_key_summary.md) |
| [`ix_summary`](mold/functions/index/index_summary.md) | [`index_summary`](mold/functions/index/index_summary.md) |
| [`pk_summary`](mold/functions/primary_key/primary_key_summary.md) | [`primary_key_summary`](mold/functions/primary_key/primary_key_summary.md) |
| [`seq_summary`](mold/functions/sequence/sequence_summary.md) | [`sequence_summary`](mold/functions/sequence/sequence_summary.md) |
| [`uc_summary`](mold/functions/unique_constraint/unique_constraint_summary.md) | [`unique_constraint_summary`](mold/functions/unique_constraint/unique_constraint_summary.md) |

### Column API
Scalar helpers over column metadata.

| Name | Returns | Purpose |
|------|---------|---------|
| `is_nullable` | `bit` | Whether the column allows NULL. |
| `is_identity` | `bit` | Whether the column is an identity column. |
| `is_sparse` | `bit` | Whether the column is sparse. |
| `is_computed` | `bit` | Whether the column is computed. |
| `is_filestream` | `bit` | Whether the column is FILESTREAM. |
| `is_xml` | `bit` | Whether the column is XML. |
| `is_persisted` | `bit` | Whether a computed column is persisted. |
| `is_rowguidcol` | `bit` | Whether the column is ROWGUIDCOL. |
| `is_primary_key` | `bit` | Whether the column participates in a primary key. |
| `is_foreign_key` | `bit` | Whether the column participates in a foreign key. |
| `is_user_defined_type` | `bit` | Whether the column uses a user-defined type. |
| `column_type` | `nvarchar(517)` | Column type including length/precision/scale. |
| `column_typename` | `sysname` | Column base type name. |
| `column_collation` | `sysname` | Column collation. |
| `column_desc` | `nvarchar(max)` | Column MS_Description. |
| `column_default` | `nvarchar(max)` | Normalized default expression. |
| `column_scale` | `tinyint` | Column scale. |
| `column_precision` | `tinyint` | Column precision. |
| `column_formula` | `nvarchar(max)` | Normalized computed-column definition. |
| `column_parent` | `nvarchar(max)` | Parent column reference(s) for a foreign-key column. |
| `column_default_name` | `sysname` | Name of the default constraint on the column. |
| `column_fk_name` | `nvarchar(max)` | Foreign-key constraint name(s) on the column. |
| `column_pk_name` | `sysname` | Primary-key constraint name on the column. |
| `column_max_length` | `int` | Max length in bytes. |
| `column_length` | `int` | Logical character length for string columns. |
| [`column_filter`](mold/functions/column/column_filter.md) | `table` | Filters columns of an object using a JSON filter spec. |
| [`has_foreign_key`](mold/functions/column/has_foreign_key.md) | `bit` | Whether a column/table side has a foreign key (supports direction variants). |
| [`column_constraints`](mold/functions/column/column_constraints.md) | `table` | Lists constraints related to a column. |
| `column_check_constraints` | `table` | Lists check constraints related to a column. |
| [`column_dependencies`](mold/functions/column/column_dependencies.md) | `table` | Lists dependencies of a column. |
| [`column_foreign_keys`](mold/functions/column/column_foreign_keys.md) | `table` | Lists foreign keys related to a column. |

#### Column API aliases
| Alias | Target |
|-------|--------|
| `col_type` | `column_type` |
| `col_typename` | `column_typename` |
| `col_collation` | `column_collation` |
| `col_desc` | `column_desc` |
| `col_def` | `column_default` |
| `col_scale` | `column_scale` |
| `col_precision` | `column_precision` |
| `col_formula` | `column_formula` |
| `is_pk` | `is_primary_key` |
| `is_fk` | `is_foreign_key` |
| `col_parent` | `column_parent` |
| `col_def_name` | `column_default_name` |
| `col_fk_name` | `column_fk_name` |
| `col_pk_name` | `column_pk_name` |
| `col_max_length` | `column_max_length` |
| `col_length` | `column_length` |
| `is_udt` | `is_user_defined_type` |
| [`col_filter`](mold/functions/column/column_filter.md) | [`column_filter`](mold/functions/column/column_filter.md) |
| [`col_constraints`](mold/functions/column/column_constraints.md) | [`column_constraints`](mold/functions/column/column_constraints.md) |
| `col_ccs` | `column_check_constraints` |
| [`col_ucs`](mold/functions/column/column_constraints.md) | [`column_constraints`](mold/functions/column/column_constraints.md) |
| [`col_deps`](mold/functions/column/column_dependencies.md) | [`column_dependencies`](mold/functions/column/column_dependencies.md) |
| [`col_fks`](mold/functions/column/column_foreign_keys.md) | [`column_foreign_keys`](mold/functions/column/column_foreign_keys.md) |
| [`has_fk`](mold/functions/column/has_foreign_key.md) | [`has_foreign_key`](mold/functions/column/has_foreign_key.md) |
| [`has_fk_out`](mold/functions/column/has_foreign_key.md) | [`has_foreign_key`](mold/functions/column/has_foreign_key.md) |
| [`has_fk_in`](mold/functions/column/has_foreign_key.md) | [`has_foreign_key`](mold/functions/column/has_foreign_key.md) |

### Table API
| Name | Returns | Purpose |
|------|---------|---------|
| `has_primary_key` | `bit` | Whether the table has a primary key. |
| `has_identity` | `bit` | Whether the table has an identity column. |
| `has_filestream` | `bit` | Whether the table has a FILESTREAM column. |
| `has_xml` | `bit` | Whether the table has an XML column. |
| `has_sparse` | `bit` | Whether the table has a sparse column. |
| `has_persisted` | `bit` | Whether the table has a persisted computed column. |
| `has_rowguid` | `bit` | Whether the table has a ROWGUIDCOL column. |
| `has_col_type` | `bit` | Whether the table has a column of the given type. |
| `has_user_defined_type` | `bit` | Whether the table has a column using a user-defined type. |
| `table_summary` | `table` | Returns summarized table metadata. |
| `table_foreign_keys` | `table` | Lists foreign keys for a table. |
| [`table_primary_key`](mold/functions/table/table_primary_key.md) | `table` | Returns primary-key details for a table. |
| [`table_dependencies`](mold/functions/table/table_dependencies.md) | `table` | Lists dependencies of a table. |

#### Table API aliases
| Alias | Target |
|-------|--------|
| `has_pk` | `has_primary_key` |
| `has_udt` | `has_user_defined_type` |
| `table_fks` | `table_foreign_keys` |
| [`table_deps`](mold/functions/table/table_dependencies.md) | [`table_dependencies`](mold/functions/table/table_dependencies.md) |
| [`table_pk`](mold/functions/table/table_primary_key.md) | [`table_primary_key`](mold/functions/table/table_primary_key.md) |

### Parsing
| Name | Returns | Purpose |
|------|---------|---------|
| [`parse_type`](mold/functions/parse/parse_type.md) | `table` | Parses a type spec (e.g. `decimal(10,3)`, `nvarchar(max)`) into components. |
| [`parse_column_name`](mold/functions/parse/parse_column_name.md) | `table` | Parses a single column reference into db/schema/table/column parts. |
| [`parse_column_names`](mold/functions/parse/parse_column_names.md) | `table` | Parses a column list (e.g. `dbo.T(Col1, Col2)`) into rows. |
| [`parse_table_name`](mold/functions/parse/parse_table_name.md) | `table` | Parses a table reference into db/schema/table parts. |
| [`parse_object_name`](mold/functions/parse/parse_object_name.md) | `table` | Parses a generic object reference into parts. |
| [`parse_constraint_name`](mold/functions/parse/parse_constraint_name.md) | `table` | Parses a constraint reference into parts. |

### Comparison / normalization helpers
| Name | Returns | Purpose |
|------|---------|---------|
| [`default_equals`](mold/functions/default/default_equals.md) | `bit` | Compares two default expressions for semantic equality. |
| [`check_constraint_equals`](mold/functions/check_constraint/check_constraint_equals.md) | `bit` | Compares two check-constraint expressions for semantic equality. |
| [`unique_constraint_equals`](mold/functions/unique_constraint/unique_constraint_equals.md) | `bit` | Compares unique-constraint definitions for semantic equality. |
| [`index_filter_equals`](mold/functions/index/index_filter_equals.md) | `bit` | Compares index filter predicates for semantic equality. |
| [`computed_definition_equals`](mold/functions/other/computed_definition_equals.md) | `bit` | Compares computed-column definitions for semantic equality. |

#### Comparison aliases
| Alias | Target |
|-------|--------|
| [`cc_equals`](mold/functions/check_constraint/check_constraint_equals.md) | [`check_constraint_equals`](mold/functions/check_constraint/check_constraint_equals.md) |
| [`def_equals`](mold/functions/default/default_equals.md) | [`default_equals`](mold/functions/default/default_equals.md) |
| [`uc_equals`](mold/functions/unique_constraint/unique_constraint_equals.md) | [`unique_constraint_equals`](mold/functions/unique_constraint/unique_constraint_equals.md) |

### Other
| Name | Returns | Purpose |
|------|---------|---------|
| [`object_id`](mold/functions/other/object_id.md) | `int` | Resolves an object id from separated db/schema/name/type parts. |
| [`quote_name`](mold/functions/other/quote_name.md) | `sysname/nvarchar` | Builds a quoted object name from parts. |
| [`string_length`](mold/functions/other/string_length.md) | `int` | Returns logical string length from type name and max_length bytes. |
| [`string_max_length`](mold/functions/other/string_max_length.md) | `int` | Returns max_length bytes from type name and logical length. |
| [`get_table_by_key_constraint`](mold/functions/_shared/get_table_by_key_constraint.md) | `nvarchar` | Returns the owning table for a key constraint. |
| [`type_dependencies`](mold/functions/type/type_dependencies.md) | `table` | Lists dependencies of a user-defined type. |

#### Other aliases
| Alias | Target |
|-------|--------|
| [`type_deps`](mold/functions/type/type_dependencies.md) | [`type_dependencies`](mold/functions/type/type_dependencies.md) |
