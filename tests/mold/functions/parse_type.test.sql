-- =============================================
-- Unit tests for $(SchemaName).parse_type
-- Run with:  npx sstr run
-- =============================================

-- =============================================
-- Warm-up / cool-down for the parse_type suite
-- =============================================

create or alter procedure dbo.parse_type_setup
as
begin
    -- Fail fast with a clear message if the TVF is missing or broken.
    if object_id(N'$(SchemaName).parse_type', N'if') is null
        throw 50000, N'parse_type TVF is missing; cannot run suite.', 1;

    -- Smoke-call it once so a compile-time breakage surfaces here, not in every test.
    declare @ok bit;
    select @ok = is_valid from $(SchemaName).parse_type(N'int');
    if @ok is null
        throw 50001, N'parse_type returned no row for N''int''; cannot run suite.', 1;
end
go

create or alter procedure dbo.parse_type_teardown
as
begin
    -- Pure-function suite: nothing to clean up.
    -- Kept for symmetry and so the cooldown script can drop it explicitly.
    return;
end
go
-- =============================================
-- Tests for $(SchemaName).parse_type
-- =============================================

-- ---------------------------------------------
-- Unknown / garbage input
-- ---------------------------------------------
create or alter procedure sstr.parse_type_unknown_type_is_invalid
as
begin
    declare @r table (is_valid bit, validation_error nvarchar(max));
    insert @r select is_valid, validation_error
               from $(SchemaName).parse_type(N'not_a_real_type');

    declare @valid bit, @err nvarchar(max);
    select @valid = is_valid, @err = validation_error from @r;

    exec Assert.Equals       @valid, 0;
    exec Assert.MaxNotEquals @err, null;

    declare @ok bit = case when @err like N'%Unknown type name%' then 1 else 0 end;
    exec Assert.IsTrue @ok;
end
go

create or alter procedure sstr.parse_type_empty_string_is_invalid
as
begin
    declare @r table (is_valid bit, validation_error nvarchar(max));
    insert @r select is_valid, validation_error
               from $(SchemaName).parse_type(N'');

    declare @valid bit, @err nvarchar(max);
    select @valid = is_valid, @err = validation_error from @r;

    exec Assert.Equals       @valid, 0;
    exec Assert.MaxNotEquals @err, null;
end
go

create or alter procedure sstr.parse_type_null_is_invalid
as
begin
    declare @r table (is_valid bit, validation_error nvarchar(max));
    insert @r select is_valid, validation_error
               from $(SchemaName).parse_type(null);

    declare @valid bit, @err nvarchar(max);
    select @valid = is_valid, @err = validation_error from @r;

    exec Assert.Equals       @valid, 0;
    exec Assert.MaxNotEquals @err, null;
end
go

-- ---------------------------------------------
-- Fixed-width types with no arguments
-- ---------------------------------------------
create or alter procedure sstr.parse_type_int_defaults
as
begin
    declare @r table (
        type_name nvarchar(500), normalized_type nvarchar(4000),
        system_type_id int, byte_length int, precision int, scale int,
        is_valid bit, is_max bit, validation_error nvarchar(max)
    );
    insert @r
    select type_name, normalized_type, system_type_id, byte_length,
           precision, scale, is_valid, is_max, validation_error
    from $(SchemaName).parse_type(N'int');

    declare @type_name nvarchar(500), @norm nvarchar(4000),
            @sysid int, @bytes int, @prec int, @scale int,
            @valid bit, @is_max bit, @err nvarchar(max);
    select @type_name = type_name, @norm = normalized_type,
           @sysid = system_type_id, @bytes = byte_length,
           @prec = precision, @scale = scale,
           @valid = is_valid, @is_max = is_max, @err = validation_error
    from @r;

    exec Assert.Equals       @valid,   1;
    exec Assert.MaxEquals    @err,     null;
    exec Assert.MaxNotEquals @type_name, null;
    exec Assert.MaxEquals    @type_name, N'int';
    exec Assert.MaxEquals    @norm,      N'int';
    exec Assert.Equals       @sysid,     56;
    exec Assert.IsGT         @sysid,     0;
    exec Assert.Equals       @bytes,     4;
    exec Assert.IsGTE        @bytes,     1;
    exec Assert.Equals       @is_max,    0;
end
go

create or alter procedure sstr.parse_type_bigint_defaults
as
begin
    declare @r table (byte_length int, system_type_id int, is_valid bit);
    insert @r select byte_length, system_type_id, is_valid
               from $(SchemaName).parse_type(N'bigint');

    declare @bytes int, @sysid int, @valid bit;
    select @bytes = byte_length, @sysid = system_type_id, @valid = is_valid from @r;

    exec Assert.Equals @valid, 1;
    exec Assert.Equals @bytes, 8;
    exec Assert.Equals @sysid, 127;
