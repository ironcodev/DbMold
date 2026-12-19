set ansi_nulls on
go

set quoted_identifier on
go
-- =============================================
-- Tests for $(SchemaName).column_foreign_keys
-- =============================================

create or alter procedure dbo.column_foreign_keys_setup
as
begin
    if object_id('dbo.__sstr_cfk_child', 'U') is not null
        drop table dbo.__sstr_cfk_child;
    if object_id('dbo.__sstr_cfk_parent', 'U') is not null
        drop table dbo.__sstr_cfk_parent;

    create table dbo.__sstr_cfk_parent
    (
        Id int not null IDENTITY(1,1) constraint PK_cfk_tbl primary key,
        Name nvarchar(100) not null DEFAULT (N'unknown'),
        Price decimal(18,2) null,
        ComputedCol as (Price * 2),
        SparseCol int SPARSE null,
        Code char(4) not null
    );

    -- composite unique key, so a column can be a non-PK unique column
    alter table dbo.__sstr_cfk_parent
        ADD constraint UQ_cfk_tbl_code UNIQUE (Code);

    -- child table with two single-column FKs and one composite FK
    create table dbo.__sstr_cfk_child
    (
        ChildId  int not null constraint PK_cfk_child primary key,
        ParentId int null constraint FK_cfk_child_tbl_id
                       FOREIGN key REFERENCES dbo.__sstr_cfk_parent(Id) on delete cascade,
        Code     char(4) null constraint FK_cfk_child_tbl_code
                       FOREIGN key REFERENCES dbo.__sstr_cfk_parent(Code) on delete NO ACTION on update set null,
        Price    decimal(18,2) null
    );

    exec sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Identifier of the row',
        @level0type = N'schema', @level0name = N'dbo',
        @level1type = N'table',  @level1name = N'__sstr_cfk_parent',
        @level2type = N'COLUMN', @level2name = N'Id';

    if object_id('dbo.__sstr_cfk_multi_fk', 'U') is not null
        drop table dbo.__sstr_cfk_multi_fk;
    if object_id('dbo.__sstr_cfk_parent_a', 'U') is not null
        drop table dbo.__sstr_cfk_parent_a;
    if object_id('dbo.__sstr_cfk_parent_b', 'U') is not null
        drop table dbo.__sstr_cfk_parent_b;

    create table dbo.__sstr_cfk_parent_a
    (
        Id int not null constraint PK_cfk_parent_a primary key
    );

    create table dbo.__sstr_cfk_parent_b
    (
        Id int not null constraint PK_cfk_parent_b primary key
    );

    create table dbo.__sstr_cfk_multi_fk
    (
        RefId int null
            constraint FK_cfk_multi_fk_a FOREIGN key REFERENCES dbo.__sstr_cfk_parent_a(Id) on delete cascade on update cascade,
            constraint FK_cfk_multi_fk_b FOREIGN key (RefId) REFERENCES dbo.__sstr_cfk_parent_b(Id)  on delete NO ACTION on update set null
    );
end
go

create or alter procedure dbo.column_foreign_keys_teardown
as
begin
    if object_id('dbo.__sstr_cfk_child', 'U') is not null
        drop table dbo.__sstr_cfk_child;
    if object_id('dbo.__sstr_cfk_parent', 'U') is not null
        drop table dbo.__sstr_cfk_parent;
    
    if object_id('dbo.__sstr_cfk_multi_fk', 'U') is not null
        drop table dbo.__sstr_cfk_multi_fk;
    if object_id('dbo.__sstr_cfk_parent_a', 'U') is not null
        drop table dbo.__sstr_cfk_parent_a;
    if object_id('dbo.__sstr_cfk_parent_b', 'U') is not null
        drop table dbo.__sstr_cfk_parent_b;
end
go

-- 19. FK column reports the FK constraint name.
create or alter procedure sstr.column_foreign_keys_fk_column_reports_constraint
as
begin
    exec dbo.column_foreign_keys_setup;

    declare @info table
    (
        direction               varchar(8),
        constraint_name         nvarchar(500),
        child_column            sysname,
        parent_schema sysname,
        parent_table sysname,
        parent_column           sysname,
        key_index_id            int,
        constraint_column_id    int,
        disabled                bit,
        not_trusted             bit,
        delete_rule             nvarchar(60),
        update_rule             nvarchar(60)
    )
    
    insert into @info
    select
        direction,
        constraint_name,
        child_column,
        parent_schema,
        parent_table,
        parent_column,
        key_index_id,
        constraint_column_id,
        disabled,
        not_trusted,
        delete_rule,
        update_rule
    from $(SchemaName).column_foreign_keys(N'dbo.__sstr_cfk_child.ParentId', 'out');

    declare
        @count                  int,
        @direction              varchar(8),
        @constraint_name        nvarchar(500),
        @child_column           sysname,
        @parent_schema          sysname,
        @parent_table           sysname,
        @parent_column          sysname,
        @key_index_id           int,
        @constraint_column_id   int,
        @disabled               bit,
        @not_trusted            bit,
        @delete_rule            nvarchar(60),
        @update_rule            nvarchar(60)

    select @count = count(*) from @info

    exec Assert.Equals @count, 1;
    select
        @direction              = [direction],
        @constraint_name        = [constraint_name],
        @child_column           = [child_column],
        @parent_schema          = [parent_schema],
        @parent_table           = [parent_table],
        @parent_column          = [parent_column],
        @key_index_id           = [key_index_id],
        @constraint_column_id   = [constraint_column_id],
        @disabled               = [disabled],
        @not_trusted            = [not_trusted],
        @delete_rule            = [delete_rule],
        @update_rule            = [update_rule]
    from @info

    exec Assert.Equals @direction       , 'outgoing'            , 'direction';
    exec Assert.Equals @constraint_name , 'FK_cfk_child_tbl_id' , 'constraint_name';
    exec Assert.Equals @child_column    , 'ParentId'            , 'child_column';
    exec Assert.Equals @parent_schema   , 'dbo'                 , 'parent_schema';
    exec Assert.Equals @parent_table    , '__sstr_cfk_parent'   , 'parent_table';
    exec Assert.Equals @parent_column   , 'Id'                  , 'parent_column';
    exec Assert.Equals @disabled        , 0                     , 'disabled';
    exec Assert.Equals @not_trusted     , 0                     , 'not_trusted';
    exec Assert.Equals @delete_rule     , 'cascade'             , 'delete_rule';
    exec Assert.Equals @update_rule     , 'no_action'           , 'update_rule';

    exec dbo.column_foreign_keys_teardown;
