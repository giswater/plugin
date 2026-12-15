/*
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
*/

BEGIN;

SET client_min_messages TO WARNING;

SET search_path = "SCHEMA_NAME", public, pg_catalog;

SELECT * FROM no_plan();

-- The form query for state follows edit mode and the current psector. With no
-- transaction mode it keeps only id < 2, which is how planified rows lost their label.
-- Publication must ignore that filter. state_type id 2 is a different domain.

CREATE SCHEMA publi_tdom;
ALTER DEFAULT PRIVILEGES IN SCHEMA publi_tdom GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO role_system;
GRANT USAGE ON SCHEMA publi_tdom TO role_system;

CREATE TABLE publi_tdom.value_state (id integer PRIMARY KEY, name text);
CREATE TABLE publi_tdom.value_state_type (id integer PRIMARY KEY, name text, state integer);
CREATE TABLE publi_tdom.exploitation (expl_id integer PRIMARY KEY, name text);
CREATE TABLE publi_tdom.config_param_user (parameter text, value text, cur_user text);
CREATE TABLE publi_tdom.config_form_fields (
    formname text, formtype text, tabname text, columnname text, widgettype text,
    label text, tooltip text, dv_querytext text
);
CREATE TABLE publi_tdom.src_arc (
    arc_id integer PRIMARY KEY,
    state integer,
    state_type integer,
    expl_id integer,
    custom_length numeric(12,2),
    gis_length numeric(12,2),
    is_operative boolean,
    sys_type text,
    arc_type text,
    closed boolean,
    closed_valve boolean,
    broken boolean,
    broken_valve boolean
);

INSERT INTO publi_tdom.value_state VALUES (0, 'OBSOLETE'), (1, 'OPERATIVE'), (2, 'PLANIFIED');
INSERT INTO publi_tdom.value_state_type VALUES (1, 'OPERATIVE', 1), (2, 'RECONSTRUCT', 2);
CREATE VIEW publi_tdom.v_value_state AS SELECT id, name FROM publi_tdom.value_state;
GRANT SELECT ON ALL TABLES IN SCHEMA publi_tdom TO role_system;
INSERT INTO publi_tdom.exploitation VALUES (1, 'Expl one');
INSERT INTO publi_tdom.config_form_fields VALUES
    ('src_arc', 'form_feature', 'tab_data', 'state', 'combo', 'State:', 'state',
     $q$WITH psector_value AS (
        SELECT value::integer AS psector_value FROM config_param_user
        WHERE parameter = 'plan_psector_current' AND cur_user = current_user),
      tg_op_value AS (
        SELECT value::text AS tg_op_value FROM config_param_user
        WHERE parameter = 'utils_transaction_mode' AND cur_user = current_user)
      SELECT id::integer AS id, name AS idval FROM v_value_state
      WHERE id IS NOT NULL AND CASE
        WHEN (SELECT tg_op_value FROM tg_op_value) != 'INSERT' THEN id IN (0,1,2)
        WHEN (SELECT tg_op_value FROM tg_op_value) = 'INSERT'
         AND (SELECT psector_value FROM psector_value) IS NOT NULL THEN id = 2
        ELSE id < 2
      END$q$),
    ('src_arc', 'form_feature', 'tab_data', 'state_type', 'combo', 'State type:', 'state_type',
     'SELECT id, name AS idval FROM value_state_type WHERE id IS NOT NULL'),
    ('src_arc', 'form_feature', 'tab_data', 'expl_id', 'combo', 'Exploitation', NULL,
     'SELECT expl_id AS id, name AS idval FROM exploitation');
INSERT INTO publi_tdom.src_arc VALUES
    (1, 0, 1, 1, 10.50, 99.00, false, 'PIPE', 'FD', true, false, false, true),
    (2, 1, 1, 1, NULL, 4.25, true, 'VARC', 'FD', false, false, false, false),
    (3, 2, 2, 1, NULL, NULL, true, 'PIPE', 'FD', false, false, false, false);

