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

SELECT plan(24);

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
WHERE arc_id = '113854';

CREATE TEMP TABLE _replace_result AS
SELECT gw_fct_setfeaturereplace($${"client":{"device":4, "lang":"", "infoType":1, "epsg":25831}, "form":{}, "feature":{"type":"arc"},
    "data":{"filterFields":{}, "pageInfo":{}, "old_feature_id":"113854", "feature_type_new":"PIPE", "featurecat_id":"FD150",
    "workcat_id_end":"work1", "enddate":"2017-12-06", "keep_elements":"False", "keep_epa_values":"False",
    "keep_asset_id":"False", "keep_sys_code":"True"}}$$)::json AS result;

SELECT is(
    (SELECT result->>'status' FROM _replace_result),
    'Accepted',
    'Check if gw_fct_setfeaturereplace returns status "Accepted"'
);

SELECT is(
    (SELECT asset_id FROM arc WHERE arc_id = (
        SELECT (result->'body'->'data'->>'featureId')::int8 FROM _replace_result)),
    NULL,
    'keep_asset_id false leaves asset_id null on the new arc'
);

SELECT is(
    (SELECT sys_code FROM arc WHERE arc_id = (
        SELECT (result->'body'->'data'->>'featureId')::int8 FROM _replace_result)),
    'SYS-OLD',
    'keep_sys_code true copies sys_code onto the new arc'
);

SELECT is(
    (SELECT asset_id FROM arc WHERE arc_id = '113854'),
    'ASSET-OLD',
    'keep_asset_id false leaves asset_id on the obsolete arc'
);

