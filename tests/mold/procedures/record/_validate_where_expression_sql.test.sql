-- =============================================
-- Tests for $(SchemaName)._validate_where_expression_sql
-- =============================================

create or alter procedure dbo._validate_where_expression_sql_setup
as
begin
    set nocount on;
end;
go

create or alter procedure dbo._validate_where_expression_sql_teardown
as
begin
    set nocount on;
end;
go

-- --- internals for Assert.Raises (no-arg wrappers) ---------------------

create or alter procedure dbo._validate_where_expression_sql_null_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._validate_where_expression_sql @expression = null, @result = @result out;
end;
go

create or alter procedure dbo._validate_where_expression_sql_unsupported_function_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._validate_where_expression_sql @expression = N'abs(age)', @result = @result out;
end;
go

create or alter procedure dbo._validate_where_expression_sql_bad_arity_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._validate_where_expression_sql @expression = N'left(name)', @result = @result out;
end;
go

create or alter procedure dbo._validate_where_expression_sql_select_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._validate_where_expression_sql @expression = N'select 1', @result = @result out;
end;
go

create or alter procedure dbo._validate_where_expression_sql_comment_internal
as
begin
    declare @result nvarchar(max);
    declare @expression nvarchar(max) = N'1 ' + N'-' + N'- comment';
    exec $(SchemaName)._validate_where_expression_sql @expression = @expression, @result = @result out;
end;
go

create or alter procedure dbo._validate_where_expression_sql_injection_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._validate_where_expression_sql @expression = N'age; drop table dbo.users', @result = @result out;
end;
go

create or alter procedure dbo._validate_where_expression_sql_variable_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._validate_where_expression_sql @expression = N'@@version', @result = @result out;
end;
go

create or alter procedure dbo._validate_where_expression_sql_comparison_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._validate_where_expression_sql @expression = N'age = 1', @result = @result out;
end;
go

create or alter procedure dbo._validate_where_expression_sql_unclosed_bracket_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._validate_where_expression_sql @expression = N'[unclosed', @result = @result out;
end;
go

