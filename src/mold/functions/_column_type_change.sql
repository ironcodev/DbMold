-- =============================================
-- $(SchemaName)._column_type_change
-- =============================================
-- Classifies a proposed type change and reports what, if anything, must be
-- verified before alter COLUMN can run.
--
-- Both source and target are described by:
--   @type_name   -- canonical name from sys.types (e.g. 'int', 'varchar')
--   @length      -- sys.columns.max_length semantics (-1 for max)
--   @precision   -- sys.columns.precision (null for non-numeric)
--   @scale       -- sys.columns.scale (null for non-numeric/non-temporal)
--
-- Returns a single row:
--   class                    'widening' | 'narrowing' | 'lateral' | 'forbidden'
--   requires_data_check      1 when existing rows must be verified to fit the target
--   requires_collation_check 1 when the code page / collation changes
--   reason                   human-readable summary (null for widening)
--
-- Classification:
--   widening   target domain superset of source; no data check needed
--   narrowing  target domain subset; rows must be verified to fit
--   lateral    same family but encoding or collation changes (n<->varchar);
--              always requires a data check, and a collation check when the
--              target is the non-Unicode side
--   forbidden  different type family, or a change SQL Server will not accept
--
-- Notes:
--   - @length follows sys.columns.max_length: -1 means max, and nchar/nvarchar
--     lengths are in BYTES (2 per character). The comparison logic divides by
--     two where the domain is defined in characters.
--   - The function only classifies; it does not query data. The caller performs
--     the data and collation checks named by the returned flags.
-- =============================================
create or alter function $(SchemaName)._column_type_change
(
    @from_type      sysname,
    @from_length    int,
    @from_precision int,
    @from_scale     int,
    @to_type        sysname,
    @to_length      int,
    @to_precision   int,
    @to_scale       int
)
returns table
as
return
(
    with
    norm as
    (
        select
            f_type   = @from_type,
            t_type   = @to_type,

            f_chars  = case
                           when @from_type in (N'nchar', N'nvarchar')
                               then case when @from_length = -1 then -1
                                         else @from_length / 2 end
                           when @from_type in (N'char', N'varchar', N'binary', N'varbinary')
                               then @from_length
                           else null
                       end,
            t_chars  = case
                           when @to_type in (N'nchar', N'nvarchar')
                               then case when @to_length = -1 then -1
                                         else @to_length / 2 end
                           when @to_type in (N'char', N'varchar', N'binary', N'varbinary')
                               then @to_length
                           else null
                       end,

            f_int_digits = case
                               when @from_type in (N'decimal', N'numeric')
                                   then @from_precision - @from_scale
                               else null
                           end,
            t_int_digits = case
                               when @to_type in (N'decimal', N'numeric')
                                   then @to_precision - @to_scale
                               else null
                           end
    ),
    classify as
    (
        select
            n.*,

            is_int_family  = case when n.f_type in (N'tinyint', N'smallint', N'int', N'bigint')
                                   and n.t_type in (N'tinyint', N'smallint', N'int', N'bigint')
                                  then 1 else 0 end,

            int_rank_f     = case n.f_type when N'tinyint' then 1 when N'smallint' then 2
                                           when N'int' then 3 when N'bigint' then 4 end,
            int_rank_t     = case n.t_type when N'tinyint' then 1 when N'smallint' then 2
                                           when N'int' then 3 when N'bigint' then 4 end,

            is_char_family = case when n.f_type in (N'char', N'varchar', N'nchar', N'nvarchar')
                                  then 1 else 0 end,
            is_char_to     = case when n.t_type in (N'char', N'varchar', N'nchar', N'nvarchar')
                                  then 1 else 0 end,
            same_char_fam  = case when (n.f_type in (N'char', N'nchar')
                                        and n.t_type in (N'char', N'nchar'))
                                   or (n.f_type in (N'varchar', N'nvarchar')
                                        and n.t_type in (N'varchar', N'nvarchar'))
                                  then 1 else 0 end,
            fixed_to_var   = case when (n.f_type = N'char'    and n.t_type = N'varchar')
                                   or (n.f_type = N'nchar'   and n.t_type = N'nvarchar')
                                   or (n.f_type = N'binary'  and n.t_type = N'varbinary')
                                  then 1 else 0 end,
            var_to_fixed   = case when (n.f_type = N'varchar'    and n.t_type = N'char')
                                   or (n.f_type = N'nvarchar'   and n.t_type = N'nchar')
                                   or (n.f_type = N'varbinary'  and n.t_type = N'binary')
                                  then 1 else 0 end,

            is_bin_family  = case when n.f_type in (N'binary', N'varbinary')
                                   and n.t_type in (N'binary', N'varbinary')
                                  then 1 else 0 end,

            is_dec_family  = case when n.f_type in (N'decimal', N'numeric')
                                   and n.t_type in (N'decimal', N'numeric')
                                  then 1 else 0 end,

            is_dt2_family  = case when n.f_type = n.t_type
                                   and n.t_type in (N'datetime2', N'datetimeoffset', N'time')
                                  then 1 else 0 end,
            is_dt_family   = case when n.f_type in (N'smalldatetime', N'datetime', N'datetime2')
                                   and n.t_type in (N'smalldatetime', N'datetime', N'datetime2')
                                  then 1 else 0 end,
            dt_rank_f      = case n.f_type when N'smalldatetime' then 1 when N'datetime' then 2
                                           when N'datetime2' then 3 end,
            dt_rank_t      = case n.t_type when N'smalldatetime' then 1 when N'datetime' then 2
                                           when N'datetime2' then 3 end,

            is_float_family = case when n.f_type in (N'real', N'float')
                                    and n.t_type in (N'real', N'float')
                                   then 1 else 0 end,

            is_money_family = case when n.f_type = n.t_type
                                    and n.f_type in (N'money', N'smallmoney')
                                   then 1 else 0 end,
            money_rank_f    = case n.f_type when N'smallmoney' then 1 when N'money' then 2 end,
            money_rank_t    = case n.t_type when N'smallmoney' then 1 when N'money' then 2 end
        from norm as n
    ),
    verdict as
    (
        select
            c.*,

            class = case

                -- ---------- identity ----------
                when c.f_type = c.t_type and c.f_type in (
                     N'int', N'bigint', N'smallint', N'tinyint', N'bit',
                     N'uniqueidentifier', N'date', N'xml',
                     N'varchar', N'nvarchar', N'char', N'nchar',
                     N'binary', N'varbinary', N'real', N'float',
                     N'money', N'smallmoney', N'datetime', N'smalldatetime',
                     N'datetime2', N'datetimeoffset', N'time',
                     N'decimal', N'numeric')
                     and (
                         (c.f_chars is null and c.t_chars is null)
                         or (c.f_chars is not null and c.f_chars = c.t_chars)
                         or (c.f_chars = -1 and c.t_chars = -1)
                     )
                     and isnull(c.f_int_digits, -1)  = isnull(c.t_int_digits, -1)
                     and isnull(@from_scale, -1)     = isnull(@to_scale, -1)
                    then N'widening'

                -- ---------- integer family ----------
                when c.is_int_family = 1
                    then case
                             when c.int_rank_t >= c.int_rank_f then N'widening'
                             else N'narrowing'
                         end

                -- ---------- character family ----------
                when c.is_char_family = 1 and c.is_char_to = 1
                    then case

                        when c.f_type = c.t_type then
                            case
                                when c.f_chars = -1 and c.t_chars = -1 then N'widening'
                                when c.f_chars = -1 then N'narrowing'
                                when c.t_chars = -1 then N'widening'
                                when c.t_chars >= c.f_chars then N'widening'
                                else N'narrowing'
                            end

                        when c.fixed_to_var = 1 then
                            case
                                when c.t_chars = -1 then N'widening'
                                when c.t_chars >= c.f_chars then N'widening'
                                else N'narrowing'
                            end

                        when c.var_to_fixed = 1 then N'narrowing'

                        when c.same_char_fam = 1 then
                            case
                                when c.f_type in (N'char', N'varchar')
                                    and c.t_type in (N'nchar', N'nvarchar')
                                    and (c.t_chars = -1 or (c.f_chars <> -1 and c.t_chars >= c.f_chars))
                                    then N'widening'
                                when c.f_type in (N'nchar', N'nvarchar')
                                    and c.t_type in (N'char', N'varchar')
                                    then N'lateral'

                                else N'narrowing'
                            end

                        when c.f_type = N'char' and c.t_type = N'nvarchar' then
                            case
                                when c.t_chars = -1 then N'widening'
                                when c.f_chars <> -1 and c.t_chars >= c.f_chars
                                    then N'widening'
                                else N'narrowing'
                            end

                        else N'forbidden'
                    end

                -- ---------- binary family ----------
                when c.is_bin_family = 1
                    then case
                        when c.f_type = N'binary'    and c.t_type = N'varbinary'
                             and (c.t_chars = -1 or c.t_chars >= c.f_chars) then N'widening'
                        when c.f_type = N'varbinary' and c.t_type = N'binary'
                             then N'narrowing'
                        when c.f_type = c.t_type then
                            case
                                when c.f_chars = -1 and c.t_chars = -1 then N'widening'
                                when c.f_chars = -1 then N'narrowing'
                                when c.t_chars = -1 then N'widening'
                                when c.t_chars >= c.f_chars then N'widening'
                                else N'narrowing'
                            end
                        else N'forbidden'
                    end

                -- ---------- decimal family ----------
                when c.is_dec_family = 1
                    then case
                        when c.t_int_digits >= c.f_int_digits
                             and @to_scale >= @from_scale
                            then N'widening'
                        else N'narrowing'
                    end

                -- ---------- temporal precision family ----------
                when c.is_dt2_family = 1
                    then case
                        when @to_scale >= @from_scale then N'widening'
                        else N'narrowing'
                    end

                -- ---------- temporal family ----------
                when c.is_dt_family = 1
                    then case
                        when c.dt_rank_t >= c.dt_rank_f then N'widening'
                        else N'narrowing'
                    end

                -- ---------- float family ----------
                when c.is_float_family = 1
                    then case
                        when c.f_type = N'real' and c.t_type = N'float' then N'widening'
                        when c.f_type = c.t_type then N'widening'
                        else N'narrowing'
                    end

                -- ---------- money family ----------
                when c.is_money_family = 1
                    then case
                        when c.money_rank_t >= c.money_rank_f then N'widening'
                        else N'narrowing'
                    end

                -- ---------- money <-> decimal ----------
                when c.f_type = N'money' and c.t_type in (N'decimal', N'numeric')
                    then case
                        when c.t_int_digits >= 15 and @to_scale >= 4 then N'widening'
                        else N'narrowing'
                    end

                else N'forbidden'
            end
        from classify as c
    )
    select
        class = v.class,

        requires_data_check = case
            when v.class in (N'narrowing', N'lateral') then 1
            else 0
        end,

        requires_collation_check = case
            when v.f_type in (N'nchar', N'nvarchar')
                 and v.t_type in (N'char', N'varchar')
                then 1
            when v.f_type in (N'char', N'varchar')
                 and v.t_type in (N'nchar', N'nvarchar')
                then 1
            else 0
        end,

        reason = case
            when v.class = N'forbidden'
                then N'type change from ' + v.f_type + N' to ' + v.t_type
                   + N' is not supported; use a manual migration.'
            when v.class = N'narrowing'
                then N'target type is narrower than the source; '
                   + N'existing values must fit the new domain.'
            when v.class = N'lateral'
                then N'Unicode to non-Unicode conversion may lose characters; '
                   + N'an explicit target collation and a data check are required.'
            else null
        end
    from verdict as v
);
go