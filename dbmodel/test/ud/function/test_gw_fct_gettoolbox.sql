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

-- Plan for 11 tests
SELECT plan(11);

-- Create roles for testing
CREATE USER plan_user;
GRANT role_plan to plan_user;

CREATE USER epa_user;
GRANT role_epa to epa_user;

CREATE USER edit_user;
GRANT role_edit to edit_user;

CREATE USER om_user;
GRANT role_om to om_user;

CREATE USER basic_user;
GRANT role_basic to basic_user;

-- role_cibs is not part of the built-in chain. role_emptybox has no toolbox rows.
DO $do$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'role_cibs') THEN
        CREATE ROLE role_cibs NOLOGIN;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'role_emptybox') THEN
        CREATE ROLE role_emptybox NOLOGIN;
    END IF;
END
$do$;

CREATE USER cibs_user;
GRANT role_basic TO role_cibs;
GRANT role_cibs TO cibs_user;

INSERT INTO sys_role (id, context) VALUES ('role_cibs', 'cibs');
INSERT INTO sys_role (id, context) VALUES ('role_emptybox', 'emptybox');

INSERT INTO sys_function (id, function_name, project_type, function_type, input_params, return_type, descript, sys_role, source)
VALUES (-9901, 'gw_fct_toolbox_cibs_probe', 'utils', 'function', 'json', 'json', 'toolbox probe', 'role_cibs', 'core');

INSERT INTO config_toolbox (id, alias, active, device)
VALUES (-9901, 'CIBS toolbox probe', true, '{4,5}');

INSERT INTO config_report (id, alias, sys_role, active, device)
VALUES (-9902, 'CIBS report probe', 'role_cibs', true, '{4,5}');

-- Extract and test the "status" field from the function's JSON response
SELECT is (
    (gw_fct_gettoolbox($${"client":{"device":4, "lang":"", "infoType":1, "epsg":25831}, "form":{},
    "feature":{}, "data":{"filterFields":{}, "pageInfo":{}, "isToolbox":true}}$$)::JSON)->>'status',
    'Accepted',
    'Check if gw_fct_gettoolbox returns status "Accepted"'
);

SELECT is (
    (gw_fct_gettoolbox($${"client":{"device":4, "lang":"", "infoType":1, "epsg":25831}, "form":{},
    "feature":{}, "data":{"filterFields":{}, "pageInfo":{}, "filterText":"c"}}$$)::JSON)->>'status',
    'Accepted',
    'Check if gw_fct_gettoolbox with filterText returns status "Accepted"'
);

SELECT set_config(
    'gw.toolbox',
    gw_fct_gettoolbox($${"client":{"device":4, "lang":"", "infoType":1, "epsg":25831}, "form":{},
    "feature":{}, "data":{"filterFields":{}, "pageInfo":{}, "isToolbox":true}}$$)::text,
    true
);

-- Superuser is a member of every role, so an empty role would show up if the function emitted empty groups.
SELECT ok (
    ((current_setting('gw.toolbox')::json -> 'body' -> 'data' -> 'processes' -> 'fields')::jsonb ? 'cibs')
    AND NOT ((current_setting('gw.toolbox')::json -> 'body' -> 'data' -> 'processes' -> 'fields')::jsonb ? 'emptybox')
    AND ((current_setting('gw.toolbox')::json -> 'body' -> 'data' -> 'reports' -> 'fields')::jsonb ? 'cibs')
    AND NOT ((current_setting('gw.toolbox')::json -> 'body' -> 'data' -> 'reports' -> 'fields')::jsonb ? 'emptybox'),
    'role_cibs appears and role_emptybox does not when it has no processes and no reports'
);

SELECT is (
    (SELECT e->>'functionname'
     FROM json_array_elements(current_setting('gw.toolbox')::json -> 'body' -> 'data' -> 'processes' -> 'fields' -> 'cibs') e
     WHERE (e->>'id')::int = -9901),
    'gw_fct_toolbox_cibs_probe',
    'inserted toolbox function is returned in the cibs group'
);

