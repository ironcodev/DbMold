-- =============================================
-- $(SchemaName)._validate_json_spec
-- =============================================
-- validates a json string, throws an error if it is not valid.
-- returns
--  0: if spec is null or empty or whitespac string
--  1: if spec is a valid json string
-- =============================================
create or alter procedure $(SchemaName)._validate_json_spec
(
    @owner              sysname,
    @type               varchar(6),  -- object, array, any
    @spec               nvarchar(max),
    @validated_spec     nvarchar(max) out
)
as
begin
    set nocount on;

    declare @msg nvarchar(200)

    set @validated_spec = trim(@spec)

    if @spec is null or len(@validated_spec) = 0
    begin
        print isnull(@owner + N': ', '') + 'no json spec specified.'
        return 0;
    end

    set @type = trim(isnull(@type, 'any'))

    if @type not in ('object', 'array', 'any')
        set @msg = N'_validate_json_spec: invalid @type';
    else
    if isjson(@spec) = 0
        set @msg = isnull(@owner + N': ', '') + N'invalid JSON spec.';
    else
    begin
        if @type = 'array' and left(@validated_spec, 1) <> N'['
            set @msg = isnull(@owner + N': ', '') + N'json array expected.';
        else
        if @type = 'object' and left(@validated_spec, 1) <> N'{'
            set @msg = isnull(@owner + N': ', '') + N'json object expected.';
    end

    if @msg is null
        return 1;

    throw 50000, @msg, 1;
end
go