SELECT is(
    (SELECT created_by FROM arc WHERE arc_id = '113854'),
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

-- Column itself NULL (the real bug): disable/restore must not rewrite invalid JSON
UPDATE config_param_system SET value = NULL WHERE parameter = 'edit_connec_proximity';

SELECT is(
    (gw_fct_setfeaturereplace($${"client":{"device":4, "lang":"", "infoType":1, "epsg":25831}, "form":{}, "feature":{"type":"connec"},
    "data":{"filterFields":{}, "pageInfo":{}, "old_feature_id":"3008", "feature_type_new":"WJOIN", "featurecat_id":"FACADE-CABINET",
    "workcat_id_end":"work1", "enddate":"2017-12-06", "keep_elements":"False", "keep_epa_values":"False"}}$$)::JSON)->>'status',
    'Accepted',
    'Check if gw_fct_setfeaturereplace connec returns status "Accepted" when edit_connec_proximity is NULL'
);

SELECT ok(
    (SELECT value FROM config_param_system WHERE parameter = 'edit_connec_proximity') IS NULL,
    'gw_fct_setfeaturereplace restores edit_connec_proximity when the column is NULL'
);

-- FLOWMETER nodeParent: cat_feature.id (FLOWMETER) is not sys_feature_class.id (METER).
-- Sample dma_id values are urn ids, not 1..5. Clear other graphconfigs so the
-- text replace of the old id cannot touch a second zone.
CREATE TEMP TABLE _mz AS
SELECT dma_id FROM dma WHERE dma_id > 0 ORDER BY dma_id LIMIT 1;

UPDATE sector SET graphconfig = NULL;
UPDATE dma SET graphconfig = NULL;
UPDATE presszone SET graphconfig = NULL;
UPDATE dqa SET graphconfig = NULL;
UPDATE dma
SET graphconfig = '{"use":[{"nodeParent":"1080","toArc":[2092]}],"ignore":[]}'::json
WHERE dma_id = (SELECT dma_id FROM _mz);

CREATE TEMP TABLE _replace_meter AS
SELECT gw_fct_setfeaturereplace($${"client":{"device":4, "lang":"", "infoType":1, "epsg":25831}, "form":{}, "feature":{"type":"node"},
    "data":{"filterFields":{}, "pageInfo":{}, "old_feature_id":"1080", "feature_type_new":"FLOWMETER", "featurecat_id":"FLOWMETER-01-DN200",
    "workcat_id_end":"work1", "enddate":"2017-12-06", "keep_elements":"False", "keep_epa_values":"False"}}$$)::json AS result;

SELECT is(
    (SELECT result->>'status' FROM _replace_meter),
    'Accepted',
    'Replace of a FLOWMETER nodeParent returns status "Accepted"'
);

SELECT is(
    (SELECT graphconfig->'use'->0->>'nodeParent' FROM dma WHERE dma_id = (SELECT dma_id FROM _mz)),
    (SELECT result->'body'->'data'->>'featureId' FROM _replace_meter),
    'dma graphconfig nodeParent follows the new flowmeter'
);

-- presszone.head is filled from the header node by epa_automatic_man2graph_values.
-- Replace writes man_* directly, so it has to call gw_fct_man2inp_values itself.
UPDATE node SET top_elev = 10 WHERE node_id = 1083;
UPDATE man_valve SET pressure_exit = 5 WHERE node_id = 1083;
UPDATE presszone SET head = 1 WHERE presszone_id = (SELECT presszone_id FROM node WHERE node_id = 1083);

CREATE TEMP TABLE _replace_prv AS
SELECT gw_fct_setfeaturereplace($${"client":{"device":4, "lang":"", "infoType":1, "epsg":25831}, "form":{}, "feature":{"type":"node"},
    "data":{"filterFields":{}, "pageInfo":{}, "old_feature_id":"1083", "feature_type_new":"PR_REDUC_VALVE", "featurecat_id":"PRV-VALVE150-PN6/16",
    "workcat_id_end":"work1", "enddate":"2017-12-06", "keep_elements":"False", "keep_epa_values":"False"}}$$)::json AS result;

SELECT is(
    (SELECT result->>'status' FROM _replace_prv),
    'Accepted',
    'Replace of a PRV header returns status "Accepted"'
);

SELECT is(
    (SELECT head FROM presszone WHERE presszone_id = (
        SELECT presszone_id FROM node WHERE node_id = (
            SELECT (result->'body'->'data'->>'featureId')::int8 FROM _replace_prv))),
    15.00,
    'presszone.head is top_elev + pressure_exit of the new PRV'
);

UPDATE arc SET asset_id = 'ASSET-KEEP', sys_code = 'SYS-KEEP' WHERE arc_id = '2067';

CREATE TEMP TABLE _replace_keep_asset AS
SELECT gw_fct_setfeaturereplace($${"client":{"device":4, "lang":"", "infoType":1, "epsg":25831}, "form":{}, "feature":{"type":"arc"},
    "data":{"filterFields":{}, "pageInfo":{}, "old_feature_id":"2067", "feature_type_new":"PIPE", "featurecat_id":"FD150",
    "workcat_id_end":"work1", "enddate":"2017-12-06", "keep_elements":"False", "keep_epa_values":"False",
    "keep_asset_id":"True", "keep_sys_code":"False"}}$$)::json AS result;

SELECT is(
    (SELECT asset_id FROM arc WHERE arc_id = (
        SELECT (result->'body'->'data'->>'featureId')::int8 FROM _replace_keep_asset)),
    'ASSET-KEEP',
    'keep_asset_id true copies asset_id onto the new arc'
);

-- Link: the new one takes the place of the old one and the connec stays connected.
-- Link 480 belongs to connec 3103 and is listed in psector 1.
UPDATE link SET sys_code = 'SYS-LINK' WHERE link_id = 480;
INSERT INTO element_x_link (element_id, link_id) SELECT min(element_id), 480 FROM element;
CREATE TEMP TABLE _old_link AS SELECT * FROM link WHERE link_id = 480;
CREATE TEMP TABLE _old_connec AS SELECT arc_id, pjoint_id, pjoint_type, omzone_id, dma_id FROM connec WHERE connec_id = 3103;

CREATE TEMP TABLE _replace_link AS
SELECT gw_fct_setfeaturereplace($${"client":{"device":4, "lang":"", "infoType":1, "epsg":25831}, "form":{}, "feature":{"type":"link"},
    "data":{"filterFields":{}, "pageInfo":{}, "old_feature_id":"480", "feature_type_new":"PIPELINK", "featurecat_id":"PVC63-PN16",
    "workcat_id_end":"work1", "enddate":"2024-08-27", "keep_elements":"True", "keep_sys_code":"True"}}$$)::json AS result;

CREATE TEMP TABLE _new_link AS
SELECT * FROM link WHERE link_id = (SELECT (result->'body'->'data'->>'featureId')::int8 FROM _replace_link);

SELECT is(
    (SELECT result->>'status' FROM _replace_link),
    'Accepted',
    'Replace of a link returns status "Accepted"'
);

SELECT results_eq(
    'SELECT state::int, workcat_id_end::text, enddate FROM link WHERE link_id = 480',
    $$VALUES (0, 'work1'::text, '2024-08-27'::date)$$,
    'Old link is obsolete with its end workcat and date'
);

SELECT results_eq(
    'SELECT link_id <> 480, state::int, linkcat_id::text, workcat_id::text, builtdate, enddate, sys_code FROM _new_link',
    $$VALUES (true, 1, 'PVC63-PN16'::text, 'work1'::text, '2024-08-27'::date, NULL::date, 'SYS-LINK'::text)$$,
    'New link is operative with the new catalog, workcat and builtdate'
);

SELECT results_eq(
    'SELECT feature_id, feature_type, exit_id, exit_type, sector_id, dma_id, presszone_id, dqa_id, minsector_id, is_operative, the_geom::text FROM _new_link',
    'SELECT feature_id, feature_type, exit_id, exit_type, sector_id, dma_id, presszone_id, dqa_id, minsector_id, is_operative, the_geom::text FROM _old_link',
    'New link keeps the ends, mapzones and geometry of the old one'
);

SELECT results_eq(
    'SELECT arc_id, pjoint_id, pjoint_type, omzone_id, dma_id FROM connec WHERE connec_id = 3103',
    'SELECT arc_id, pjoint_id, pjoint_type, omzone_id, dma_id FROM _old_connec',
    'Connec stays connected after replacing its link'
);

SELECT is(
    (SELECT count(*)::int FROM man_pipelink WHERE link_id = (SELECT link_id FROM _new_link)),
    1,
    'New link has its row on the man table'
);

SELECT is(
    (SELECT count(*)::int FROM element_x_link WHERE link_id = (SELECT link_id FROM _new_link)),
    1,
    'keep_elements true moves the elements to the new link'
);

SELECT is(
    (SELECT link_id FROM plan_psector_x_connec WHERE connec_id = 3103 AND psector_id = 1 AND state = 0),
    (SELECT link_id FROM _new_link),
    'Psector points to the new link'
);

SELECT isnt(
    (gw_fct_setfeaturereplace($${"client":{"device":4, "lang":"", "infoType":1, "epsg":25831}, "form":{}, "feature":{"type":"link"},
    "data":{"filterFields":{}, "pageInfo":{}, "old_feature_id":"480", "feature_type_new":"PIPELINK", "featurecat_id":"PVC63-PN16",
    "workcat_id_end":"work1", "enddate":"2024-08-27", "keep_elements":"False"}}$$)::json)->>'status',
    'Accepted',
    'An obsolete link cannot be replaced'
);

SELECT isnt(
    (gw_fct_setfeaturereplace($${"client":{"device":4, "lang":"", "infoType":1, "epsg":25831}, "form":{}, "feature":{"type":"link"},
    "data":{"filterFields":{}, "pageInfo":{}, "old_feature_id":"1", "feature_type_new":"PIPELINK", "featurecat_id":"VIRTUAL",
    "workcat_id_end":"work1", "enddate":"2024-08-27", "keep_elements":"False"}}$$)::json)->>'status',
    'Accepted',
    'A catalog of another link type is rejected'
);

-- Finish the test
SELECT finish();

ROLLBACK;
