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

-- Plan for 2 tests
SELECT plan(2);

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

UPDATE arc SET sys_code = 'SYS-UD-FUS' WHERE arc_id IN (
    SELECT arc_id FROM ve_arc WHERE node_1 = 82 OR node_2 = 82
);

CREATE TEMP TABLE _fusion_result AS
SELECT gw_fct_setarcfusion($${"client":{"device":4, "lang":"es_ES", "infoType":1, "epsg":25831}, "form":{},
    "feature":{"id":["82"]}, "data":{"filterFields":{}, "pageInfo":{}, "enddate":"2024-08-22",
    "workcatId":"work1", "action_mode": 0, "sys_code": null}}$$)::json AS result;

SELECT is (
    (SELECT result->>'status' FROM _fusion_result),
    'Accepted',
    'Check if gw_fct_setarcfusion returns status "Accepted"'
);

SELECT is(
    (SELECT sys_code FROM arc WHERE arc_id::text = (
        SELECT arc_id::text FROM audit_arc_traceability WHERE type = 'ARC FUSION' AND node_id::text = '82' ORDER BY tstamp DESC LIMIT 1)),
    NULL,
    'Fusion with sys_code null leaves the new arc without sys_code'
);

-- Finish the test
SELECT finish();

ROLLBACK;