INSERT INTO publi.config_publi_table (source_schema, source_relation, target_name, object_type, pk_columns, rls_mode)
VALUES ('publi_tdom', 'src_arc', 'tst_dom_arc', 'other', '{arc_id}', 'none');

CREATE TEMP TABLE tst_res (step text, res json);

INSERT INTO tst_res SELECT 'create', publi.gw_fct_publi_sync('{"data":{"targets":["tst_dom_arc"],"resetSelectors":false}}');

SELECT is((SELECT res ->> 'status' FROM tst_res WHERE step = 'create'), 'Accepted', 'create: status Accepted');
SELECT is(
    (SELECT coalesce(string_agg(error, '; '), '') FROM publi.sync_log WHERE target_name = 'tst_dom_arc' AND error IS NOT NULL),
    '', 'create: sync_log has no error');
SELECT is((SELECT state_name FROM publi.tst_dom_arc WHERE arc_id = 3), 'PLANIFIED', 'decode: state 2 -> PLANIFIED');
SELECT is((SELECT state_type_name FROM publi.tst_dom_arc WHERE arc_id = 3), 'RECONSTRUCT', 'decode: state_type 2 stays RECONSTRUCT');

SELECT is((SELECT count(*)::int FROM publi.sys_domain WHERE target_name = 'tst_dom_arc' AND column_name = 'state'), 3,
    'domain: state has 0, 1 and 2');
SELECT is((SELECT idval FROM publi.sys_domain WHERE target_name = 'tst_dom_arc' AND column_name = 'state' AND id = '2'),
    'PLANIFIED', 'domain: state 2 is PLANIFIED');
SELECT is((SELECT idval FROM publi.sys_domain WHERE target_name = 'tst_dom_arc' AND column_name = 'state_type' AND id = '2'),
    'RECONSTRUCT', 'domain: state_type 2 is not the state label');
SELECT is((
    SELECT count(*)::int
    FROM publi.tst_dom_arc AS a
    LEFT JOIN publi.sys_domain AS d
      ON d.target_name = 'tst_dom_arc' AND d.column_name = 'state' AND d.id = a.state::text
    WHERE a.state IS NOT NULL AND (d.idval IS NULL OR a.state_name IS DISTINCT FROM d.idval)
), 0, 'domain: state_name matches sys_domain');

SELECT ok(
    (SELECT dv_querytext LIKE '%v_value_state%' AND dv_querytext LIKE '%id < 2%'
     FROM publi_tdom.config_form_fields WHERE columnname = 'state'),
    'form: editing filter is unchanged');

-- the editor can now offer only the planified state; publication must keep the other labels
UPDATE publi_tdom.config_form_fields
SET dv_querytext = 'SELECT id, name AS idval FROM v_value_state WHERE id = 2'
WHERE columnname = 'state';
INSERT INTO tst_res SELECT 'editmode', publi.gw_fct_publi_sync('{"data":{"targets":["tst_dom_arc"],"resetSelectors":false}}');
SELECT results_eq(
    $$SELECT state, state_name FROM publi.tst_dom_arc ORDER BY arc_id$$,
    $$VALUES (0, 'OBSOLETE'::text), (1, 'OPERATIVE'), (2, 'PLANIFIED')$$,
    'edit mode: labels stay on the full catalog');
SELECT is((SELECT count(*)::int FROM publi.sys_domain WHERE target_name = 'tst_dom_arc' AND column_name = 'state'), 3,
    'edit mode: sys_domain still has the three states');
SELECT ok(
    (SELECT dv_querytext = 'SELECT id, name AS idval FROM v_value_state WHERE id = 2'
     FROM publi_tdom.config_form_fields WHERE columnname = 'state'),
    'form: the editor query did change');

SELECT ok((SELECT COALESCE(custom_length, gis_length) = 10.50 FROM publi.tst_dom_arc WHERE arc_id = 1),
    'length: manual value wins');
