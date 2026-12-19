# Comparison and SQL Collations

| short-name |	Collation                           | ordinal |	ignore case  |	comparison type | 
|------------|--------------------------------------|---------|--------------|------------------|  
| cs-as	     | Latin1_General_100_CS_AS_SC          | no	  | no           | linguistic	    | 
| ci-as	     | Latin1_General_100_CI_AS_SC          | no	  | yes          | linguistic-ci	|  
| cs-ai	     | Latin1_General_100_CS_AI_SC          | no	  | no           | linguistic-ai	|  
| ci-ai	     | Latin1_General_100_CI_AI_SC          | no	  | yes          | linguistic-ci-ai | 
| bin	     | Latin1_General_100_BIN2              | yes     | no           | ordinal	        | 
| bin-ci     | UPPER(...) + Latin1_General_100_BIN2 | yes     | yes          | ordinal-ci       |  

**Notes**
- *Use `bin-ci` for `ordinal + ignore-case` comparison. `Latin1_General_100_BIN2` is always assumed just `ordinal` (i.e. `ordinal + case-sensitive`).
- `cs` means `cs-as`.
- `ci` means `ci-ai`.