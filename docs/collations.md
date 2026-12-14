# Comparison and SQL Collations

| short-name |	name            | ordinal |	ignore case  |	Collation                             |
|------------|------------------|---------|--------------|----------------------------------------|
| cs-as	     | linguistic	    | no	  | no           | Latin1_General_100_CS_AS_SC            |
| ci-as	     | linguistic-ci	| no	  | yes          | Latin1_General_100_CI_AS_SC            |
| cs-ai	     | linguistic-ai	| no	  | no           | Latin1_General_100_CS_AI_SC            |
| ci-ai	     | linguistic-ci-ai | no	  | yes          | Latin1_General_100_CI_AI_SC            |
| bin	     | ordinal	        | yes     | no           | Latin1_General_100_BIN2                |
| bin-ci     | ordinal-ci       | yes     | yes          | UPPER(...) + Latin1_General_100_BIN2   |

**Notes**
- *Use `bin-ci` for `ordinal + ignore-case` comparison. `Latin1_General_100_BIN2` is always assumed just `ordinal` (i.e. `ordinal + case-sensitive`).
- `cs` means `cs-as`.
- `ci` means `ci-ai`.