SELECT is (
    (SELECT e->>'alias'
     FROM json_array_elements(current_setting('gw.toolbox')::json -> 'body' -> 'data' -> 'reports' -> 'fields' -> 'cibs') e
     WHERE (e->>'id')::int = -9902),
    'CIBS report probe',
    'inserted report is returned in the cibs group'
);

-- Member of role_cibs (and role_basic only). Not of om/edit/epa/plan/admin.
SET ROLE cibs_user;

SELECT set_config(
    'gw.toolbox',
    gw_fct_gettoolbox($${"client":{"device":4, "lang":"", "infoType":1, "epsg":25831}, "form":{},
    "feature":{}, "data":{"filterFields":{}, "pageInfo":{}, "isToolbox":true}}$$)::text,
    true
);

SELECT is (
    (current_setting('gw.toolbox')::json)->>'status',
    'Accepted',
    'gw_fct_gettoolbox as role_cibs returns Accepted'
);

SELECT is (
    (SELECT COALESCE(json_agg(k ORDER BY k), '[]'::json)::jsonb
     FROM json_object_keys(current_setting('gw.toolbox')::json -> 'body' -> 'data' -> 'processes' -> 'fields') k),
    '["cibs"]'::jsonb,
    'role_cibs user only sees the cibs process group'
);

SELECT is (
    (SELECT COALESCE(json_agg(k ORDER BY k), '[]'::json)::jsonb
     FROM json_object_keys(current_setting('gw.toolbox')::json -> 'body' -> 'data' -> 'reports' -> 'fields') k),
    '["basic", "cibs"]'::jsonb,
    'role_cibs user sees its report and inherited role_basic reports'
);

-- role_epa inherits edit, om and basic. It does not inherit plan, admin or system.
SET ROLE epa_user;

SELECT set_config(
    'gw.toolbox',
    gw_fct_gettoolbox($${"client":{"device":4, "lang":"", "infoType":1, "epsg":25831}, "form":{},
    "feature":{}, "data":{"filterFields":{}, "pageInfo":{}, "isToolbox":true}}$$)::text,
    true
);

SELECT is (
    (current_setting('gw.toolbox')::json)->>'status',
    'Accepted',
    'gw_fct_gettoolbox as role_epa returns Accepted'
);

SELECT is (
    (SELECT COALESCE(json_agg(k ORDER BY k), '[]'::json)::jsonb
     FROM json_object_keys(current_setting('gw.toolbox')::json -> 'body' -> 'data' -> 'processes' -> 'fields') k),
    '["edit", "epa", "om"]'::jsonb,
    'role_epa sees om, edit and epa, not plan, admin or custom roles'
);

SELECT ok (
    ((current_setting('gw.toolbox')::json -> 'body' -> 'data' -> 'reports' -> 'fields')::jsonb ? 'basic')
    AND NOT ((current_setting('gw.toolbox')::json -> 'body' -> 'data' -> 'reports' -> 'fields')::jsonb ? 'plan')
    AND NOT ((current_setting('gw.toolbox')::json -> 'body' -> 'data' -> 'reports' -> 'fields')::jsonb ? 'admin')
    AND NOT ((current_setting('gw.toolbox')::json -> 'body' -> 'data' -> 'reports' -> 'fields')::jsonb ? 'system')
    AND NOT ((current_setting('gw.toolbox')::json -> 'body' -> 'data' -> 'reports' -> 'fields')::jsonb ? 'cibs')
    AND NOT ((current_setting('gw.toolbox')::json -> 'body' -> 'data' -> 'reports' -> 'fields')::jsonb ? 'emptybox'),
    'role_epa sees basic reports and not higher roles or role_cibs'
);

RESET ROLE;

-- Finish the test
SELECT finish();

ROLLBACK;
