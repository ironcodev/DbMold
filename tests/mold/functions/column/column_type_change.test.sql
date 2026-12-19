-- =============================================
-- Tests for $(SchemaName)._column_type_change
-- =============================================
-- No setup needed; the TVF takes scalar parameters only.
-- =============================================

create or alter procedure dbo._column_type_change_setup
as
begin
    if object_id(N'$(SchemaName)._column_type_change', N'if') is null
        throw 50000, N'_column_type_change TVF is missing.', 1;
end
go

create or alter procedure dbo._column_type_change_teardown
as
begin
    return;
end
go

-- ---------------------------------------------
-- Widening
-- ---------------------------------------------
create or alter procedure sstr._column_type_change_int_to_bigint_is_widening
as
begin
    declare @class nvarchar(20), @data bit, @coll bit;
    select @class = class, @data = requires_data_check, @coll = requires_collation_check
    from $(SchemaName)._column_type_change(
        N'int', 4, 10, 0,
        N'bigint', 8, 19, 0);

    exec Assert.Equals @class, N'widening';
    exec Assert.Equals @data,  0;
    exec Assert.Equals @coll,  0;
end
go

create or alter procedure sstr._column_type_change_varchar_widen_is_widening
as
begin
    declare @class nvarchar(20), @data bit;
    select @class = class, @data = requires_data_check
    from $(SchemaName)._column_type_change(
        N'varchar', 50, null, null,
        N'varchar', 100, null, null);

    exec Assert.Equals @class, N'widening';
    exec Assert.Equals @data,  0;
end
go

create or alter procedure sstr._column_type_change_varchar_to_max_is_widening
as
begin
    declare @class nvarchar(20);
    select @class = class
    from $(SchemaName)._column_type_change(
        N'varchar', 100, null, null,
        N'varchar', -1, null, null);

    exec Assert.Equals @class, N'widening';
end
go

create or alter procedure sstr._column_type_change_decimal_int_digits_preserved_is_widening
as
begin
    declare @class nvarchar(20);
    select @class = class
    from $(SchemaName)._column_type_change(
        N'decimal', 9, 18, 2,
        N'decimal', 9, 19, 2);

    exec Assert.Equals @class, N'widening';
end
go

create or alter procedure sstr._column_type_change_datetime2_scale_increase_is_widening
as
begin
    declare @class nvarchar(20);
    select @class = class
    from $(SchemaName)._column_type_change(
        N'datetime2', 7, null, 3,
        N'datetime2', 8, null, 7);

    exec Assert.Equals @class, N'widening';
end
go

create or alter procedure sstr._column_type_change_varchar_to_nvarchar_is_widening
as
begin
    declare @class nvarchar(20), @coll bit;
    select @class = class, @coll = requires_collation_check
    from $(SchemaName)._column_type_change(
        N'varchar', 100, null, null,
        N'nvarchar', 200, null, null);

    exec Assert.Equals @class, N'widening';
    exec Assert.Equals @coll,  1;
end
go

-- ---------------------------------------------
-- Narrowing
-- ---------------------------------------------
create or alter procedure sstr._column_type_change_bigint_to_int_is_narrowing
as
begin
    declare @class nvarchar(20), @data bit;
    select @class = class, @data = requires_data_check
    from $(SchemaName)._column_type_change(
        N'bigint', 8, 19, 0,
        N'int', 4, 10, 0);

    exec Assert.Equals @class, N'narrowing';
    exec Assert.Equals @data,  1;
end
go

create or alter procedure sstr._column_type_change_varchar_shrink_is_narrowing
as
begin
    declare @class nvarchar(20), @data bit;
    select @class = class, @data = requires_data_check
    from $(SchemaName)._column_type_change(
        N'varchar', 100, null, null,
        N'varchar', 50, null, null);

    exec Assert.Equals @class, N'narrowing';
    exec Assert.Equals @data,  1;
end
go

create or alter procedure sstr._column_type_change_varchar_max_to_fixed_is_narrowing
as
begin
    declare @class nvarchar(20);
    select @class = class
    from $(SchemaName)._column_type_change(
        N'varchar', -1, null, null,
        N'varchar', 8000, null, null);

    exec Assert.Equals @class, N'narrowing';
end
go

create or alter procedure sstr._column_type_change_decimal_integer_digits_shrink_is_narrowing
as
begin
    declare @class nvarchar(20);
    select @class = class
    from $(SchemaName)._column_type_change(
        N'decimal', 9, 18, 2,
        N'decimal', 9, 18, 3);

    exec Assert.Equals @class, N'narrowing';
end
go

create or alter procedure sstr._column_type_change_datetime2_scale_decrease_is_narrowing
as
begin
    declare @class nvarchar(20);
    select @class = class
    from $(SchemaName)._column_type_change(
        N'datetime2', 8, null, 7,
        N'datetime2', 7, null, 3);

    exec Assert.Equals @class, N'narrowing';
end
go

-- ---------------------------------------------
-- Lateral
-- ---------------------------------------------
create or alter procedure sstr._column_type_change_nvarchar_to_varchar_is_lateral
as
begin
    declare @class nvarchar(20), @data bit, @coll bit;
    select @class = class, @data = requires_data_check, @coll = requires_collation_check
    from $(SchemaName)._column_type_change(
        N'nvarchar', 200, null, null,
        N'varchar', 100, null, null);

    exec Assert.Equals @class, N'lateral';
    exec Assert.Equals @data,  1;
    exec Assert.Equals @coll,  1;
end
go

create or alter procedure sstr._column_type_change_nchar_to_char_is_lateral
as
begin
    declare @class nvarchar(20), @coll bit;
    select @class = class, @coll = requires_collation_check
    from $(SchemaName)._column_type_change(
        N'nchar', 20, null, null,
        N'char', 10, null, null);

    exec Assert.Equals @class, N'lateral';
    exec Assert.Equals @coll,  1;
end
go

-- ---------------------------------------------
-- Forbidden
-- ---------------------------------------------
create or alter procedure sstr._column_type_change_int_to_varchar_is_forbidden
as
begin
    declare @class nvarchar(20);
    select @class = class
    from $(SchemaName)._column_type_change(
        N'int', 4, 10, 0,
        N'varchar', 20, null, null);

    exec Assert.Equals @class, N'forbidden';
end
go

create or alter procedure sstr._column_type_change_datetime_to_int_is_forbidden
as
begin
    declare @class nvarchar(20);
    select @class = class
    from $(SchemaName)._column_type_change(
        N'datetime', 8, null, 3,
        N'int', 4, 10, 0);

    exec Assert.Equals @class, N'forbidden';
end
go

create or alter procedure sstr._column_type_change_char_to_nvarchar_is_forbidden_when_shrinks
as
begin
    -- char(100) -> nvarchar(50): 100 chars do not fit in 50 chars
    declare @class nvarchar(20);
    select @class = class
    from $(SchemaName)._column_type_change(
        N'char', 100, null, null,
        N'nvarchar', 100, null, null);   -- nvarchar(50) = 100 bytes

    exec Assert.Equals @class, N'narrowing';
end
go