end
go

create or alter procedure sstr.parse_type_bit_defaults
as
begin
    declare @r table (byte_length int, is_valid bit);
    insert @r select byte_length, is_valid
               from $(SchemaName).parse_type(N'bit');

    declare @bytes int, @valid bit;
    select @bytes = byte_length, @valid = is_valid from @r;

    exec Assert.Equals @valid, 1;
    exec Assert.Equals @bytes, 1;
end
go

create or alter procedure sstr.parse_type_uniqueidentifier_defaults
as
begin
    declare @r table (byte_length int, is_valid bit);
    insert @r select byte_length, is_valid
               from $(SchemaName).parse_type(N'uniqueidentifier');

    declare @bytes int, @valid bit;
    select @bytes = byte_length, @valid = is_valid from @r;

    exec Assert.Equals @valid, 1;
    exec Assert.Equals @bytes, 16;
end
go

-- ---------------------------------------------
-- Character types
-- ---------------------------------------------
create or alter procedure sstr.parse_type_varchar_length
as
begin
    declare @r table (
        type_name nvarchar(500), char_length int, byte_length int,
        normalized_type nvarchar(4000), is_valid bit, is_max bit,
        validation_error nvarchar(max)
    );
    insert @r
    select type_name, char_length, byte_length, normalized_type, is_valid, is_max, validation_error
    from $(SchemaName).parse_type(N'varchar(100)');

    declare @tn nvarchar(500), @cl int, @bl int,
            @norm nvarchar(4000), @valid bit, @is_max bit, @err nvarchar(max);
    select @tn = type_name, @cl = char_length, @bl = byte_length,
           @norm = normalized_type, @valid = is_valid, @is_max = is_max, @err = validation_error
    from @r;

    exec Assert.Equals    @valid,  1;
    exec Assert.MaxEquals @err,    null;
    exec Assert.MaxEquals @tn,     N'varchar';
    exec Assert.Equals    @cl,     100;
    exec Assert.IsGTE     @cl,     1;
    exec Assert.Equals    @bl,     100;
    exec Assert.MaxEquals @norm,   N'varchar(100)';
    exec Assert.Equals    @is_max, 0;
end
go

create or alter procedure sstr.parse_type_varchar_max
as
begin
    declare @r table (char_length int, byte_length int, is_max bit, is_valid bit);
    insert @r select char_length, byte_length, is_max, is_valid
               from $(SchemaName).parse_type(N'varchar(max)');

    declare @cl int, @bl int, @is_max bit, @valid bit;
    select @cl = char_length, @bl = byte_length,
           @is_max = is_max, @valid = is_valid
    from @r;

    exec Assert.Equals @valid,  1;
    exec Assert.Equals @cl,     -1;
    exec Assert.Equals @bl,     -1;
    exec Assert.Equals @is_max, 1;
end
go

create or alter procedure sstr.parse_type_nvarchar_doubles_bytes
as
begin
    declare @r table (char_length int, byte_length int, is_valid bit);
    insert @r select char_length, byte_length, is_valid
               from $(SchemaName).parse_type(N'nvarchar(100)');

    declare @cl int, @bl int, @valid bit;
    select @cl = char_length, @bl = byte_length, @valid = is_valid from @r;

    exec Assert.Equals @valid, 1;
    exec Assert.Equals @cl,    100;
    exec Assert.Equals @bl,    200;
end
go

create or alter procedure sstr.parse_type_nvarchar_max
as
begin
    declare @r table (char_length int, byte_length int, is_max bit, is_valid bit);
    insert @r select char_length, byte_length, is_max, is_valid
               from $(SchemaName).parse_type(N'nvarchar(max)');

    declare @cl int, @bl int, @is_max bit, @valid bit;
    select @cl = char_length, @bl = byte_length,
           @is_max = is_max, @valid = is_valid from @r;

    exec Assert.Equals @valid,  1;
    exec Assert.Equals @cl,     -1;
    exec Assert.Equals @bl,     -1;
    exec Assert.Equals @is_max, 1;
end
go

create or alter procedure sstr.parse_type_char_default_length
as
begin
    declare @r table (type_name nvarchar(500), char_length int, is_valid bit);
    insert @r select type_name, char_length, is_valid
               from $(SchemaName).parse_type(N'char');

    declare @tn nvarchar(500), @cl int, @valid bit;
    select @tn = type_name, @cl = char_length, @valid = is_valid from @r;

    exec Assert.Equals    @valid, 1;
    exec Assert.MaxEquals @tn,    N'char';
    exec Assert.Equals    @cl,    1;