SELECT ok((SELECT COALESCE(custom_length, gis_length) = 4.25 FROM publi.tst_dom_arc WHERE arc_id = 2),
    'length: geometry length when manual is null');
SELECT ok((SELECT COALESCE(custom_length, gis_length) IS NULL FROM publi.tst_dom_arc WHERE arc_id = 3),
    'length: both null stays null');
SELECT is((SELECT closed FROM publi.tst_dom_arc WHERE arc_id = 1), true, 'valve: closed is stored on its own');
SELECT is((SELECT closed_valve FROM publi.tst_dom_arc WHERE arc_id = 1), false, 'valve: closed_valve is not copied from closed');

SELECT ok((
    SELECT description LIKE '%state = 1%' AND description LIKE '%planified%'
    FROM publi.sys_metadata WHERE target_name = 'tst_dom_arc' AND column_name = 'state'
), 'metadata: state tells the inventory filter');
SELECT ok((
    SELECT description LIKE '%COALESCE(custom_length, gis_length)%' AND description LIKE '%metre%'
        AND description LIKE '%not covered%'
    FROM publi.sys_metadata WHERE target_name = 'tst_dom_arc' AND column_name = 'custom_length'
), 'metadata: custom_length states metres, precedence and uncovered length');
SELECT ok((
    SELECT description LIKE '%COALESCE(custom_length, gis_length)%' AND description LIKE '%custom_length is null%'
    FROM publi.sys_metadata WHERE target_name = 'tst_dom_arc' AND column_name = 'gis_length'
), 'metadata: gis_length is the fallback');
SELECT ok(
    col_description('publi.tst_dom_arc'::regclass, (
        SELECT attnum FROM pg_attribute WHERE attrelid = 'publi.tst_dom_arc'::regclass AND attname = 'custom_length'
    )) LIKE '%COALESCE(custom_length, gis_length)%',
    'metadata: COMMENT ON custom_length carries the precedence');
SELECT ok((
    SELECT description LIKE '%PIPE%' AND description LIKE '%VARC%' AND description LIKE '%Drainage%'
    FROM publi.sys_metadata WHERE target_name = 'tst_dom_arc' AND column_name = 'sys_type'
), 'metadata: sys_type is the functional class used for supply length');
SELECT ok((
    SELECT description LIKE '%sys_type%'
    FROM publi.sys_metadata WHERE target_name = 'tst_dom_arc' AND column_name = 'arc_type'
), 'metadata: arc_type is not the length class');
SELECT ok((
    SELECT description LIKE '%state = 1%' AND description LIKE '%planified%'
    FROM publi.sys_metadata WHERE target_name = 'tst_dom_arc' AND column_name = 'is_operative'
), 'metadata: is_operative is not state = 1');
SELECT ok((
    SELECT description LIKE '%Group by this id%'
    FROM publi.sys_metadata WHERE target_name = 'tst_dom_arc' AND column_name = 'expl_id'
), 'metadata: exploitation is grouped by id');
SELECT ok((
    SELECT description LIKE '%man_valve.closed%' AND description LIKE '%not the same column%'
    FROM publi.sys_metadata WHERE target_name = 'tst_dom_arc' AND column_name = 'closed'
), 'metadata: closed is not closed_valve');
SELECT ok((
    SELECT description LIKE '%valve child%'
    FROM publi.sys_metadata WHERE target_name = 'tst_dom_arc' AND column_name = 'closed_valve'
), 'metadata: closed_valve points at the child column');
SELECT ok((
    SELECT description LIKE '%man_valve.broken%'
    FROM publi.sys_metadata WHERE target_name = 'tst_dom_arc' AND column_name = 'broken'
), 'metadata: broken is the child flag');
SELECT ok((
    SELECT description LIKE '%valve child%'
    FROM publi.sys_metadata WHERE target_name = 'tst_dom_arc' AND column_name = 'broken_valve'
), 'metadata: broken_valve points at the child column');

SELECT * FROM finish();

ROLLBACK;
