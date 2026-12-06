-- Run this and send Claude the result (it contains no keys or passwords).
select schemaname, tablename, policyname, cmd, roles, qual, with_check
from pg_policies where schemaname in ('public','storage') order by 1,2,3;
select tablename, rowsecurity from pg_tables where schemaname = 'public';
