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

-- Plan for 3 tests
SELECT plan(3);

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

UPDATE arc SET sys_code = 'SYS-ARC1', asset_id = 'ASSET-ARC1'
WHERE arc_id = (SELECT arc_id FROM ve_arc WHERE node_1 = 113852 OR node_2 = 113852 ORDER BY arc_id LIMIT 1);
UPDATE arc SET sys_code = 'SYS-ARC2', asset_id = 'ASSET-ARC2'
WHERE arc_id = (SELECT arc_id FROM ve_arc WHERE node_1 = 113852 OR node_2 = 113852 ORDER BY arc_id OFFSET 1 LIMIT 1);

CREATE TEMP TABLE _fusion_result AS
SELECT gw_fct_setarcfusion($${"client":{"device":4, "lang":"es_ES", "infoType":1, "epsg":25831}, "form":{}, "feature":{"id":["113852"]}, "data":{"filterFields":{},
    "pageInfo":{}, "enddate":"2024-08-22", "workcatId":"work1", "action_mode": 0, "asset_id":"ASSET-ARC2", "sys_code":"SYS-ARC2"}}$$)::json AS result;

SELECT is (
    (SELECT result->>'status' FROM _fusion_result),
    'Accepted',
    'Check if gw_fct_setarcfusion returns status "Accepted"'
);

SELECT is(
    (SELECT sys_code FROM arc WHERE arc_id::text = (
        SELECT arc_id FROM audit_arc_traceability WHERE type = 'ARC FUSION' AND node_id = '113852' ORDER BY tstamp DESC LIMIT 1)),
    'SYS-ARC2',
    'Fusion keeps the chosen sys_code'
);

SELECT is(
    (SELECT asset_id FROM arc WHERE arc_id::text = (
        SELECT arc_id FROM audit_arc_traceability WHERE type = 'ARC FUSION' AND node_id = '113852' ORDER BY tstamp DESC LIMIT 1)),
    'ASSET-ARC2',
    'Fusion keeps the chosen asset_id'
);

-- Finish the test
SELECT finish();

ROLLBACK;
