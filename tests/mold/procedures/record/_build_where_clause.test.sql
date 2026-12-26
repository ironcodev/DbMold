-- =============================================
-- Tests for $(SchemaName)._build_where_clause
-- =============================================

create or alter procedure dbo._build_where_clause_setup
as
begin
    set nocount on;
end;
go

create or alter procedure dbo._build_where_clause_teardown
as
begin
    set nocount on;
end;
go

-- --- internals for Assert.Raises (no-arg wrappers) ---------------------

create or alter procedure dbo._build_where_clause_null_json_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = null, @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_invalid_json_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'{"a": ', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_scalar_root_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'"hello"', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_number_root_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'123', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_empty_object_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'{}', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_empty_array_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'[]', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_empty_operator_object_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'{"age": {}}', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_multiple_operators_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'{"age": {">=": 18, "<=": 65}}', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_unknown_operator_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'{"age": {"eq": 18}}', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_not_bad_operand_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'{"a": {"not": [1]}}', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_comparison_null_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'{"a": {">": null}}', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_like_number_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'{"a": {"like": 123}}', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_in_non_array_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'{"a": {"in": 1}}', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_in_null_item_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'{"a": {"in": [1, null]}}', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_in_nested_array_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'{"a": {"in": [1, [2]]}}', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_in_object_item_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'{"a": {"in": [1, {"b": 2}]}}', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_between_one_item_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'{"a": {"between": [18]}}', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_between_three_items_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'{"a": {"between": [1, 2, 3]}}', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_between_null_item_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'{"a": {"not between": [1, null]}}', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_between_non_array_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'{"a": {"between": 18}}', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_array_item_scalar_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'[{"a": 1}, 42]', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_array_leading_connector_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'["and", {"a": 1}]', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_array_trailing_connector_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'[{"a": 1}, "or"]', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_array_consecutive_connectors_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'[{"a": 1}, "and", "or", {"b": 2}]', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_unsupported_expression_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause @json = N'{"a = 1": 1}', @result = @result out;
end;
go

create or alter procedure dbo._build_where_clause_max_depth_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_node
        @json = N'{"a": 1}',
        @depth = 32,
        @result = @result out;
end;
go

-- 1. Builds primitive conditions and escapes string literals.
create or alter procedure sstr.build_where_clause_should_build_primitives
as
begin
    exec dbo._build_where_clause_setup;

    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause
        @json = N'{"is_active": true, "age": 32, "deleted_at": null, "flag": false, "price": -12.5, "name": "O''Brien"}',
        @result = @result out;

    exec Assert.MaxEquals
        @result,
        N'[is_active] = 1 and [age] = 32 and [deleted_at] is null and [flag] = 0 and [price] = -12.5 and [name] = N''O''''Brien''';

    exec dbo._build_where_clause_teardown;
end;
go

-- 2. Treats SQL syntax inside string values strictly as data.
create or alter procedure sstr.build_where_clause_should_escape_sql_in_strings
as
begin
    exec dbo._build_where_clause_setup;

    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause
        @json = N'{"name": "'' or 1=1"}',
        @result = @result out;

    exec Assert.MaxEquals @result, N'[name] = N'''''' or 1=1''';

    exec dbo._build_where_clause_teardown;
end;
go

-- 3. Delimits identifiers and normalizes property expressions.
create or alter procedure sstr.build_where_clause_should_build_expression_keys
as
begin
    exec dbo._build_where_clause_setup;

    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause
        @json = N'{"age % 2": 0, "left(name, 1)": "A"}',
        @result = @result out;

    exec Assert.MaxEquals @result, N'[age] % 2 = 0 and left([name], 1) = N''A''';

    exec dbo._build_where_clause_teardown;
end;
go