create or alter procedure dbo._validate_where_expression_sql_unclosed_string_internal
as
begin
    declare @result nvarchar(max);
    exec $(SchemaName)._validate_where_expression_sql @expression = N'''unclosed', @result = @result out;
end;
go

-- 1. Normalizes a simple identifier.
create or alter procedure sstr.validate_where_expression_sql_should_normalize_identifier
as
begin
    exec dbo._validate_where_expression_sql_setup;

    declare @result nvarchar(max);
    exec $(SchemaName)._validate_where_expression_sql @expression = N'  age  ', @result = @result out;
    exec Assert.MaxEquals @result, N'[age]';

    exec dbo._validate_where_expression_sql_teardown;
end;
go

-- 2. Normalizes bracketed identifiers and escaped closing brackets.
create or alter procedure sstr.validate_where_expression_sql_should_normalize_bracketed_identifiers
as
begin
    exec dbo._validate_where_expression_sql_setup;

    declare @result nvarchar(max);
    exec $(SchemaName)._validate_where_expression_sql @expression = N'[a]]b]', @result = @result out;
    exec Assert.MaxEquals @result, N'[a]]b]';

    exec dbo._validate_where_expression_sql_teardown;
end;
go

-- 3. Normalizes qualified identifiers.
create or alter procedure sstr.validate_where_expression_sql_should_normalize_qualified_identifiers
as
begin
    exec dbo._validate_where_expression_sql_setup;

    declare @result nvarchar(max);
    exec $(SchemaName)._validate_where_expression_sql @expression = N'dbo.t.age', @result = @result out;
    exec Assert.MaxEquals @result, N'[dbo].[t].[age]';

    exec $(SchemaName)._validate_where_expression_sql @expression = N'[dbo].[a b]', @result = @result out;
    exec Assert.MaxEquals @result, N'[dbo].[a b]';

    exec dbo._validate_where_expression_sql_teardown;
end;
go

-- 4. Normalizes arithmetic and parentheses.
create or alter procedure sstr.validate_where_expression_sql_should_normalize_arithmetic
as
begin
    exec dbo._validate_where_expression_sql_setup;

    declare @result nvarchar(max);
    exec $(SchemaName)._validate_where_expression_sql @expression = N'age % 2', @result = @result out;
    exec Assert.MaxEquals @result, N'[age] % 2';

    exec $(SchemaName)._validate_where_expression_sql @expression = N'(age + 1) * 2 - -3 / 4', @result = @result out;
    exec Assert.MaxEquals @result, N'([age] + 1) * 2 - - 3 / 4';

    exec dbo._validate_where_expression_sql_teardown;
end;
go

-- 5. Accepts allowlisted functions with correct arity (case-insensitive).
create or alter procedure sstr.validate_where_expression_sql_should_accept_allowed_functions
as
begin
    exec dbo._validate_where_expression_sql_setup;

    declare @result nvarchar(max);

    exec $(SchemaName)._validate_where_expression_sql @expression = N'LEFT(name, 1)', @result = @result out;
    exec Assert.MaxEquals @result, N'left([name], 1)';

    exec $(SchemaName)._validate_where_expression_sql @expression = N'right(name, 2)', @result = @result out;
    exec Assert.MaxEquals @result, N'right([name], 2)';

    exec $(SchemaName)._validate_where_expression_sql @expression = N'LOWER(email)', @result = @result out;
    exec Assert.MaxEquals @result, N'lower([email])';

    exec $(SchemaName)._validate_where_expression_sql @expression = N'UPPER(code)', @result = @result out;
    exec Assert.MaxEquals @result, N'upper([code])';

    exec $(SchemaName)._validate_where_expression_sql @expression = N'len(Description)', @result = @result out;
    exec Assert.MaxEquals @result, N'len([Description])';

    exec $(SchemaName)._validate_where_expression_sql @expression = N'isnull(nickname, ''x'')', @result = @result out;
    exec Assert.MaxEquals @result, N'isnull([nickname], N''x'')';

    exec $(SchemaName)._validate_where_expression_sql @expression = N'coalesce(a, b, c)', @result = @result out;
    exec Assert.MaxEquals @result, N'coalesce([a], [b], [c])';

    exec dbo._validate_where_expression_sql_teardown;
end;
go

-- 6. Escapes and normalizes string literals.
create or alter procedure sstr.validate_where_expression_sql_should_normalize_string_literals
as
begin
    exec dbo._validate_where_expression_sql_setup;

    declare @result nvarchar(max);
    exec $(SchemaName)._validate_where_expression_sql @expression = N'isnull(name, ''O''''Brien'')', @result = @result out;
    exec Assert.MaxEquals @result, N'isnull([name], N''O''''Brien'')';

    exec dbo._validate_where_expression_sql_teardown;
end;
go

-- 7. Rejects null and empty expressions.
create or alter procedure sstr.validate_where_expression_sql_should_reject_null_and_empty
as
begin
    exec dbo._validate_where_expression_sql_setup;

    declare @result nvarchar(max);
    declare @failed bit = 0;

    set @result = null;
    begin try
        exec $(SchemaName)._validate_where_expression_sql @expression = null, @result = @result out;
    end try
    begin catch
        set @failed = 1;
    end catch;

    exec Assert.IsTrue @failed;
    exec Assert.IsMaxNull @result;

    set @result = null;
    set @failed = 0;
    begin try
        exec $(SchemaName)._validate_where_expression_sql @expression = N'   ', @result = @result out;
    end try
    begin catch
        set @failed = 1;
    end catch;

    exec Assert.IsTrue @failed;
    exec Assert.IsMaxNull @result;

    exec dbo._validate_where_expression_sql_teardown;
end;
go

-- 8. Rejects unsupported syntax and injection-oriented input.
create or alter procedure sstr.validate_where_expression_sql_should_reject_unsupported_syntax
as
begin
    exec Assert.Raises 'dbo._validate_where_expression_sql_unsupported_function_internal', 50001;
    exec Assert.Raises 'dbo._validate_where_expression_sql_bad_arity_internal', 50001;
    exec Assert.Raises 'dbo._validate_where_expression_sql_select_internal', 50001;
    exec Assert.Raises 'dbo._validate_where_expression_sql_comment_internal', 50001;
    exec Assert.Raises 'dbo._validate_where_expression_sql_injection_internal', 50001;
    exec Assert.Raises 'dbo._validate_where_expression_sql_variable_internal', 50001;
    exec Assert.Raises 'dbo._validate_where_expression_sql_comparison_internal', 50001;
    exec Assert.Raises 'dbo._validate_where_expression_sql_unclosed_bracket_internal', 50001;
    exec Assert.Raises 'dbo._validate_where_expression_sql_unclosed_string_internal', 50001;
end;
go