end
go

create or alter procedure sstr.parse_type_varchar_zero_is_invalid
as
begin
    declare @r table (is_valid bit, validation_error nvarchar(max));
    insert @r select is_valid, validation_error
               from $(SchemaName).parse_type(N'varchar(0)');

    declare @valid bit, @err nvarchar(max);
    select @valid = is_valid, @err = validation_error from @r;

    exec Assert.Equals       @valid, 0;
    exec Assert.MaxNotEquals @err, null;

    declare @ok bit = case when @err like N'%Invalid argument%' then 1 else 0 end;
    exec Assert.IsTrue @ok;
end
go

create or alter procedure sstr.parse_type_varchar_negative_is_invalid
as
begin
    declare @r table (is_valid bit);
    insert @r select is_valid from $(SchemaName).parse_type(N'varchar(-5)');

    declare @valid bit;
    select @valid = is_valid from @r;

    exec Assert.Equals @valid, 0;
end
go

create or alter procedure sstr.parse_type_varchar_non_numeric_is_invalid
as
begin
    declare @r table (is_valid bit);
    insert @r select is_valid from $(SchemaName).parse_type(N'varchar(abc)');

    declare @valid bit;
    select @valid = is_valid from @r;

    exec Assert.Equals @valid, 0;
end
go

-- ---------------------------------------------
-- Decimal / numeric
-- ---------------------------------------------
create or alter procedure sstr.parse_type_decimal_precision_scale
as
begin
    declare @r table (
        type_name nvarchar(500), precision int, scale int,
        normalized_type nvarchar(4000), is_valid bit, validation_error nvarchar(max)
    );
    insert @r
    select type_name, precision, scale, normalized_type, is_valid, validation_error
    from $(SchemaName).parse_type(N'decimal(18,2)');

    declare @tn nvarchar(500), @p int, @s int,
            @norm nvarchar(4000), @valid bit, @err nvarchar(max);
    select @tn = type_name, @p = precision, @s = scale,
           @norm = normalized_type, @valid = is_valid, @err = validation_error from @r;

    exec Assert.Equals    @valid, 1;
    exec Assert.MaxEquals @err,   null;
    exec Assert.MaxEquals @tn,    N'decimal';
    exec Assert.Equals    @p,     18;
    exec Assert.Equals    @s,     2;
    exec Assert.IsLTE     @s,     @p;
    exec Assert.MaxEquals @norm,  N'decimal(18,2)';
end
go

create or alter procedure sstr.parse_type_numeric_alias
as
begin
    declare @r table (type_name nvarchar(500), precision int, scale int, is_valid bit);
    insert @r select type_name, precision, scale, is_valid
               from $(SchemaName).parse_type(N'numeric(10,4)');

    declare @tn nvarchar(500), @p int, @s int, @valid bit;
    select @tn = type_name, @p = precision, @s = scale, @valid = is_valid from @r;

    exec Assert.Equals    @valid, 1;
    exec Assert.MaxEquals @tn,    N'numeric';
    exec Assert.Equals    @p,     10;
    exec Assert.Equals    @s,     4;
end
go

create or alter procedure sstr.parse_type_decimal_default_scale
as
begin
    declare @r table (precision int, scale int, normalized_type nvarchar(4000));
    insert @r select precision, scale, normalized_type
               from $(SchemaName).parse_type(N'decimal(10)');

    declare @p int, @s int, @norm nvarchar(4000);
    select @p = precision, @s = scale, @norm = normalized_type from @r;

    exec Assert.Equals    @p,    10;
    exec Assert.Equals    @s,    0;
    exec Assert.MaxEquals @norm, N'decimal(10,0)';
end
go

create or alter procedure sstr.parse_type_decimal_scale_gt_precision_is_invalid
as
begin
    declare @r table (is_valid bit, validation_error nvarchar(max));
    insert @r select is_valid, validation_error
               from $(SchemaName).parse_type(N'decimal(5,10)');

    declare @valid bit, @err nvarchar(max);
    select @valid = is_valid, @err = validation_error from @r;

    exec Assert.Equals       @valid, 0;
    exec Assert.MaxNotEquals @err, null;

    declare @ok bit = case when @err like N'%Invalid argument%' then 1 else 0 end;
    exec Assert.IsTrue @ok;
end
go

create or alter procedure sstr.parse_type_decimal_precision_gt_38_is_invalid
as
begin
    declare @r table (is_valid bit);
    insert @r select is_valid from $(SchemaName).parse_type(N'decimal(39,2)');

    declare @valid bit;
    select @valid = is_valid from @r;

    exec Assert.Equals @valid, 0;
