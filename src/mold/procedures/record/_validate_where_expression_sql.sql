
create or alter proc $(SchemaName)._validate_where_expression_sql
    @expression nvarchar(max),
    @result nvarchar(max) out
as
begin
    set nocount on;

    set @result = null;

    declare @length int = datalength(@expression) / 2;
    declare @i int = 1;
    declare @start int;
    declare @char nchar(1);
    declare @token nvarchar(max);
    declare @token_type varchar(16);
    declare @decoded nvarchar(4000);
    declare @closed bit;
    declare @dot_count int;

    declare @tokens table
    (
        token_id int identity(1, 1) primary key,
        start_pos int,
        token nvarchar(max),
        token_type varchar(16)
    );

    if @expression is null or len(ltrim(rtrim(@expression))) = 0
        throw 50001, 'Expression cannot be null or empty.', 1;

    -- Tokenize.
    while @i <= @length
    begin
        set @char = substring(@expression, @i, 1);

        if @char in (N' ', NCHAR(9), NCHAR(10), NCHAR(13))
        begin
            set @i += 1;
            continue;
        end;

        set @start = @i;
        set @token = null;
        set @token_type = null;

        -- Bracketed identifier.
        if @char = N'['
        begin
            set @i += 1;
            set @decoded = N'';
            set @closed = 0;

            while @i <= @length
            begin
                set @char = substring(@expression, @i, 1);

                if @char = N']'
                begin
                    if substring(@expression, @i + 1, 1) = N']'
                    begin
                        set @decoded += N']';
                        set @i += 2;
                        continue;
                    end;

                    set @closed = 1;
                    set @i += 1;
                    break;
                end;

                set @decoded += @char;
                set @i += 1;
            end;

            if @closed = 0 or len(@decoded) = 0
                throw 50001, 'Invalid bracketed identifier.', 1;

            if quotename(@decoded) is null
                throw 50001, 'Identifier exceeds the SQL Server identifier length limit.', 1;

            set @token = @decoded;
            set @token_type = 'identifier';
        end

        -- String literal.
        else if @char = N''''
        begin
            set @i += 1;
            set @closed = 0;

            while @i <= @length
            begin
                set @char = substring(@expression, @i, 1);

                if @char = N''''
                begin
                    if substring(@expression, @i + 1, 1) = N''''
                    begin
                        set @i += 2;
                        continue;
                    end;

                    set @i += 1;
                    set @closed = 1;
                    break;
                end;

                set @i += 1;
            end;

            if @closed = 0
                throw 50001, 'Unclosed string literal.', 1;

            set @token = substring(@expression, @start, @i - @start);
            set @token_type = 'string';
        end

        -- Numeric literal.
        else if @char between N'0' and N'9'
        begin
            while @i <= @length
              and substring(@expression, @i, 1) between N'0' and N'9'
                set @i += 1;

            if substring(@expression, @i, 1) = N'.'
            begin
                set @i += 1;

                if substring(@expression, @i, 1) not between N'0' and N'9'
                    throw 50001, 'Invalid numeric literal.', 1;

                while @i <= @length
                  and substring(@expression, @i, 1) between N'0' and N'9'
                    set @i += 1;
            end;

            set @token = substring(@expression, @start, @i - @start);

            if try_convert(float, @token) is null
                throw 50001, 'Invalid numeric literal.', 1;

            set @token_type = 'number';
        end

        -- Unquoted identifier.
        else if @char like N'[A-Za-z_#]'
        begin
            while @i <= @length
              and substring(@expression, @i, 1) like N'[A-Za-z0-9_#$]'
                set @i += 1;

            set @token = substring(@expression, @start, @i - @start);
            set @token_type = 'identifier';
        end

        -- Supported punctuation and arithmetic operators.
        else if @char in
        (
            N'(', N')', N',', N'.',
            N'+', N'-', N'*', N'/', N'%'
        )
        begin
            set @token = @char;

            set @token_type =
                case
                    when @char = N'(' then 'lparen'
                    when @char = N')' then 'rparen'
                    when @char = N',' then 'comma'
                    when @char = N'.' then 'dot'
                    else 'operator'
                end;

            set @i += 1;
        end
        else
            throw 50001, 'Expression contains an unsupported character.', 1;

        insert into @tokens (start_pos, token, token_type)
        values (@start, @token, @token_type);
    end;

    if not exists (select 1 from @tokens)
        throw 50001, 'Expression cannot be empty.', 1;

    -- Reconstruct the expression and create a safe parser input.
    declare @token_id int = 1;
    declare @token_count int = (select count(*) from @tokens);
    declare @next_type varchar(16);
    declare @current nvarchar(max);
    declare @current_type varchar(16);
    declare @function nvarchar(128);
    declare @part nvarchar(4000);
    declare @safe_expression nvarchar(max) = N'';
    declare @normalized_expression nvarchar(max) = N'';
    declare @sql nvarchar(max);
    declare @paren_depth int;
    declare @arg_count int;
    declare @j int;
    declare @saw_arg_token bit;
    declare @jt nvarchar(max);
    declare @jtype varchar(16);
    declare @out_id int;
    declare @out_count int;
    declare @out_text nvarchar(max);
    declare @out_safe_text nvarchar(max);
    declare @out_role varchar(16);
    declare @prev_role varchar(16);

    declare @out table
    (
        out_id int identity(1, 1) primary key,
        text nvarchar(max),
        safe_text nvarchar(max),
        role varchar(16)
    );

    while @token_id <= @token_count
    begin
        select
            @current = token,
            @current_type = token_type
        from @tokens
        where token_id = @token_id;

        select @next_type = token_type
        from @tokens
        where token_id = @token_id + 1;

        if @current_type = 'identifier'
        begin
            -- Function call.
            if @next_type = 'lparen'
            begin
                set @function = lower(@current);

                if @function not in
                (
                    N'left', N'right', N'lower', N'upper',
                    N'len', N'isnull', N'coalesce'
                )
                    throw 50001, 'Unsupported function.', 1;

                -- Validate function arity from token stream.
                set @paren_depth = 0;
                set @arg_count = 0;
                set @saw_arg_token = 0;
                set @j = @token_id + 1; -- points at '('

                while @j <= @token_count
                begin
                    select @jt = token, @jtype = token_type
                    from @tokens
                    where token_id = @j;

                    if @jtype = 'lparen'
                    begin
                        set @paren_depth += 1;
                        if @paren_depth > 1
                            set @saw_arg_token = 1;
                    end
                    else if @jtype = 'rparen'
                    begin
                        set @paren_depth -= 1;
                        if @paren_depth = 0
                        begin
                            if @saw_arg_token = 1
                                set @arg_count += 1;
                            break;
                        end;
                    end
                    else if @jtype = 'comma' and @paren_depth = 1
                    begin
                        if @saw_arg_token = 0
                            throw 50001, 'Invalid function arguments.', 1;
                        set @arg_count += 1;
                        set @saw_arg_token = 0;
                    end
                    else
                    begin
                        if @paren_depth >= 1
                            set @saw_arg_token = 1;
                    end;

                    set @j += 1;
                end;

                if @paren_depth <> 0
                    throw 50001, 'Invalid function call.', 1;

                if (@function in (N'lower', N'upper', N'len') and @arg_count <> 1)
                    or (@function in (N'left', N'right', N'isnull') and @arg_count <> 2)
                    or (@function = N'coalesce' and @arg_count < 2)
                    throw 50001, 'Invalid function arity.', 1;

                insert into @out (text, safe_text, role)
                values (@function + N'(', @function + N'(', 'func_lparen');

                set @token_id += 1;
            end
            else
            begin
                -- Qualified identifier.
                insert into @out (text, safe_text, role)
                values (quotename(@current), N'1', 'operand');

                set @token_id += 1;

                while @token_id <= @token_count
                begin
                    select
                        @current = token,
                        @current_type = token_type
                    from @tokens
                    where token_id = @token_id;

                    if @current_type <> 'dot'
                        break;

                    set @token_id += 1;

                    select
                        @part = token,
                        @current_type = token_type
                    from @tokens
                    where token_id = @token_id;

                    if @current_type <> 'identifier'
                        throw 50001, 'Invalid qualified identifier.', 1;

                    insert into @out (text, safe_text, role)
                    values (N'.' + quotename(@part), N'', 'suffix');

                    set @token_id += 1;
                end;

                continue;
            end;
        end
        else if @current_type = 'string'
        begin
            insert into @out (text, safe_text, role)
            values (N'N' + @current, N'N''x''', 'operand');
        end
        else if @current_type = 'number'
        begin
            insert into @out (text, safe_text, role)
            values (@current, N'1', 'operand');
        end
        else
        begin
            insert into @out (text, safe_text, role)
            values (@current, @current, @current_type);
        end;

        set @token_id += 1;
    end;

    -- Normalize spacing between tokens and build the safe parser input.
    set @out_id = 1;
    set @out_count = (select count(*) from @out);
    set @prev_role = null;

    while @out_id <= @out_count
    begin
        select
            @out_text = text,
            @out_safe_text = safe_text,
            @out_role = role
        from @out
        where out_id = @out_id;

        if @prev_role is not null
           and @out_role not in ('rparen', 'comma', 'dot', 'suffix')
           and @prev_role not in ('lparen', 'func_lparen', 'dot')
        begin
            set @normalized_expression += N' ';
            set @safe_expression += N' ';
        end;

        set @normalized_expression += @out_text;
        set @safe_expression += @out_safe_text;
        set @prev_role = @out_role;
        set @out_id += 1;
    end;

    -- Reject comment-forming operator sequences.
    if exists (
        select 1
        from @tokens a
        join @tokens b on b.token_id = a.token_id + 1
        where a.token_type = 'operator' and b.token_type = 'operator'
          and b.start_pos = a.start_pos + len(a.token)
          and (
            (a.token = N'-' and b.token = N'-')
            or (a.token = N'/' and b.token = N'*')
            or (a.token = N'*' and b.token = N'/')
          )
    )
        throw 50001, 'Expression contains an unsupported operator sequence.', 1;

    -- Ask SQL Server to parse the safe expression.
    set @sql = N'select ' + @safe_expression + N' as [value];';

    begin try
        declare @col_count int;
        declare @parse_error int;

        select @parse_error = min(error_number)
        from sys.dm_exec_describe_first_result_set(@sql, null, 0)
        where error_number is not null;

        select @col_count = count(*)
        from sys.dm_exec_describe_first_result_set(@sql, null, 0);

        if @parse_error is not null or isnull(@col_count, 0) <> 1
            throw 50001, 'Invalid T-SQL expression.', 1;
    end try
    begin catch
        throw 50001, 'Invalid T-SQL expression.', 1;
    end catch;

    set @result = @normalized_expression;
end;
go
