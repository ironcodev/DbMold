create or alter function $(SchemaName)._normalize_computed_definition_for_compare(@expr nvarchar(max))
returns nvarchar(max)
as
begin
    -- 1. Strip exactly one balanced outer wrapper.
    --    ((A) OR (B)) -> (A) OR (B)   (stop; do NOT loop)
    --    (Price > 10) -> Price > 10
    --    [price] > 10 -> unchanged (no wrapper)
    declare @s nvarchar(max) = $(SchemaName)._strip_redundant_parens(@expr);

    -- 2. Canonicalize for comparison.
    set @s = $(SchemaName)._collapse_ws_outside_literals(@s);
    set @s = $(SchemaName)._lower_outside_literals(@s);
    set @s = $(SchemaName)._canon_ident_brackets(@s);
    set @s = $(SchemaName)._collapse_ws_outside_literals(@s);
    return @s;
end
go