---
name: nodejs-cli-developer
description: Use when writing or reviewing T-SQL for Microsoft SQL Server. Covers idempotent DDL patterns, catalog views, the type system, JSON, dynamic SQL, transactions/locking, UDF restrictions, and common gotchas.
---

# nodejs developer — Skill (for AI Agents)

- **CLI development**: argument parsing (`-c`/`--config`, `-e`/`--env`, `-v`, `-?`), exit codes, `--help` output, npx packaging.

- **Config file handling**: loading dbmold.config.json, recursive merge of <base>.<env>.json over the base (arrays and scalars replaced), env resolution order (--env → DBMOLD_ENV → none).

- **Process spawning**: invoking `sqlcmd` from Node (`child_process.spawn`), passing credentials safely (avoiding secrets in argv where possible; note `sqlcmd` limitations), handling `PATH` lookup and missing-sqlcmd errors.

- **Interactive prompts**: prompting for connection details when no config file is present (but not when `-c` is given — that must fail hard).

- **Cross-platform behavior**: Windows vs. macOS/Linux path handling, sqlcmd availability.
