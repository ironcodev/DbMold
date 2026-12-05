drop table if exists [ mo].__sstr_test_tbl;

if exists (select 1 from sys.schemas where name = N' mo')
    drop schema [ mo];
