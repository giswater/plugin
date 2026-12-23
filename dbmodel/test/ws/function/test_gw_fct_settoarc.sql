/*
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
*/
BEGIN;

SET client_min_messages TO WARNING;

SET search_path = "SCHEMA_NAME", public, pg_catalog;

SELECT plan(10);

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

UPDATE presszone
SET graphconfig = '{"use":[{"nodeParent":"1106", "toArc":[2095]}], "ignore":[], "forceClosed":[]}'::json
WHERE presszone_id = (SELECT presszone_id FROM presszone WHERE code = '4' AND presszone_id > 0);

SELECT gw_fct_settoarc(($${"client":{"device":4, "lang":"es_ES", "infoType":1, "epsg":25831}, "form":{},
"feature":{"featureType":"PR_REDUC_VALVE", "id":"1083"}, "data":{"filterFields":{}, "pageInfo":{},
"arcId":"2089", "dmaId": "$$ || (SELECT dma_id::text FROM dma WHERE code = '2' AND dma_id > 0) || $$", "presszoneId": "$$ || (SELECT presszone_id::text FROM presszone WHERE code = '4' AND presszone_id > 0) || $$", "sectorId": "$$ || (SELECT sector_id::text FROM sector WHERE code = '3' AND sector_id > 0) || $$", "dqaId": "$$ || (SELECT dqa_id::text FROM dqa WHERE code = '1' AND dqa_id > 0) || $$"}}$$)::json);

SELECT ok(
    NOT EXISTS (
        SELECT 1
        FROM presszone p
        CROSS JOIN json_array_elements((p.graphconfig->>'use')::json) elem
        WHERE p.presszone_id = (SELECT presszone_id FROM presszone WHERE code = '4' AND presszone_id > 0)
          AND (elem->>'nodeParent')::int4 = 1083
    ),
    'gw_fct_settoarc does not append nodeParent to presszone graphconfig when absent'
);

UPDATE presszone
SET graphconfig = '{"use":[{"nodeParent":"1083", "toArc":[2095]}], "ignore":[], "forceClosed":[]}'::json
WHERE presszone_id = (SELECT presszone_id FROM presszone WHERE code = '4' AND presszone_id > 0);

SELECT gw_fct_settoarc(($${"client":{"device":4, "lang":"es_ES", "infoType":1, "epsg":25831}, "form":{},
"feature":{"featureType":"PR_REDUC_VALVE", "id":"1083"}, "data":{"filterFields":{}, "pageInfo":{},
"arcId":"2089", "dmaId": "$$ || (SELECT dma_id::text FROM dma WHERE code = '2' AND dma_id > 0) || $$", "presszoneId": "$$ || (SELECT presszone_id::text FROM presszone WHERE code = '4' AND presszone_id > 0) || $$", "sectorId": "$$ || (SELECT sector_id::text FROM sector WHERE code = '3' AND sector_id > 0) || $$", "dqaId": "$$ || (SELECT dqa_id::text FROM dqa WHERE code = '1' AND dqa_id > 0) || $$"}}$$)::json);

SELECT is (
    (SELECT json_array_elements_text((elem->>'toArc')::json)
     FROM presszone p
     CROSS JOIN json_array_elements((p.graphconfig->>'use')::json) elem
     WHERE p.presszone_id = (SELECT presszone_id FROM presszone WHERE code = '4' AND presszone_id > 0)
       AND (elem->>'nodeParent')::int4 = 1083
     LIMIT 1),
    '2089',
    'gw_fct_settoarc updates toArc in presszone graphconfig when nodeParent already exists'
);

SELECT is(
    (gw_fct_settoarc(($${"client":{"device":4, "lang":"es_ES", "infoType":1, "epsg":25831}, "form":{},
    "feature":{"featureType":"PR_REDUC_VALVE", "id":"1083"}, "data":{"filterFields":{}, "pageInfo":{},
    "arcId":null, "dmaId": "$$ || (SELECT dma_id::text FROM dma WHERE code = '2' AND dma_id > 0) || $$", "presszoneId": "$$ || (SELECT presszone_id::text FROM presszone WHERE code = '4' AND presszone_id > 0) || $$", "sectorId": "$$ || (SELECT sector_id::text FROM sector WHERE code = '3' AND sector_id > 0) || $$", "dqaId": "$$ || (SELECT dqa_id::text FROM dqa WHERE code = '1' AND dqa_id > 0) || $$"}}$$)::json)->>'status'),
    'Accepted',
    'gw_fct_settoarc clear returns Accepted'
);

SELECT is(
    (SELECT to_arc FROM man_valve WHERE node_id = 1083),
    NULL,
    'gw_fct_settoarc clear sets man_valve.to_arc to NULL'
);

