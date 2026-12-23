/*
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
*/
BEGIN;

-- Suppress NOTICE messages
SET client_min_messages TO WARNING;

SET search_path = "SCHEMA_NAME", public, pg_catalog;

SELECT plan(21);

CREATE TABLE gw_test_widen (id varchar(10) PRIMARY KEY, val int4, code varchar(5));
CREATE TABLE gw_test_widen_child (id serial PRIMARY KEY, parent_id varchar(5) REFERENCES gw_test_widen (id));
CREATE VIEW gw_test_widen_v AS SELECT id, val FROM gw_test_widen;
CREATE VIEW gw_test_widen_v2 AS SELECT id FROM gw_test_widen_v;
COMMENT ON VIEW gw_test_widen_v IS 'view comment';
COMMENT ON COLUMN gw_test_widen_v.id IS 'column comment';
ALTER VIEW gw_test_widen_v ALTER COLUMN val SET DEFAULT 7;
GRANT SELECT ON gw_test_widen_v TO role_basic;
GRANT UPDATE (val) ON gw_test_widen_v TO role_basic;
CREATE FUNCTION gw_test_widen_trg() RETURNS trigger LANGUAGE plpgsql AS $f$BEGIN RETURN NEW; END$f$;
CREATE TRIGGER gw_test_widen_upd BEFORE UPDATE OF id ON gw_test_widen FOR EACH ROW EXECUTE FUNCTION gw_test_widen_trg();
CREATE TRIGGER gw_test_widen_v_ins INSTEAD OF INSERT ON gw_test_widen_v FOR EACH ROW EXECUTE FUNCTION gw_test_widen_trg();

SELECT is(
    (gw_fct_admin_widen_columns($${"data":{"columns":[
        {"table":"gw_test_widen", "column":"id", "dataType":"varchar(30)"},
        {"table":"gw_test_widen", "column":"val", "dataType":"int8"},
        {"table":"gw_test_widen_child", "column":"parent_id", "dataType":"varchar(30)"}]}}$$))->>'status',
    'Accepted',
    'Widening varchar and int4 columns returns status "Accepted"'
);

SELECT col_type_is('gw_test_widen', 'id', 'varchar(30)', 'Table column id is varchar(30)');
SELECT col_type_is('gw_test_widen', 'val', 'int8', 'Table column val is int8');
SELECT col_type_is('gw_test_widen_child', 'parent_id', 'varchar(30)', 'FK column parent_id is varchar(30)');
SELECT col_type_is('gw_test_widen_v', 'id', 'varchar(30)', 'Recreated view exposes varchar(30)');
SELECT col_type_is('gw_test_widen_v2', 'id', 'varchar(30)', 'View built on the view is recreated too');
SELECT is(obj_description('gw_test_widen_v'::regclass, 'pg_class'), 'view comment', 'View comment is kept');
SELECT is(col_description('gw_test_widen_v'::regclass, 1), 'column comment', 'View column comment is kept');
SELECT ok(has_table_privilege('role_basic', 'gw_test_widen_v', 'SELECT'), 'View grant is kept');
SELECT ok(has_column_privilege('role_basic', 'gw_test_widen_v', 'val', 'UPDATE'), 'View column grant is kept');
SELECT is(
    (SELECT pg_get_expr(adbin, adrelid) FROM pg_attrdef WHERE adrelid = 'gw_test_widen_v'::regclass),
    '7',
    'View column default is kept'
);
SELECT has_trigger('gw_test_widen', 'gw_test_widen_upd', 'Table trigger with UPDATE OF the column is recreated');
SELECT has_trigger('gw_test_widen_v', 'gw_test_widen_v_ins', 'INSTEAD OF trigger on the view is kept');
SELECT fk_ok('gw_test_widen_child', 'parent_id', 'gw_test_widen', 'id', 'Foreign key survives');

SELECT is(
    json_array_length((gw_fct_admin_widen_columns($${"data":{"columns":[
        {"table":"gw_test_widen", "column":"id", "dataType":"varchar(30)"}]}}$$))->'widened'),
    0,
    'A column already as wide is left alone'
);

SELECT throws_like(
    $$SELECT gw_fct_admin_widen_columns('{"data":{"columns":[{"table":"gw_test_widen", "column":"id", "dataType":"int4"}]}}')$$,
    '%cannot widen%',
    'A type change that is not a widening raises'
);

SELECT throws_like(
    $$SELECT gw_fct_admin_widen_columns('{"data":{"columns":[{"table":"gw_test_widen", "column":"nope", "dataType":"varchar(30)"}]}}')$$,
    '%does not exist%',
    'A missing column raises'
);

SELECT is(
    (gw_fct_admin_widen_columns($${"data":{"columns":[
        {"table":"gw_test_widen", "column":"nope", "dataType":"varchar(30)", "optional":true}]}}$$))->>'status',
    'Accepted',
    'A missing optional column is skipped'
);

CREATE VIEW public.gw_test_widen_ext AS SELECT code FROM gw_test_widen;

SELECT is(
    (gw_fct_admin_widen_columns($${"data":{"onBlocked":"skip", "columns":[
        {"table":"gw_test_widen", "column":"code", "dataType":"varchar(30)"}]}}$$))->>'status',
    'Skipped',
    'onBlocked skip returns status "Skipped" when another schema depends on the column'
);
SELECT col_type_is('gw_test_widen', 'code', 'varchar(5)', 'A skipped column is not changed');

SELECT throws_like(
    $$SELECT gw_fct_admin_widen_columns('{"data":{"columns":[{"table":"gw_test_widen", "column":"code", "dataType":"varchar(30)"}]}}')$$,
    '%does not use DROP CASCADE%',
    'onBlocked raise (default) raises when another schema depends on the column'
);

SELECT * FROM finish();

ROLLBACK;
