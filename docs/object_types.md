# Some commonly used object types:

| type | type_desc | description | version | notes |
|---|---|---|---|---|
| AF | AGGREGATE_FUNCTION | CLR aggregate function | 2005+ | Implemented based on CLR assembly |
| C | CHECK_CONSTRAINT | CHECK constraint | 2000+ | `type` may be NULL in some views |
| D | DEFAULT_CONSTRAINT | DEFAULT constraint (or stand-alone default) | 2000+ | Includes both constraint and stand-alone object forms |
| EC | EDGE_CONSTRAINT | Edge constraint | 2017+ | Graph database edge constraint |
| ET | EXTERNAL_TABLE | External table | 2017+ | Used for PolyBase / external data |
| F | FOREIGN_KEY_CONSTRAINT | FOREIGN KEY constraint | 2000+ | — |
| FN | SQL_SCALAR_FUNCTION | SQL scalar function | 2000+ | Includes natively compiled scalar UDFs |
| FS | CLR_SCALAR_FUNCTION | CLR scalar function | 2005+ | Based on assembly |
| FT | CLR_TABLE_VALUED_FUNCTION | CLR table-valued function | 2005+ | Based on assembly |
| IF | SQL_INLINE_TABLE_VALUED_FUNCTION | SQL inline table-valued function | 2000+ | — |
| IT | INTERNAL_TABLE | Internal table | 2000+ | Extended indexes (XML, spatial, etc.) appear as `IT` in `sys.objects` |
| P | SQL_STORED_PROCEDURE | SQL stored procedure | 2000+ | — |
| PC | CLR_STORED_PROCEDURE | CLR stored procedure | 2005+ | Based on assembly |
| PG | PLAN_GUIDE | Plan guide | 2005+ | — |
| PK | PRIMARY_KEY_CONSTRAINT | PRIMARY KEY constraint | 2000+ | — |
| R | RULE | Rule (old-style stand-alone object) | 2000+ | Legacy feature; CHECK constraint recommended |
| RF | REPLICATION_FILTER_PROCEDURE | Replication filter procedure | 2000+ | — |
| S | SYSTEM_TABLE | System base table | 2000+ | — |
| SN | SYNONYM | Synonym | 2005+ | — |
| SO | SEQUENCE_OBJECT | Sequence object | 2012+ | — |
| SQ | SERVICE_QUEUE | Service Broker service queue | 2012+ | — |
| ST | STATS_TREE | Statistics tree | 2016+ | Internal statistics structure |
| TA | CLR_TRIGGER | CLR DML trigger | 2014+ | Based on assembly |
| TF | SQL_TABLE_VALUED_FUNCTION | SQL table-valued function (multi-statement) | 2012+ | Distinct from `IF` (inline TVF) |
| TR | SQL_TRIGGER | SQL DML trigger | 2012+ | — |
| TT | TYPE_TABLE | Table type (user-defined table type) | 2014+ | — |
| U | USER_TABLE | User table | 2000+ | — |
| UQ | UNIQUE_CONSTRAINT | UNIQUE constraint | 2014+ | — |
| V | VIEW | View | 2000+ | — |
| X | EXTENDED_STORED_PROCEDURE | Extended stored procedure | 2014+ | Legacy feature; not recommended for new development |