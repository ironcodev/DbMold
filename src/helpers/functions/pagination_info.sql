create or alter function $(SchemaName).pagination_info
(
	@page			int,
	@page_size		int
)
returns @result
table
(
	[page]			int,
	[page_size]		int,
	[record_count]	int,
	[page_count]	int,
	[from]			int,
	[to]			int
)
as
begin
	declare @record_count	int
	declare @page_count		int
	declare @from			int
	declare @to				int

	set @page			= isnull(@page, 1)
	set @page_size		= isnull(@page_size, 10)
	set @record_count	= isnull(@record_count, 0)

	if @page <= 0
		set @page = 1

	if @page_size <= 0 or @page_size > 1000000
		set @page_size = 10

	if @record_count < 0
		set @record_count = 0

	set @page_count = @record_count / @page_size
	
	if @record_count > @page_count * @page_size
		set @page_count = @page_count + 1

	if @page > @page_count
		set @page = @page_count

	set @from = (@page - 1) * @page_size + 1
	set @to = @from + @page_size - 1

	insert into @result
	(
		[page], [page_size], [record_count], [page_count], [from], [to]
	)
	values
	(
		@page, @page_size, @record_count, @page_count, @from, @to
	)

	return
end
go