SELECT ok(
    NOT EXISTS (
        SELECT 1
        FROM presszone p
        CROSS JOIN json_array_elements((p.graphconfig->>'use')::json) elem
        CROSS JOIN json_array_elements_text((elem->>'toArc')::json) arc_id
        WHERE p.presszone_id = (SELECT presszone_id FROM presszone WHERE code = '4' AND presszone_id > 0)
          AND (elem->>'nodeParent')::int4 = 1083
          AND arc_id = '2089'
    ),
    'gw_fct_settoarc clear removes the arc from presszone graphconfig toArc'
);

UPDATE man_valve SET to_arc = 2089 WHERE node_id = 1083;

UPDATE presszone
SET graphconfig = '{"use":[{"nodeParent":"", "toArc":[]}], "ignore":[], "forceClosed":[]}'::json
WHERE presszone_id = (SELECT presszone_id FROM presszone WHERE code = '4' AND presszone_id > 0);

SELECT is(
    (gw_fct_settoarc(($${"client":{"device":4, "lang":"es_ES", "infoType":1, "epsg":25831}, "form":{},
    "feature":{"featureType":"PR_REDUC_VALVE", "id":"1083"}, "data":{"filterFields":{}, "pageInfo":{},
    "arcId":null, "dmaId": "$$ || (SELECT dma_id::text FROM dma WHERE code = '2' AND dma_id > 0) || $$", "presszoneId": "$$ || (SELECT presszone_id::text FROM presszone WHERE code = '4' AND presszone_id > 0) || $$", "sectorId": "$$ || (SELECT sector_id::text FROM sector WHERE code = '3' AND sector_id > 0) || $$", "dqaId": "$$ || (SELECT dqa_id::text FROM dqa WHERE code = '1' AND dqa_id > 0) || $$"}}$$)::json)->>'status'),
    'Accepted',
    'gw_fct_settoarc clear succeeds when presszone graphconfig is the default empty nodeParent'
);

SELECT is(
    (SELECT to_arc FROM man_valve WHERE node_id = 1083),
    NULL,
    'gw_fct_settoarc clear with default graphconfig still sets man_valve.to_arc to NULL'
);

SELECT is(
    (gw_fct_settoarc(($${"client":{"device":4, "lang":"es_ES", "infoType":1, "epsg":25831}, "form":{},
    "feature":{"featureType":"PR_REDUC_VALVE", "id":"1083"}, "data":{"filterFields":{}, "pageInfo":{},
    "arcId":"2089", "dmaId": "$$ || (SELECT dma_id::text FROM dma WHERE code = '2' AND dma_id > 0) || $$", "presszoneId": "$$ || (SELECT presszone_id::text FROM presszone WHERE code = '4' AND presszone_id > 0) || $$", "sectorId": "$$ || (SELECT sector_id::text FROM sector WHERE code = '3' AND sector_id > 0) || $$", "dqaId": "$$ || (SELECT dqa_id::text FROM dqa WHERE code = '1' AND dqa_id > 0) || $$"}}$$)::json)->>'status'),
    'Accepted',
    'gw_fct_settoarc set succeeds after clear rewrote the default graphconfig'
);

SELECT is(
    (SELECT to_arc FROM man_valve WHERE node_id = 1083),
    2089,
    'gw_fct_settoarc set after default graphconfig clear stores man_valve.to_arc'
);

UPDATE presszone
SET graphconfig = '{"use":[{"nodeParent":"", "toArc":[]}, {"nodeParent":"1083", "toArc":[2095]}], "ignore":[], "forceClosed":[]}'::json
WHERE presszone_id = (SELECT presszone_id FROM presszone WHERE code = '4' AND presszone_id > 0);

SELECT gw_fct_settoarc(($${"client":{"device":4, "lang":"es_ES", "infoType":1, "epsg":25831}, "form":{},
"feature":{"featureType":"PR_REDUC_VALVE", "id":"1083"}, "data":{"filterFields":{}, "pageInfo":{},
"arcId":"2089", "dmaId": "$$ || (SELECT dma_id::text FROM dma WHERE code = '2' AND dma_id > 0) || $$", "presszoneId": "$$ || (SELECT presszone_id::text FROM presszone WHERE code = '4' AND presszone_id > 0) || $$", "sectorId": "$$ || (SELECT sector_id::text FROM sector WHERE code = '3' AND sector_id > 0) || $$", "dqaId": "$$ || (SELECT dqa_id::text FROM dqa WHERE code = '1' AND dqa_id > 0) || $$"}}$$)::json);

SELECT is (
    (SELECT json_array_elements_text((elem->>'toArc')::json)
     FROM presszone p
     CROSS JOIN json_array_elements((p.graphconfig->>'use')::json) elem
     WHERE p.presszone_id = (SELECT presszone_id FROM presszone WHERE code = '4' AND presszone_id > 0)
       AND elem->>'nodeParent' = '1083'
     LIMIT 1),
    '2089',
    'gw_fct_settoarc updates toArc when graphconfig also has an empty nodeParent'
);

SELECT finish();

ROLLBACK;