end
go

-- ---------------------------------------------
-- Temporal types
-- ---------------------------------------------
create or alter procedure sstr.parse_type_datetime2_precision
as
begin
    declare @r table (
        type_name nvarchar(500), fractional_scale int,
        normalized_type nvarchar(4000), is_valid bit
    );
    insert @r
    select type_name, fractional_scale, normalized_type, is_valid
    from $(SchemaName).parse_type(N'datetime2(3)');

    declare @tn nvarchar(500), @fs int, @norm nvarchar(4000), @valid bit;
    select @tn = type_name, @fs = fractional_scale,
           @norm = normalized_type, @valid = is_valid from @r;

    exec Assert.Equals    @valid, 1;
    exec Assert.MaxEquals @tn,    N'datetime2';
    exec Assert.Equals    @fs,    3;
    exec Assert.IsBetween @fs,    0, 7;
    exec Assert.MaxEquals @norm,  N'datetime2(3)';
end
go

create or alter procedure sstr.parse_type_datetime2_default_precision
as
begin
    declare @r table (fractional_scale int, is_valid bit);
    insert @r select fractional_scale, is_valid
               from $(SchemaName).parse_type(N'datetime2');

    declare @fs int, @valid bit;
    select @fs = fractional_scale, @valid = is_valid from @r;

    exec Assert.Equals @valid, 1;
    exec Assert.Equals @fs,    7;
end
go

create or alter procedure sstr.parse_type_datetime2_precision_9_is_invalid
as
begin
    declare @r table (is_valid bit);
    insert @r select is_valid from $(SchemaName).parse_type(N'datetime2(9)');

    declare @valid bit;
    select @valid = is_valid from @r;

    exec Assert.Equals @valid, 0;
end
go

create or alter procedure sstr.parse_type_time_precision
as
begin
    declare @r table (fractional_scale int, is_valid bit);
    insert @r select fractional_scale, is_valid
               from $(SchemaName).parse_type(N'time(0)');

    declare @fs int, @valid bit;
    select @fs = fractional_scale, @valid = is_valid from @r;

    exec Assert.Equals @valid, 1;
    exec Assert.Equals @fs,    0;
end
go

create or alter procedure sstr.parse_type_datetime_no_args
as
begin
    declare @r table (type_name nvarchar(500), is_valid bit);
    insert @r select type_name, is_valid
               from $(SchemaName).parse_type(N'datetime');

    declare @tn nvarchar(500), @valid bit;
    select @tn = type_name, @valid = is_valid from @r;

    exec Assert.Equals    @valid, 1;
    exec Assert.MaxEquals @tn,    N'datetime';
end
go

create or alter procedure sstr.parse_type_datetime_with_args_is_invalid
as
begin
    declare @r table (is_valid bit, validation_error nvarchar(max));
    insert @r select is_valid, validation_error
               from $(SchemaName).parse_type(N'datetime(3)');

    declare @valid bit, @err nvarchar(max);
    select @valid = is_valid, @err = validation_error from @r;

    exec Assert.Equals       @valid, 0;
    exec Assert.MaxNotEquals @err, null;

    declare @ok bit = case when @err like N'%Invalid argument%' then 1 else 0 end;
    exec Assert.IsTrue @ok;
end
go

-- ---------------------------------------------
-- Non-argument types receiving arguments
-- ---------------------------------------------
create or alter procedure sstr.parse_type_int_with_args_is_invalid
as
begin
    declare @r table (is_valid bit, validation_error nvarchar(max));
    insert @r select is_valid, validation_error
               from $(SchemaName).parse_type(N'int(11)');

    declare @valid bit, @err nvarchar(max);
    select @valid = is_valid, @err = validation_error from @r;

    exec Assert.Equals       @valid, 0;
    exec Assert.MaxNotEquals @err, null;
end
go

-- ---------------------------------------------
-- Whitespace / case / brackets
-- ---------------------------------------------
create or alter procedure sstr.parse_type_leading_trailing_whitespace
as
begin
    declare @r table (type_name nvarchar(500), char_length int, is_valid bit);
    insert @r select type_name, char_length, is_valid
               from $(SchemaName).parse_type(N'   varchar(50)   ');

    declare @tn nvarchar(500), @cl int, @valid bit;
    select @tn = type_name, @cl = char_length, @valid = is_valid from @r;

    exec Assert.Equals    @valid, 1;
    exec Assert.MaxEquals @tn,    N'varchar';
    exec Assert.Equals    @cl,    50;
end
go

