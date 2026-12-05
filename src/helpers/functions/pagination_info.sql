create or alter function $(SchemaName).pagination_info
(
	@page			int,
	@page_size		int,
	@record_count	int,
	@pages_length	int
)
returns @result
table
(
	[page]			int not null default(0),
	[page_size]		int not null default(0),
	[record_count]	int not null default(0),
	[page_count]	int not null default(0),
	[from_page]		int not null default(0),
	[to_page]		int not null default(0),
	[from_row]		int not null default(0),
	[to_row]		int not null default(0)
)
as
begin
	declare @page_count		int
	declare @from_page		int
	declare @to_page		int
	declare @from_row		int
	declare @to_row			int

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

	set @from_row = (@page - 1) * @page_size + 1
	set @to_row = @from_page + @page_size - 1

	set @from_page = @page
	set @to_page = @page + @pages_length

	insert into @result
	(
		[page], [page_size], [record_count], [page_count], [from_page], [to_page], [from_row], [to_row]
	)
	values
	(
		@page, @page_size, @record_count, @page_count, @from_page, @to_page, @from_row, @to_row
	)

	return
end
go
