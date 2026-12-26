create or alter proc $(SchemaName)._build_where_node
    @json nvarchar(max),
    @depth int = 0,
    @result nvarchar(max) out
as
begin
    set nocount on;

    set @result = null;

    if @json is null or isjson(@json) <> 1
        throw 50002, 'Invalid JSON condition.', 1;

    if @depth >= 32
    begin
        throw 50002, 'Maximum condition nesting depth exceeded.', 1;
    end

    declare @root nchar(1) = left($(SchemaName).ltrim_whitespace(@json), 1);
    declare @child_depth int = @depth + 1;
    declare @key nvarchar(4000);
    declare @value nvarchar(max);
    declare @type int;
    declare @expression nvarchar(max);
    declare @predicate nvarchar(max);
    declare @operator nvarchar(20);
    declare @operand nvarchar(max);
    declare @operand_type int;
    declare @sql_value nvarchar(max);
    declare @item_count int;
    declare @child nvarchar(max);
    declare @expect_condition bit;
    declare @after_connector bit = 0;
    declare @connector nvarchar(3);

    declare @parts table
    (
        part_id int identity(1, 1) primary key,
        predicate nvarchar(max)
    );

    -- Object: property conditions are AND-connected.
    if @root = N'{'
    begin
        declare condition_cursor cursor local fast_forward for
            select [key], [value], [type]
            from openjson(@json);

        open condition_cursor;

        fetch next from condition_cursor into @key, @value, @type;

        while @@fetch_status = 0
        begin
            set @expression = null;
            set @predicate = null;

            exec $(SchemaName)._validate_where_expression
                @expression = @key,
                @result = @expression out;

            if @type = 5
            begin
                declare @operators table
                (
                    operator nvarchar(4000),
                    operand nvarchar(max),
                    operand_type int
                );

                delete from @operators;

                insert into @operators (operator, operand, operand_type)
                select [key], [value], [type]
                from openjson(@value);

                if (select count(*) from @operators) <> 1
                    throw 50002, 'An operator condition must contain exactly one operator.', 1;

                select
                    @operator = lower(operator),
                    @operand = operand,
                    @operand_type = operand_type
                from @operators;

                if @operator = N'not'
                begin
                    if @operand_type = 0
                        set @predicate = @expression + N' is not null';
                    else if @operand_type in (1, 2, 3)
                    begin
                        set @sql_value =
                            case @operand_type
                                when 1 then N'N''' + replace(@operand, N'''', N'''''') + N''''
                                when 2 then @operand
                                when 3 then case @operand when N'true' then N'1' else N'0' end
                            end;

                        set @predicate = @expression + N' <> ' + @sql_value;
                    end
                    else
                        throw 50002, 'The not operator requires a primitive value or null.', 1;
                end
                else if @operator in (N'in', N'not in')
                begin
                    if @operand_type <> 4
                        throw 50002, 'The in and not in operators require an array.', 1;

                    declare @in_values table
                    (
                        item_id int identity(1, 1) primary key,
                        item_value nvarchar(max),
                        item_type int
                    );

                    delete from @in_values;

                    insert into @in_values (item_value, item_type)
                    select [value], [type]
                    from openjson(@operand);

                    if exists
                    (
                        select 1
                        from @in_values
                        where item_type not in (1, 2, 3)
                    )
                        throw 50002, 'The in and not in arrays may contain only non-null primitive values.', 1;

                    select @item_count = count(*) from @in_values;

                    if @item_count = 0
                        set @predicate = case @operator
                            when N'in' then N'1 = 0'
                            else N'1 = 1'
                        end;
                    else
                    begin
                        select @sql_value = string_agg(
                            cast(
                                case item_type
                                    when 1 then N'N''' + replace(item_value, N'''', N'''''') + N''''
                                    when 2 then item_value
                                    when 3 then case item_value when N'true' then N'1' else N'0' end
                                end as nvarchar(max)
                            ),
                            N', '
                        ) within group (order by item_id)
                        from @in_values;

                        set @predicate =
                            @expression + N' ' + @operator + N' (' + @sql_value + N')';
                    end;
                end
                else if @operator in (N'between', N'not between')
                begin
                    if @operand_type <> 4
                        throw 50002, 'The between operators require an array of exactly two values.', 1;

                    declare @between_values table
                    (
                        item_id int identity(1, 1) primary key,
                        item_value nvarchar(max),
                        item_type int
                    );

                    delete from @between_values;

                    insert into @between_values (item_value, item_type)
                    select [value], [type]
                    from openjson(@operand);

                    if (select count(*) from @between_values) <> 2
                       or exists
                       (
                           select 1
                           from @between_values
                           where item_type not in (1, 2, 3)
                       )
                        throw 50002, 'The between operators require exactly two non-null primitive values.', 1;

                    select @sql_value = string_agg(
                        cast(
                            case item_type
                                when 1 then N'N''' + replace(item_value, N'''', N'''''') + N''''
                                when 2 then item_value
                                when 3 then case item_value when N'true' then N'1' else N'0' end
                            end as nvarchar(max)
                        ),
                        N' and '
                    ) within group (order by item_id)
                    from @between_values;

                    set @predicate =
                        @expression + N' ' + @operator + N' ' + @sql_value;
                end
                else if @operator in
                (
                    N'>', N'<', N'>=', N'<=', N'<>',
                    N'like', N'not like'
                )
                begin
                    if @operand_type not in (1, 2, 3)
                        throw 50002, 'This operator requires a non-null primitive value.', 1;

                    if @operator in (N'like', N'not like') and @operand_type <> 1
                        throw 50002, 'The like operators require a string value.', 1;

                    set @sql_value =
                        case @operand_type
                            when 1 then N'N''' + replace(@operand, N'''', N'''''') + N''''
                            when 2 then @operand
                            when 3 then case @operand when N'true' then N'1' else N'0' end
                        end;

                    set @predicate =
                        @expression + N' ' + @operator + N' ' + @sql_value;
                end
                else
                    throw 50002, 'Unsupported condition operator.', 1;
            end
            else if @type = 0
                set @predicate = @expression + N' is null';
            else if @type in (1, 2, 3)
            begin
                set @sql_value =
                    case @type
                        when 1 then N'N''' + replace(@value, N'''', N'''''') + N''''
                        when 2 then @value
                        when 3 then case @value when N'true' then N'1' else N'0' end
                    end;

                set @predicate = @expression + N' = ' + @sql_value;
            end
            else
                throw 50002, 'Unsupported condition value.', 1;

            insert into @parts (predicate)
            values (@predicate);

            fetch next from condition_cursor into @key, @value, @type;
        end;

        close condition_cursor;
        deallocate condition_cursor;

        if not exists (select 1 from @parts)
            throw 50002, 'An empty condition object is not allowed.', 1;

        select @result = string_agg(
            cast(predicate as nvarchar(max)),
            N' and '
        ) within group (order by part_id)
        from @parts;

        return;
    end;

    -- Array: conditions may be separated by explicit and/or connectors.
    if @root = N'['
    begin
        declare @sequence table
        (
            sequence_id int identity(1, 1) primary key,
            segment nvarchar(max)
        );

        declare logical_cursor cursor local fast_forward for
            select [value], [type]
            from openjson(@json)
            order by try_convert(int, [key]);

        open logical_cursor;

        set @expect_condition = 1;

        fetch next from logical_cursor into @value, @type;

        while @@fetch_status = 0
        begin
            if @expect_condition = 1
            begin
                if @type = 1 and lower(@value) in (N'and', N'or')
                    throw 50002, 'A logical connector must follow a condition.', 1;

                if @type not in (4, 5)
                    throw 50002, 'Logical arrays may contain only objects, nested arrays, and connectors.', 1;

                set @child = null;

                exec $(SchemaName)._build_where_node
                    @json = @value,
                    @depth = @child_depth,
                    @result = @child out;

                if @child is null
                    throw 50002, 'A condition cannot be empty.', 1;

                if exists (select 1 from @sequence) and @after_connector = 0
                    insert into @sequence (segment) values (N'and');

                insert into @sequence (segment)
                values (N'(' + @child + N')');

                set @after_connector = 0;
                set @expect_condition = 0;
            end
            else
            begin
                if @type = 1 and lower(@value) in (N'and', N'or')
                begin
                    insert into @sequence (segment)
                    values (lower(@value));

                    set @after_connector = 1;
                    set @expect_condition = 1;
                end
                else if @type in (4, 5)
                begin
                    -- Adjacent conditions imply AND.
                    insert into @sequence (segment) values (N'and');

                    set @child = null;

                    exec $(SchemaName)._build_where_node
                        @json = @value,
                        @depth = @child_depth,
                        @result = @child out;

                    if @child is null
                        throw 50002, 'A condition cannot be empty.', 1;

                    insert into @sequence (segment)
                    values (N'(' + @child + N')');
                end
                else
                    throw 50002, 'Expected a condition or logical connector.', 1;
            end;

            fetch next from logical_cursor into @value, @type;
        end;

        close logical_cursor;
        deallocate logical_cursor;

        if not exists (select 1 from @sequence)
            throw 50002, 'An empty logical array is not allowed.', 1;

        if @expect_condition = 1
            throw 50002, 'A logical array cannot end with a connector.', 1;

        select @result = string_agg(
            cast(segment as nvarchar(max)),
            N' '
        ) within group (order by sequence_id)
        from @sequence;

        return;
    end;

    throw 50002, 'A condition must be a JSON object or array.', 1;
end;
go