end
go

create or alter procedure sstr.column_foreign_keys_multi_fk_column_reports_constraint
as
begin
    exec dbo.column_foreign_keys_setup;

    declare @info table
    (
        direction varchar(8),
        constraint_name nvarchar(500),
        child_column sysname,
        parent_schema sysname,
        parent_table sysname,
        parent_column sysname,
        key_index_id int,
        constraint_column_id int,
        disabled bit,
        not_trusted bit,
        delete_rule nvarchar(60),
        update_rule nvarchar(60)
    )
    
    insert into @info
    select
        direction,
        constraint_name,
        child_column,
        parent_schema,
        parent_table,
        parent_column,
        key_index_id,
        constraint_column_id,
        disabled,
        not_trusted,
        delete_rule,
        update_rule
    from $(SchemaName).column_foreign_keys(N'dbo.__sstr_cfk_multi_fk.RefId', 'out');

    declare
        @count                  int,
        @direction              varchar(8),
        @constraint_name        nvarchar(500),
        @child_column           sysname,
        @parent_schema          sysname,
        @parent_table           sysname,
        @parent_column          sysname,
        @key_index_id           int,
        @constraint_column_id   int,
        @disabled               bit,
        @not_trusted            bit,
        @delete_rule            nvarchar(60),
        @update_rule            nvarchar(60)

    select @count = count(*) from @info

    exec Assert.Equals @count, 2;

    select
        @direction              = [direction],
        @constraint_name        = [constraint_name],
        @child_column           = [child_column],
        @parent_schema          = [parent_schema],
        @parent_table           = [parent_table],
        @parent_column          = [parent_column],
        @key_index_id           = [key_index_id],
        @constraint_column_id   = [constraint_column_id],
        @disabled               = [disabled],
        @not_trusted            = [not_trusted],
        @delete_rule            = [delete_rule],
        @update_rule            = [update_rule]
    from @info
    where [parent_table] = '__sstr_cfk_parent_a'

    exec Assert.Equals @direction       , 'outgoing'            , 'a: direction';
    exec Assert.Equals @constraint_name , 'FK_cfk_multi_fk_a'   , 'a: constraint_name';
    exec Assert.Equals @child_column    , 'RefId'               , 'a: child_column';
    exec Assert.Equals @parent_schema   , 'dbo'                 , 'a: parent_schema';
    exec Assert.Equals @parent_column   , 'Id'                  , 'a: parent_column';
    exec Assert.Equals @disabled        , 0                     , 'a: disabled';
    exec Assert.Equals @not_trusted     , 0                     , 'a: not_trusted';
    exec Assert.Equals @delete_rule     , 'cascade'             , 'a: delete_rule';
    exec Assert.Equals @update_rule     , 'cascade'             , 'a: update_rule';

    select
        @direction              = [direction],
        @constraint_name        = [constraint_name],
        @child_column           = [child_column],
        @parent_schema          = [parent_schema],
        @parent_table           = [parent_table],
        @parent_column          = [parent_column],
        @key_index_id           = [key_index_id],
        @constraint_column_id   = [constraint_column_id],
        @disabled               = [disabled],
        @not_trusted            = [not_trusted],
        @delete_rule            = [delete_rule],
        @update_rule            = [update_rule]
    from @info
    where [parent_table] = '__sstr_cfk_parent_b'

    exec Assert.Equals @direction       , 'outgoing'            , 'b: direction';
    exec Assert.Equals @constraint_name , 'FK_cfk_multi_fk_b'   , 'b: constraint_name';
    exec Assert.Equals @child_column    , 'RefId'               , 'b: child_column';
    exec Assert.Equals @parent_schema   , 'dbo'                 , 'b: parent_schema';
    exec Assert.Equals @parent_column   , 'Id'                  , 'b: parent_column';
    exec Assert.Equals @disabled        , 0                     , 'b: disabled';
    exec Assert.Equals @not_trusted     , 0                     , 'b: not_trusted';
    exec Assert.Equals @delete_rule     , 'no_action'           , 'b: delete_rule';
    exec Assert.Equals @update_rule     , 'set_null'            , 'b: update_rule';

    exec dbo.column_foreign_keys_teardown;
end
go