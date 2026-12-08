create or alter function $(SchemaName)._normalize_default_for_compare(@expr nvarchar(max))
returns nvarchar(max)
as
begin
    -- 1. Strip one balanced outer wrapper.
    declare @s nvarchar(max) = $(SchemaName)._strip_one_outer_paren(@expr);

    -- 2. Keep peeling while the inner expression is a simple value,
    --    so ((42)) and (((42))) collapse to 42, but ((1)+(2)) stays
    --    at (1)+(2) (never 1)+(2).
    declare @next nvarchar(max) = $(SchemaName)._strip_one_outer_paren(@s);
    while @next <> @s and $(SchemaName)._is_simple_value(@next) = 1
    begin
        set @s = @next;
        set @next = $(SchemaName)._strip_one_outer_paren(@s);
    end

    -- 3. Canonicalize text for comparison: whitespace + case (outside
    --    literals) + simple-identifier brackets.
    set @s = $(SchemaName)._collapse_ws_outside_literals(@s);
    set @s = $(SchemaName)._lower_outside_literals(@s);
    set @s = $(SchemaName)._canon_ident_brackets(@s);
    set @s = $(SchemaName)._collapse_ws_outside_literals(@s);
    return @s;
end
go