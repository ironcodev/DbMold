set ansi_nulls on;
set quoted_identifier on;
go
-- =============================================
-- Tests for $(SchemaName).table_dependencies
-- =============================================

create or alter procedure dbo.table_dependencies_setup
as
begin
    exec dbo.table_dependencies_teardown;

    create table dbo.__sstr_tdep_tbl
    (
        Id      int           not null constraint PK_tdep_tbl primary key,
        Name    nvarchar(50)  not null constraint DF_tdep_tbl_name DEFAULT (N''),
        Code    int           not null,
        constraint UQ_tdep_tbl_code UNIQUE (Code),
        constraint CK_tdep_tbl_name CHECK (len(Name) >= 0)
    );

    create index IX_tdep_tbl_name
        on dbo.__sstr_tdep_tbl (Name);

    create table dbo.__sstr_tdep_ref
    (
        Id       int not null constraint PK_tdep_ref primary key,
        ParentId int not null,
        constraint FK_tdep_ref_tbl FOREIGN key (ParentId)
            REFERENCES dbo.__sstr_tdep_tbl(Id)
    );

    exec(N'create view dbo.__sstr_tdep_vw with SCHEMABINDING
           as select Id, Name from dbo.__sstr_tdep_tbl;');

    exec(N'create procedure dbo.__sstr_tdep_proc
           as select Id, Name from dbo.__sstr_tdep_tbl;');

    exec(N'create TRIGGER dbo.__sstr_tdep_tr
           on dbo.__sstr_tdep_tbl
           AFTER insert
           as
           begin
               set nocount on;
           end;');
end
go

create or alter procedure dbo.table_dependencies_teardown
as
begin
    if exists
    (
        select 1
        from sys.security_policies
        where name = N'__sstr_tdep_policy'
          and schema_id = schema_id(N'dbo')
    )
        drop SECURITY POLICY dbo.__sstr_tdep_policy;

    if object_id(N'dbo.__sstr_tdep_predicate', N'if') is not null
        drop function dbo.__sstr_tdep_predicate;

    if object_id(N'dbo.__sstr_tdep_tr', N'TR') is not null
        drop TRIGGER dbo.__sstr_tdep_tr;

    if object_id(N'dbo.__sstr_tdep_proc', N'P') is not null
        drop procedure dbo.__sstr_tdep_proc;

    if object_id(N'dbo.__sstr_tdep_vw', N'V') is not null
        drop view dbo.__sstr_tdep_vw;

    if object_id(N'dbo.__sstr_tdep_ref', N'U') is not null
        drop table dbo.__sstr_tdep_ref;

    if object_id(N'dbo.__sstr_tdep_tbl', N'U') is not null
        drop table dbo.__sstr_tdep_tbl;
end
go

-- =============================================
-- All dependency kinds
-- =============================================

create or alter procedure sstr.table_dependencies_finds_all_kinds
as
begin
    exec dbo.table_dependencies_setup;

    declare @deps table
    (
        dependency      nvarchar(1000),
        type_name            nvarchar(64),
        dependency_type nvarchar(10),
        direction       nvarchar(16),
        is_schema_bound bit
    );

    insert @deps
    select
        dependency,
        type_name,
        dependency_type,
        direction,
        is_schema_bound
    from $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', null);

    declare @has_fk       bit = case when exists (select 1 from @deps where type_name = N'foreign key') then 1 else 0 end;
    declare @has_default  bit = case when exists (select 1 from @deps where type_name = N'default') then 1 else 0 end;
    declare @has_check    bit = case when exists (select 1 from @deps where type_name = N'check') then 1 else 0 end;
    declare @has_pk       bit = case when exists (select 1 from @deps where type_name = N'primary key') then 1 else 0 end;
    declare @has_unique   bit = case when exists (select 1 from @deps where type_name = N'unique') then 1 else 0 end;
    declare @has_index    bit = case when exists (select 1 from @deps where type_name = N'index') then 1 else 0 end;
    declare @has_trigger  bit = case when exists (select 1 from @deps where type_name = N'trigger') then 1 else 0 end;
    declare @has_view     bit = case when exists (select 1 from @deps where type_name = N'view') then 1 else 0 end;
    declare @has_module   bit = case when exists (select 1 from @deps where type_name = N'module') then 1 else 0 end;

    exec Assert.Equals @has_fk, 1;
    exec Assert.Equals @has_default, 1;
    exec Assert.Equals @has_check, 1;
    exec Assert.Equals @has_pk, 1;
    exec Assert.Equals @has_unique, 1;
    exec Assert.Equals @has_index, 1;
    exec Assert.Equals @has_trigger, 1;
    exec Assert.Equals @has_view, 1;
    exec Assert.Equals @has_module, 1;
end
go

-- =============================================
-- Dependency classification and filtering
-- =============================================

create or alter procedure sstr.table_dependencies_filters_structural
as
begin
    exec dbo.table_dependencies_setup;

    declare @deps table
    (
        type_name            nvarchar(64),
        dependency_type nvarchar(10)
    );

    insert @deps
    select type_name, dependency_type
    from $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', 'structural');

    declare @wrong_type_count int;
    declare @view_count int;
    declare @module_count int;

    select @wrong_type_count = count(*)
    from @deps
    where dependency_type <> N'structural';

    select @view_count = count(*)
    from @deps
    where type_name = N'view';

    select @module_count = count(*)
    from @deps
    where type_name = N'module';

    exec Assert.Equals @wrong_type_count, 0;
    exec Assert.Equals @view_count, 1;
    exec Assert.Equals @module_count, 0;
end
go

create or alter procedure sstr.table_dependencies_filters_logical
as
begin
    exec dbo.table_dependencies_setup;

    declare @deps table
    (
        type_name            nvarchar(64),
        dependency_type nvarchar(10)
    );

    insert @deps
    select type_name, dependency_type
    from $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', 'logical');

    declare @wrong_type_count int;
    declare @module_count int;
    declare @view_count int;

    select @wrong_type_count = count(*)
    from @deps
    where dependency_type <> N'logical';

    select @module_count = count(*)
    from @deps
    where type_name = N'module';

    select @view_count = count(*)
    from @deps
    where type_name = N'view';

    exec Assert.Equals @wrong_type_count, 0;
    exec Assert.Equals @module_count, 1;
    exec Assert.Equals @view_count, 0;
end
go

create or alter procedure sstr.table_dependencies_invalid_filter_empty
as
begin
    exec dbo.table_dependencies_setup;

    declare @cnt int;

    select @cnt = count(*)
    from $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', 'invalid');

    exec Assert.Equals @cnt, 0;
end
go

-- =============================================
-- Foreign-key directions
-- =============================================

create or alter procedure sstr.table_dependencies_finds_incoming_fk
as
begin
    exec dbo.table_dependencies_setup;

    declare @direction nvarchar(16);

    select @direction = direction
    from $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', null)
    where type_name = N'foreign key';

    exec Assert.Equals @direction, N'incoming';
end
go

create or alter procedure sstr.table_dependencies_finds_outgoing_fk
as
begin
    exec dbo.table_dependencies_setup;

    declare @direction nvarchar(16);
    declare @dependency nvarchar(1000);

    select
        @direction = direction,
        @dependency = dependency
    from $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_ref', null)
    where type_name = N'foreign key';

    exec Assert.Equals @direction, N'outgoing';
    exec Assert.Equals @dependency, N'[dbo].[__sstr_tdep_ref].[FK_tdep_ref_tbl]';
end
go

create or alter procedure sstr.table_dependencies_finds_self_referencing_fk
as
begin
    exec dbo.table_dependencies_setup;

    create table dbo.__sstr_tdep_self
    (
        Id       int not null constraint PK_tdep_self primary key,
        ParentId int null,
        constraint FK_tdep_self FOREIGN key (ParentId)
            REFERENCES dbo.__sstr_tdep_self(Id)
    );

    declare @direction nvarchar(16);

    select @direction = direction
    from $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_self', null)
    where type_name = N'foreign key';

    exec Assert.Equals @direction, N'both';

    drop table dbo.__sstr_tdep_self;
end
go

-- =============================================
-- Schema binding
-- =============================================

create or alter procedure sstr.table_dependencies_schema_bound_view
as
begin
    exec dbo.table_dependencies_setup;

    declare @is_schema_bound bit;
    declare @dependency_type nvarchar(10);

    select
        @is_schema_bound = is_schema_bound,
        @dependency_type = dependency_type
    from $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', null)
    where dependency = N'[dbo].[__sstr_tdep_vw]';

    exec Assert.Equals @is_schema_bound, 1;
    exec Assert.Equals @dependency_type, N'structural';
end
go

create or alter procedure sstr.table_dependencies_non_schema_bound_module
as
begin
    exec dbo.table_dependencies_setup;

    declare @is_schema_bound bit;
    declare @dependency_type nvarchar(10);

    select
        @is_schema_bound = is_schema_bound,
        @dependency_type = dependency_type
    from $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', null)
    where dependency = N'[dbo].[__sstr_tdep_proc]';

    exec Assert.Equals @is_schema_bound, 0;
    exec Assert.Equals @dependency_type, N'logical';
end
go

-- =============================================
-- Exact names and result metadata
-- =============================================

create or alter procedure sstr.table_dependencies_reports_attached_object_names
as
begin
    exec dbo.table_dependencies_setup;

    declare @has_default bit = 0;
    declare @has_check bit = 0;
    declare @has_pk bit = 0;
    declare @has_unique bit = 0;
    declare @has_index bit = 0;
    declare @has_trigger bit = 0;

    if exists
    (
        select 1
        from $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', null)
        where dependency = N'[dbo].[__sstr_tdep_tbl].[DF_tdep_tbl_name]'
          and type_name = N'default'
    )
        set @has_default = 1;

    if exists
    (
        select 1
        from $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', null)
        where dependency = N'[dbo].[__sstr_tdep_tbl].[CK_tdep_tbl_name]'
          and type_name = N'check'
    )
        set @has_check = 1;

    if exists
    (
        select 1
        from $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', null)
        where dependency = N'[dbo].[__sstr_tdep_tbl].[PK_tdep_tbl]'
          and type_name = N'primary key'
    )
        set @has_pk = 1;

    if exists
    (
        select 1
        from $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', null)
        where dependency = N'[dbo].[__sstr_tdep_tbl].[UQ_tdep_tbl_code]'
          and type_name = N'unique'
    )
        set @has_unique = 1;

    if exists
    (
        select 1
        from $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', null)
        where dependency = N'[dbo].[__sstr_tdep_tbl].[IX_tdep_tbl_name]'
          and type_name = N'index'
    )
        set @has_index = 1;

    if exists
    (
        select 1
        from $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', null)
        where dependency = N'[dbo].[__sstr_tdep_tbl].[__sstr_tdep_tr]'
          and type_name = N'trigger'
    )
        set @has_trigger = 1;

    exec Assert.Equals @has_default, 1;
    exec Assert.Equals @has_check, 1;
    exec Assert.Equals @has_pk, 1;
    exec Assert.Equals @has_unique, 1;
    exec Assert.Equals @has_index, 1;
    exec Assert.Equals @has_trigger, 1;
end
go

-- =============================================
-- Empty and invalid targets
-- =============================================

create or alter procedure sstr.table_dependencies_missing_table_empty
as
begin
    declare @cnt int;

    select @cnt = count(*)
    from $(SchemaName).table_dependencies(N'dbo.__sstr_no_such_tdep', null);

    exec Assert.Equals @cnt, 0;
end
go

create or alter procedure sstr.table_dependencies_table_without_dependencies_empty
as
begin
    exec dbo.table_dependencies_teardown;

    create table dbo.__sstr_tdep_empty
    (
        Id int not null
    );

    declare @cnt int;

    select @cnt = count(*)
    from $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_empty', null);

    exec Assert.Equals @cnt, 0;

    drop table dbo.__sstr_tdep_empty;
end
go


-- =============================================
-- Security-policy dependencies
-- =============================================

create or alter procedure sstr.table_dependencies_finds_security_policy
as
begin
    exec dbo.table_dependencies_setup;

    exec(N'create function dbo.__sstr_tdep_predicate(@Id int)
           returns table
           with SCHEMABINDING
           as
           return select 1 as result where @Id = 1;');

    exec(N'create SECURITY POLICY dbo.__sstr_tdep_policy
           ADD FILTER PREDICATE dbo.__sstr_tdep_predicate(Id)
               on dbo.__sstr_tdep_tbl
           with (STATE = off);');

    declare @has_policy bit = 0;

    if exists
    (
        select 1
        from $(SchemaName).table_dependencies(N'dbo.__sstr_tdep_tbl', null)
        where type_name = N'security policy'
          and dependency = N'[dbo].[__sstr_tdep_policy]'
    )
        set @has_policy = 1;

    exec Assert.Equals @has_policy, 1;
end
go

-- =============================================
-- Cross-database input
-- =============================================

create or alter procedure sstr.table_dependencies_cross_database_table_empty
as
begin
    declare @cnt int;

    select @cnt = count(*)
    from $(SchemaName).table_dependencies(N'OtherDb.dbo.__sstr_tdep_tbl', null);

    exec Assert.Equals @cnt, 0;
end
go
