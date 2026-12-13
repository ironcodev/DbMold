/*
    Function: $(SchemaName).list_equals_ordinal

    Purpose:
        Compares two delimited string lists and returns 1 if they contain the
        same multiset of items (same items, same counts, order-independent),
        otherwise returns 0.

    Parameters:
        @List1          - First delimited list (nvarchar(max)).
        @List2          - Second delimited list (nvarchar(max)).
        @separator      - Single-character delimiter used to split both lists.
        @case_sensitive - 1 = compare items case-sensitively (CS collation);
                          0 = compare items case-insensitively (CI collation).

    Behavior:
        - NULL or whitespace-only inputs are treated as empty lists.
        - Both empty  -> returns 1.
        - One empty   -> returns 0.
        - Items are trimmed of surrounding whitespace before comparison.
        - Comparison is case-sensitive (using Latin1_General_CS_AS collation).
        - Duplicate items are counted, so ('a,a,b') <> ('a,b,b').
        - Comparison is order-independent.

    Notes:
        - Uses STRING_SPLIT (requires SQL Server 2016+ / compat level 130+).
        - Collation is applied explicitly to avoid the default database/column
          collation silently collapsing case-differing items in GROUP BY / UNION.
*/
create or alter function $(SchemaName).list_equals_ordinal
(
    @List1 nvarchar(max),
    @List2 nvarchar(max),
    @separator nvarchar(1)
)
returns bit
as
begin
    return $(SchemaName).list_collate_equals(@List1, @List2, @separator, N'Latin1_General_CS_AS')
end

go