create or alter procedure sstr.parse_type_uppercase
as
begin
    declare @r table (type_name nvarchar(500), char_length int, is_valid bit);
    insert @r select type_name, char_length, is_valid
               from $(SchemaName).parse_type(N'varchar(75)');

    declare @tn nvarchar(500), @cl int, @valid bit;
    select @tn = type_name, @cl = char_length, @valid = is_valid from @r;

    exec Assert.Equals    @valid, 1;
    exec Assert.MaxEquals @tn,    N'varchar';
    exec Assert.Equals    @cl,    75;
end
go

create or alter procedure sstr.parse_type_internal_spaces
as
begin
    declare @r table (precision int, scale int, is_valid bit);
    insert @r select precision, scale, is_valid
               from $(SchemaName).parse_type(N'decimal( 18 , 2 )');

    declare @p int, @s int, @valid bit;
    select @p = precision, @s = scale, @valid = is_valid from @r;

    exec Assert.Equals @valid, 1;
    exec Assert.Equals @p,     18;
    exec Assert.Equals @s,     2;
end
go

create or alter procedure sstr.parse_type_bracketed_base
as
begin
    declare @r table (type_name nvarchar(500), char_length int, is_valid bit);
    insert @r select type_name, char_length, is_valid
               from $(SchemaName).parse_type(N'[varchar](25)');

    declare @tn nvarchar(500), @cl int, @valid bit;
    select @tn = type_name, @cl = char_length, @valid = is_valid from @r;

    exec Assert.Equals    @valid, 1;
    exec Assert.MaxEquals @tn,    N'varchar';
    exec Assert.Equals    @cl,    25;
end
go

-- ---------------------------------------------
-- null / not null suffix stripping
-- ---------------------------------------------
create or alter procedure sstr.parse_type_strips_trailing_not_null
as
begin
    declare @r table (type_name nvarchar(500), char_length int, is_valid bit, is_nullable bit);
    insert @r select type_name, char_length, is_valid, is_nullable
               from $(SchemaName).parse_type(N'varchar(100)');

    declare @tn nvarchar(500), @cl int, @valid bit, @nullable bit;
    select @tn = type_name, @cl = char_length, @valid = is_valid, @nullable = is_nullable from @r;

    exec Assert.Equals    @valid, 1;
    exec Assert.Equals    @nullable, 0;
    exec Assert.MaxEquals @tn,    N'varchar';
    exec Assert.Equals    @cl,    100;
end
go

create or alter procedure sstr.parse_type_strips_trailing_null
as
begin
    declare @r table (type_name nvarchar(500), is_valid bit, is_nullable bit);
    insert @r select type_name, is_valid, is_nullable
               from $(SchemaName).parse_type(N'int?');

    declare @tn nvarchar(500), @valid bit, @nullable bit;
    select @tn = type_name, @valid = is_valid, @nullable = is_nullable from @r;

    exec Assert.Equals    @valid, 1;
    exec Assert.Equals    @nullable, 1;
    exec Assert.MaxEquals @tn,    N'int';
end
go

-- ---------------------------------------------
-- System type ids (spot-check the family mapping)
-- ---------------------------------------------
create or alter procedure sstr.parse_type_system_type_ids_spot_check
as
begin
    declare @cases table (input nvarchar(200), expected_sysid int);
    insert @cases values
        (N'int',              56),
        (N'bigint',          127),
        (N'smallint',         52),
        (N'tinyint',          48),
        (N'bit',             104),
        (N'varchar(10)',     167),
        (N'nvarchar(10)',    231),
        (N'char(10)',        175),
        (N'decimal(10,2)',   106),
        (N'datetime',         61),
        (N'datetime2(3)',     42),
        (N'uniqueidentifier', 36);

    declare @failures nvarchar(max) = N'';

    declare @input nvarchar(200), @expected int, @actual int;

    declare c CURSOR LOCAL FAST_FORWARD FOR
        select input, expected_sysid from @cases order by expected_sysid;
    OPEN c;
    fetch next from c into @input, @expected;
    while @@FETCH_STATUS = 0
    begin
        declare @r table (system_type_id int, is_valid bit);
        insert @r select system_type_id, is_valid
                   from $(SchemaName).parse_type(@input);

        set @actual = null;
        select @actual = system_type_id from @r;

        if @actual is null or @actual <> @expected
            set @failures = @failures
                          + CONCAT(N'[', @input, N'] expected sysid ', @expected,
                                   N' but got ', isnull(cast(@actual as nvarchar(20)), N'null'), N'; ');

        fetch next from c into @input, @expected;
    end
    close c;
    deallocate c;

    exec Assert.MaxEquals @failures, N'';
end
go