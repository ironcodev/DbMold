## CLI Reference

DbMold ships with an optional CLI that installs one or both schemas
directly into your database:

```bash
npx dbmold install
```

### Commands

| Command   | Description                                              |
|-----------|----------------------------------------------------------|
| `install` | Install one or both schemas into the target database.    |
| `connect` | Test the connection to the target database.              |
| `help`    | Show help.                                               |

### Options

| Flag                     | Description                                              |
|--------------------------|----------------------------------------------------------|
| `-c`, `--config <path>`  | Use the specified config file (default: `dbmold.config.json`). |
| `-e`, `--env <name>`     | Merge `dbmold.config.<name>.json` over the base config. Defaults to `DBMOLD_ENV` if set. |
| `-v`, `--version`        | Print the version number and exit.                       |
| `-?`, `/?`               | Show help and exit.                                      |

### Configuration

By default, `DbMold` looks for `dbmold.config.json` in the current
directory. If not found, it prompts for connection details.

You can point to a different file explicitly:

```bash
npx dbmold install -c myconfig.json
npx dbmold connect --config=./envs/prod.json
```

> **Note**: When `-c` / `--config` is provided, DbMold **requires** the
> file to exist. It does not fall back to prompts. This makes the
> behavior predictable in scripts and CI.

In the prompt (or config file), choose which schema(s) to install:

- `mold` — the full name.
- `m` — the shorthand.
- `both` — install both side-by-side.

### Environments

DbMold supports environment-specific config files. If a file named
`<base>.<env>.json` exists next to the base config, it is merged over
the base (recursively; arrays and scalars are replaced).

The base name follows the `-c` / `--config` value:

| Base config              | `--env prod` → env file          |
|--------------------------|----------------------------------|
| `dbmold.config.json`     | `dbmold.config.prod.json`        |
| `myconfig.json`          | `myconfig.prod.json`             |
| `config`                 | `config.prod.json`               |

The env name is chosen in this order:

1. `--env` / `-e` flag.
2. `DBMOLD_ENV` environment variable.
3. (No env.)

**Example**:

```bash
# Uses dbmold.config.json + dbmold.config.prod.json (if it exists)
npx dbmold install --env prod

# Same, using the env variable
DBMOLD_ENV=prod npx dbmold install

# Custom base + env
npx dbmold install -c myconfig.json -e staging
# → myconfig.json + myconfig.staging.json
```

> **Note**: If the env-specific file does not exist, only the base
> config is used. No error is raised.

### Requirements

- **`sqlcmd`** must be on PATH. It is part of the
  [SQL Server Command Line Utilities](https://learn.microsoft.com/sql/tools/sqlcmd).

### Authentication

DbMold supports two authentication modes, controlled by
`trustedConnection`:

- **`trustedConnection: false`** (default): SQL Authentication.
  Requires `user` and `password`.
- **`trustedConnection: true`**: Windows Integrated Authentication.
  Requires no credentials.

### Config file

```json
{
  "server": "localhost",
  "database": "MyApp",
  "user": "sa",
  "password": "YourStrong!Passw0rd",
  "trustedConnection": false,
  "trustServerCertificate": true,
  "encrypt": false,
  "schemas": ["mold", "m"]
}
```

For Windows Authentication, omit `user`/`password` and set
`"trustedConnection": true`.

**Notes**:
- `server` is optional. If omitted, `localhost` is used.
- `dist/install-*.sql` must exist. Run `npm run build` first, or install
  DbMold from npm (which ships with pre-built `dist/`).
- `dbmold.config.json` may contain secrets. Add it to `.gitignore`.

See `dbmold.config.example.json` for the full format.
