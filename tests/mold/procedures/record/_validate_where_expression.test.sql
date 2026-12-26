-- =============================================
-- Tests for $(SchemaName)._validate_where_expression
-- =============================================

create or alter procedure dbo._validate_where_expression_setup
as
begin
    set nocount on;
end;
go

create or alter procedure dbo._validate_where_expression_teardown
as
begin
    set nocount on;
end;
go

-- --- internals for Assert.Raises (no-arg wrappers) ---------------------

create or alter procedure dbo._validate_where_expression_null_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._validate_where_expression @expression = null, @result = @result out;
end;
go

create or alter procedure dbo._validate_where_expression_empty_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._validate_where_expression @expression = N'   ', @result = @result out;
end;
go

create or alter procedure dbo._validate_where_expression_invalid_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._validate_where_expression @expression = N'abs(age)', @result = @result out;
end;
go

-- 1. Delegates to the SQL backend and returns the normalized expression.
create or alter procedure sstr.validate_where_expression_should_normalize_expression
as
begin
    exec dbo._validate_where_expression_setup;

    declare @result nvarchar(max);
    exec $(SchemaName)._validate_where_expression @expression = N'  lower(email)  ', @result = @result out;
    exec Assert.MaxEquals @result, N'lower([email])';

    exec dbo._validate_where_expression_teardown;
end;
go

-- 2. Rejects null, empty, and unsupported expressions with 50001.
create or alter procedure sstr.validate_where_expression_should_reject_invalid_expressions
as
begin
    exec Assert.Raises 'dbo._validate_where_expression_null_internal', 50001;
    exec Assert.Raises 'dbo._validate_where_expression_empty_internal', 50001;
    exec Assert.Raises 'dbo._validate_where_expression_invalid_internal', 50001;
end;
go

-- 3. Leaves @result null on failure.
create or alter procedure sstr.validate_where_expression_should_leave_result_null_on_error
as
begin
    exec dbo._validate_where_expression_setup;

    declare @result nvarchar(max) = null;
    declare @failed bit = 0;

    begin try
        exec $(SchemaName)._validate_where_expression @expression = N'1 = 1', @result = @result out;
    end try
    begin catch
        set @failed = 1;
    end catch;

    exec Assert.IsTrue @failed;
    exec Assert.IsMaxNull @result;

    exec dbo._validate_where_expression_teardown;
end;
go