-- 4. Supports not and null checks.
create or alter procedure sstr.build_where_clause_should_build_not_conditions
as
begin
    exec dbo._build_where_clause_setup;

    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause
        @json = N'{"deleted_at": {"not": null}, "status": {"not": "archived"}, "age": {"NOT": 18}}',
        @result = @result out;

    exec Assert.MaxEquals @result, N'[deleted_at] is not null and [status] <> N''archived'' and [age] <> 18';

    exec dbo._build_where_clause_teardown;
end;
go

-- 5. Supports comparison and like operators.
create or alter procedure sstr.build_where_clause_should_build_comparisons
as
begin
    exec dbo._build_where_clause_setup;

    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause
        @json = N'{"a": {">": 1}, "b": {"<": 2}, "c": {">=": 3}, "d": {"<=": 4}, "e": {"<>": 5}}',
        @result = @result out;

    exec Assert.MaxEquals @result, N'[a] > 1 and [b] < 2 and [c] >= 3 and [d] <= 4 and [e] <> 5';

    exec $(SchemaName)._build_where_clause
        @json = N'{"name": {"like": "A%"}, "email": {"NOT LIKE": "%@example.com"}}',
        @result = @result out;

    exec Assert.MaxEquals @result, N'[name] like N''A%'' and [email] not like N''%@example.com''';

    exec dbo._build_where_clause_teardown;
end;
go

-- 6. Supports in, not in, and empty membership lists.
create or alter procedure sstr.build_where_clause_should_build_in_conditions
as
begin
    exec dbo._build_where_clause_setup;

    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause
        @json = N'{"status": {"in": ["new", "pending"]}, "id": {"not in": [10, 20, 30]}}',
        @result = @result out;

    exec Assert.MaxEquals @result, N'[status] in (N''new'', N''pending'') and [id] not in (10, 20, 30)';

    exec $(SchemaName)._build_where_clause
        @json = N'{"a": {"in": []}, "b": {"not in": []}}',
        @result = @result out;

    exec Assert.MaxEquals @result, N'1 = 0 and 1 = 1';

    exec dbo._build_where_clause_teardown;
end;
go

-- 7. Supports between and not between.
create or alter procedure sstr.build_where_clause_should_build_between_conditions
as
begin
    exec dbo._build_where_clause_setup;

    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause
        @json = N'{"age": {"between": [18, 65]}, "created_at": {"NOT BETWEEN": ["2026-01-01", "2026-12-31"]}}',
        @result = @result out;

    exec Assert.MaxEquals
        @result,
        N'[age] between 18 and 65 and [created_at] not between N''2026-01-01'' and N''2026-12-31''';

    exec dbo._build_where_clause_teardown;
end;
go

-- 8. Combines logical arrays with implicit and explicit connectors and grouping.
create or alter procedure sstr.build_where_clause_should_build_logical_arrays
as
begin
    exec dbo._build_where_clause_setup;

    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_clause
        @json = N'[{"age": 30}, {"is_active": true}]',
        @result = @result out;

    exec Assert.MaxEquals @result, N'([age] = 30) and ([is_active] = 1)';

    exec $(SchemaName)._build_where_clause
        @json = N'[{"age": 30}, "OR", {"is_active": true}]',
        @result = @result out;

    exec Assert.MaxEquals @result, N'([age] = 30) or ([is_active] = 1)';

    exec $(SchemaName)._build_where_clause
        @json = N'[[{"status": "open"}, {"priority": {">=": 3}}], "or", {"assignee_id": null}]',
        @result = @result out;

    exec Assert.MaxEquals @result, N'(([status] = N''open'') and ([priority] >= 3)) or ([assignee_id] is null)';

    exec dbo._build_where_clause_teardown;
end;
go

-- 8b. Accepts leading JSON whitespace.
create or alter procedure sstr.build_where_clause_should_accept_leading_whitespace
as
begin
    exec dbo._build_where_clause_setup;

    declare @result nvarchar(max);
    declare @json nvarchar(max) = N'  ' + nchar(10) + N'{"a": 1}';

    exec $(SchemaName)._build_where_clause
        @json = @json,
        @result = @result out;

    exec Assert.MaxEquals @result, N'[a] = 1';

    exec dbo._build_where_clause_teardown;
