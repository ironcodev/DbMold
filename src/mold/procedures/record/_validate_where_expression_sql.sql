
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

        insert into @tokens (token, token_type)
        values (@token, @token_type);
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
    declare @error_number int;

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

                set @normalized_expression += @function;
                set @safe_expression += @function;
                set @token_id += 1;
            end
            else
            begin
                -- Qualified identifier.
                set @normalized_expression += quotename(@current);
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

                    set @normalized_expression += N'.' + quotename(@part);
                    set @token_id += 1;
                end;

                set @safe_expression += N'1';
                continue;
            end;
        end
        else if @current_type = 'string'
        begin
            set @normalized_expression += N'N' + @current;
            set @safe_expression += N'N''x''';
        end
        else if @current_type = 'number'
        begin
            set @normalized_expression += @current;
            set @safe_expression += N'1';
        end
        else
        begin
            set @normalized_expression += @current;
            set @safe_expression += @current;
        end;

        set @token_id += 1;
    end;

    -- Ask SQL Server to parse the safe expression.
    set @sql = N'select ' + @safe_expression + N' as [value];';

    begin try
        select @error_number = error_number
        from sys.dm_exec_describe_first_result_set(@sql, null, 0)
        where error_number is not null;

        if @error_number is not null
            throw 50001, 'Invalid T-SQL expression.', 1;
    end try
    begin catch
        throw 50001, 'Invalid T-SQL expression.', 1;
    end catch;

    set @result = @normalized_expression;
end;
go
