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

SELECT plan(15);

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

-- Stamp legacy audit on the source arc so replace must not copy them (#967)
UPDATE arc
SET created_at = '2020-01-01 12:00:00+00', created_by = 'legacy_user',
	updated_at = '2020-06-15 12:00:00+00', updated_by = 'legacy_updater',
	asset_id = 'ASSET-OLD', sys_code = 'SYS-OLD'
WHERE arc_id = '154';

CREATE TEMP TABLE _replace_result AS
SELECT gw_fct_setfeaturereplace($${"client":{"device":4, "lang":"", "infoType":1, "epsg":25831}, "form":{}, "feature":{"type":"arc"},
    "data":{"filterFields":{}, "pageInfo":{}, "old_feature_id":"154", "feature_type_new":"WACCEL", "featurecat_id":"WACCEL-CC020",
    "workcat_id_end":"work1", "enddate":"2024-08-27", "keep_elements":"False", "keep_epa_values":"True",
    "keep_asset_id":"True", "keep_sys_code":"False"}}$$)::json AS result;

SELECT is(
    (SELECT result->>'status' FROM _replace_result),
    'Accepted',
    'Check if gw_fct_setfeaturereplace returns status "Accepted"'
);

SELECT is(
    (SELECT created_by FROM arc WHERE arc_id = '154'),
    'legacy_user',
    'Obsolete arc keeps original created_by after feature replace'
);

SELECT is(
    (SELECT created_by::text FROM arc WHERE arc_id = (
        SELECT (result->'body'->'data'->>'featureId')::int8 FROM _replace_result)),
    current_user::text,
    'New arc gets created_by from current user, not copied from old'
);

SELECT ok(
    (SELECT created_at FROM arc WHERE arc_id = (
        SELECT (result->'body'->'data'->>'featureId')::int8 FROM _replace_result))
    IS DISTINCT FROM '2020-01-01 12:00:00+00'::timestamptz,
    'New arc gets fresh created_at, not copied from old'
);

SELECT is(
    (SELECT asset_id FROM arc WHERE arc_id = (
        SELECT (result->'body'->'data'->>'featureId')::int8 FROM _replace_result)),
    'ASSET-OLD',
    'keep_asset_id true copies asset_id onto the new arc'
);

SELECT is(
    (SELECT sys_code FROM arc WHERE arc_id = (
        SELECT (result->'body'->'data'->>'featureId')::int8 FROM _replace_result)),
    NULL,
    'keep_sys_code false leaves sys_code null on the new arc'
);

-- Column itself NULL (the real bug): disable/restore must not rewrite invalid JSON.
-- UD connec replace cannot be used here: ve_connec has no epa_type.
UPDATE config_param_system SET value = NULL WHERE parameter = 'edit_gully_proximity';

SELECT is(
    (gw_fct_setfeaturereplace($${"client":{"device":4, "lang":"", "infoType":1, "epsg":25831}, "form":{}, "feature":{"type":"gully"},
    "data":{"filterFields":{}, "pageInfo":{}, "old_feature_id":"30080", "feature_type_new":"GINLET", "featurecat_id":"SGRT3",
    "workcat_id_end":"work1", "enddate":"2024-08-27", "keep_elements":"False", "keep_epa_values":"False"}}$$)::JSON)->>'status',
    'Accepted',
    'Check if gw_fct_setfeaturereplace gully returns status "Accepted" when edit_gully_proximity is NULL'
);

SELECT ok(
    (SELECT value FROM config_param_system WHERE parameter = 'edit_gully_proximity') IS NULL,
    'gw_fct_setfeaturereplace restores edit_gully_proximity when the column is NULL'
);

-- Link: the new one takes the place of the old one and the connec stays connected.
-- Link 315 belongs to connec 3183 and is listed in psector 1.
CREATE TEMP TABLE _old_link AS SELECT * FROM link WHERE link_id = 315;
CREATE TEMP TABLE _old_connec AS SELECT arc_id, pjoint_id, pjoint_type, omzone_id FROM connec WHERE connec_id = 3183;

CREATE TEMP TABLE _replace_link AS
SELECT gw_fct_setfeaturereplace($${"client":{"device":4, "lang":"", "infoType":1, "epsg":25831}, "form":{}, "feature":{"type":"link"},
    "data":{"filterFields":{}, "pageInfo":{}, "old_feature_id":"315", "feature_type_new":"CONDUITLINK", "featurecat_id":"PVC-CC030_D",
    "workcat_id_end":"work1", "enddate":"2024-08-27", "keep_elements":"False"}}$$)::json AS result;

CREATE TEMP TABLE _new_link AS
SELECT * FROM link WHERE link_id = (SELECT (result->'body'->'data'->>'featureId')::int8 FROM _replace_link);

SELECT is(
    (SELECT result->>'status' FROM _replace_link),
    'Accepted',
    'Replace of a link returns status "Accepted"'
);

SELECT results_eq(
    'SELECT state::int, workcat_id_end::text, enddate FROM link WHERE link_id = 315',
    $$VALUES (0, 'work1'::text, '2024-08-27'::date)$$,
    'Old link is obsolete with its end workcat and date'
);

SELECT results_eq(
    'SELECT link_id <> 315, state::int, link_type::text, linkcat_id::text, workcat_id::text, builtdate, enddate FROM _new_link',
    $$VALUES (true, 1, 'CONDUITLINK'::text, 'PVC-CC030_D'::text, 'work1'::text, '2024-08-27'::date, NULL::date)$$,
    'New link is operative with the new catalog, workcat and builtdate'
);

SELECT results_eq(
    'SELECT feature_id, feature_type, exit_id, exit_type, sector_id, dma_id, dwfzone_id, omzone_id, is_operative, the_geom::text FROM _new_link',
    'SELECT feature_id, feature_type, exit_id, exit_type, sector_id, dma_id, dwfzone_id, omzone_id, is_operative, the_geom::text FROM _old_link',
    'New link keeps the ends, mapzones and geometry of the old one'
);

SELECT results_eq(
    'SELECT arc_id, pjoint_id, pjoint_type, omzone_id FROM connec WHERE connec_id = 3183',
    'SELECT arc_id, pjoint_id, pjoint_type, omzone_id FROM _old_connec',
    'Connec stays connected after replacing its link'
);

SELECT is(
    (SELECT link_id FROM plan_psector_x_connec WHERE connec_id = 3183 AND psector_id = 1 AND state = 0),
    (SELECT link_id FROM _new_link),
    'Psector points to the new link'
);

-- Link of a gully, changing the link type
CREATE TEMP TABLE _replace_gully_link AS
SELECT gw_fct_setfeaturereplace($${"client":{"device":4, "lang":"", "infoType":1, "epsg":25831}, "form":{}, "feature":{"type":"link"},
    "data":{"filterFields":{}, "pageInfo":{}, "old_feature_id":"472", "feature_type_new":"VLINK", "featurecat_id":"VIRTUAL",
    "workcat_id_end":"work1", "enddate":"2024-08-27", "keep_elements":"False"}}$$)::json AS result;

SELECT results_eq(
    'SELECT link_type::text, feature_id, feature_type::text FROM link JOIN man_vlink USING (link_id)
     WHERE link_id = (SELECT (result->''body''->''data''->>''featureId'')::int8 FROM _replace_gully_link)',
    'SELECT ''VLINK''::text, feature_id, feature_type::text FROM link WHERE link_id = 472',
    'Replace of a gully link can change the link type'
);

-- Finish the test
SELECT finish();

ROLLBACK;