end;
go

-- 9. Accepts nesting up to the configured maximum.
create or alter procedure sstr.build_where_clause_should_accept_max_depth
as
begin
    exec dbo._build_where_clause_setup;

    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_node
        @json = N'{"a": 1}',
        @depth = 31,
        @result = @result out;
    exec Assert.IsMaxNotNull @result;

    exec dbo._build_where_clause_teardown;
end;
go

-- 10. Rejects malformed JSON, invalid roots, empty conditions, operators, operands, arrays, and excess depth.
create or alter procedure sstr.build_where_clause_should_reject_invalid_input
as
begin
    exec Assert.Raises 'dbo._build_where_clause_null_json_internal', 50003;
    exec Assert.Raises 'dbo._build_where_clause_invalid_json_internal', 50003;
    exec Assert.Raises 'dbo._build_where_clause_scalar_root_internal', 50003;
    exec Assert.Raises 'dbo._build_where_clause_number_root_internal', 50003;
    exec Assert.Raises 'dbo._build_where_clause_empty_object_internal', 50002;
    exec Assert.Raises 'dbo._build_where_clause_empty_array_internal', 50002;
    exec Assert.Raises 'dbo._build_where_clause_empty_operator_object_internal', 50002;
    exec Assert.Raises 'dbo._build_where_clause_multiple_operators_internal', 50002;
    exec Assert.Raises 'dbo._build_where_clause_unknown_operator_internal', 50002;
    exec Assert.Raises 'dbo._build_where_clause_not_bad_operand_internal', 50002;
    exec Assert.Raises 'dbo._build_where_clause_comparison_null_internal', 50002;
    exec Assert.Raises 'dbo._build_where_clause_like_number_internal', 50002;
    exec Assert.Raises 'dbo._build_where_clause_in_non_array_internal', 50002;
    exec Assert.Raises 'dbo._build_where_clause_in_null_item_internal', 50002;
    exec Assert.Raises 'dbo._build_where_clause_in_nested_array_internal', 50002;
    exec Assert.Raises 'dbo._build_where_clause_in_object_item_internal', 50002;
    exec Assert.Raises 'dbo._build_where_clause_between_one_item_internal', 50002;
    exec Assert.Raises 'dbo._build_where_clause_between_three_items_internal', 50002;
    exec Assert.Raises 'dbo._build_where_clause_between_null_item_internal', 50002;
    exec Assert.Raises 'dbo._build_where_clause_between_non_array_internal', 50002;
    exec Assert.Raises 'dbo._build_where_clause_array_item_scalar_internal', 50002;
    exec Assert.Raises 'dbo._build_where_clause_array_leading_connector_internal', 50002;
    exec Assert.Raises 'dbo._build_where_clause_array_trailing_connector_internal', 50002;
    exec Assert.Raises 'dbo._build_where_clause_array_consecutive_connectors_internal', 50002;
    exec Assert.Raises 'dbo._build_where_clause_unsupported_expression_internal', 50001;
    exec Assert.Raises 'dbo._build_where_clause_max_depth_internal', 50002;
end;
go

-- 11. Never returns a partially generated condition on failure.
create or alter procedure sstr.build_where_clause_should_leave_result_null_on_error
as
begin
    exec dbo._build_where_clause_setup;

    declare @result nvarchar(max) = null;
    declare @failed bit = 0;

    begin try
        exec $(SchemaName)._build_where_clause
            @json = N'{"a": 1, "b": {"in": [1, null]}}',
            @result = @result out;
    end try
    begin catch
        set @failed = 1;
    end catch;

    exec Assert.IsTrue @failed;
    exec Assert.IsMaxNull @result;

    exec dbo._build_where_clause_teardown;
end;
go
