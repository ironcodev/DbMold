-- =============================================
-- Tests for $(SchemaName)._build_where_node
-- =============================================

create or alter procedure dbo._build_where_node_setup
as
begin
    set nocount on;
end;
go

create or alter procedure dbo._build_where_node_teardown
as
begin
    set nocount on;
end;
go

-- --- internals for Assert.Raises (no-arg wrappers) ---------------------

create or alter procedure dbo._build_where_node_invalid_json_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_node @json = N'{', @result = @result out;
end;
go

create or alter procedure dbo._build_where_node_empty_object_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_node @json = N'{}', @result = @result out;
end;
go

create or alter procedure dbo._build_where_node_empty_array_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_node @json = N'[]', @result = @result out;
end;
go

create or alter procedure dbo._build_where_node_multiple_operators_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_node @json = N'{"age": {">=": 18, "<=": 65}}', @result = @result out;
end;
go

create or alter procedure dbo._build_where_node_unknown_operator_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_node @json = N'{"age": {"regex": "^1"}}', @result = @result out;
end;
go

create or alter procedure dbo._build_where_node_bad_operand_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_node @json = N'{"age": {">": null}}', @result = @result out;
end;
go

create or alter procedure dbo._build_where_node_leading_connector_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_node @json = N'["or", {"a": 1}]', @result = @result out;
end;
go

create or alter procedure dbo._build_where_node_consecutive_connectors_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_node @json = N'[{"a": 1}, "and", "or", {"b": 2}]', @result = @result out;
end;
go

create or alter procedure dbo._build_where_node_trailing_connector_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_node @json = N'[{"a": 1}, "and"]', @result = @result out;
end;
go

create or alter procedure dbo._build_where_node_scalar_item_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_node @json = N'[{"a": 1}, 123]', @result = @result out;
end;
go

create or alter procedure dbo._build_where_node_max_depth_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_node
        @json = N'{"a": 1}',
        @depth = 32,
        @result = @result out;
end;
go

-- 1. Builds an object condition with AND-connected properties.
create or alter procedure sstr.build_where_node_should_build_object
as
begin
    exec dbo._build_where_node_setup;

    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_node
        @json = N'{"is_active": true, "age": 32, "deleted_at": null}',
        @result = @result out;

    exec Assert.MaxEquals @result, N'[is_active] = 1 and [age] = 32 and [deleted_at] is null';

    exec dbo._build_where_node_teardown;
end;
go

-- 2. Builds operator conditions with case-insensitive names.
create or alter procedure sstr.build_where_node_should_build_operators
as
begin
    exec dbo._build_where_node_setup;

    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_node
        @json = N'{"a": {"LIKE": "A%"}, "b": {"NOT IN": [1, 2]}}',
        @result = @result out;

    exec Assert.MaxEquals @result, N'[a] like N''A%'' and [b] not in (1, 2)';

    exec dbo._build_where_node_teardown;
end;
go

-- 3. Builds an array condition with explicit connectors and grouping.
create or alter procedure sstr.build_where_node_should_build_array
as
begin
    exec dbo._build_where_node_setup;

    declare @result nvarchar(max);
    exec $(SchemaName)._build_where_node
        @json = N'[{"a": 1}, "AND", {"b": 2}]',
        @result = @result out;

    exec Assert.MaxEquals @result, N'([a] = 1) and ([b] = 2)';

    exec $(SchemaName)._build_where_node
        @json = N'[[{"a": 1}, {"b": 2}], "OR", {"c": 3}]',
        @result = @result out;

    exec Assert.MaxEquals @result, N'(([a] = 1) and ([b] = 2)) or ([c] = 3)';

    exec dbo._build_where_node_teardown;
end;
go

-- 4. Rejects invalid input and sequence errors.
create or alter procedure sstr.build_where_node_should_reject_invalid_input
as
begin
    exec Assert.Raises 'dbo._build_where_node_invalid_json_internal', 50002;
    exec Assert.Raises 'dbo._build_where_node_empty_object_internal', 50002;
    exec Assert.Raises 'dbo._build_where_node_empty_array_internal', 50002;
    exec Assert.Raises 'dbo._build_where_node_multiple_operators_internal', 50002;
    exec Assert.Raises 'dbo._build_where_node_unknown_operator_internal', 50002;
    exec Assert.Raises 'dbo._build_where_node_bad_operand_internal', 50002;
    exec Assert.Raises 'dbo._build_where_node_leading_connector_internal', 50002;
    exec Assert.Raises 'dbo._build_where_node_consecutive_connectors_internal', 50002;
    exec Assert.Raises 'dbo._build_where_node_trailing_connector_internal', 50002;
    exec Assert.Raises 'dbo._build_where_node_scalar_item_internal', 50002;
    exec Assert.Raises 'dbo._build_where_node_max_depth_internal', 50002;
end;
go

-- 5. Leaves @result null on failure.
create or alter procedure sstr.build_where_node_should_leave_result_null_on_error
as
begin
    exec dbo._build_where_node_setup;

    declare @result nvarchar(max) = null;
    declare @failed bit = 0;

    begin try
        exec $(SchemaName)._build_where_node @json = N'{}', @result = @result out;
    end try
    begin catch
        set @failed = 1;
    end catch;

    exec Assert.IsTrue @failed;
    exec Assert.IsMaxNull @result;

    exec dbo._build_where_node_teardown;
end;
go
