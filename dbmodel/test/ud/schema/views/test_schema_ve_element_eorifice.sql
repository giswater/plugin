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

SELECT * FROM no_plan();

-- Check view ve_element_eorifice
SELECT has_view('ve_element_eorifice'::name, 'View ve_element_eorifice should exist');

-- Check view columns
SELECT columns_are(
    've_element_eorifice',
    ARRAY[
        'element_id', 'code', 'sys_code', 'top_elev', 'element_type', 'elementcat_id',
        'num_elements', 'epa_type', 'state', 'state_type', 'expl_id', 'muni_id',
        'sector_id', 'omzone_id', 'function_type', 'category_type', 'location_type', 'observ',
        'comment', 'link', 'workcat_id', 'workcat_id_end', 'builtdate', 'enddate',
        'ownercat_id', 'brand_id', 'model_id', 'serial_number', 'asset_id', 'verified',
        'datasource', 'label_x', 'label_y', 'label_rotation', 'rotation', 'inventory',
        'publish', 'trace_featuregeom', 'lock_level', 'expl_visibility', 'created_at', 'created_by',
        'updated_at', 'updated_by', 'the_geom', 'uuid', 'sector_visibility', 'muni_visibility',
        'node_id', 'to_arc', 'flwreg_length', 'dataquality', 'dataquality_obs',
        'p_state', 'is_operative'
    ],
    'View ve_element_eorifice should have the correct columns'
);

-- Check column types
SELECT col_type_is('ve_element_eorifice', 'element_id', 'int4', 'Column element_id should be int4');
SELECT col_type_is('ve_element_eorifice', 'code', 'text', 'Column code should be text');
SELECT col_type_is('ve_element_eorifice', 'sys_code', 'text', 'Column sys_code should be text');
SELECT col_type_is('ve_element_eorifice', 'top_elev', 'numeric(12,3)', 'Column top_elev should be numeric(12,3)');
SELECT col_type_is('ve_element_eorifice', 'element_type', 'varchar(30)', 'Column element_type should be varchar(30)');
SELECT col_type_is('ve_element_eorifice', 'elementcat_id', 'varchar(30)', 'Column elementcat_id should be varchar(30)');
SELECT col_type_is('ve_element_eorifice', 'num_elements', 'int4', 'Column num_elements should be int4');
SELECT col_type_is('ve_element_eorifice', 'epa_type', 'varchar(16)', 'Column epa_type should be varchar(16)');
SELECT col_type_is('ve_element_eorifice', 'state', 'int2', 'Column state should be int2');
SELECT col_type_is('ve_element_eorifice', 'state_type', 'int2', 'Column state_type should be int2');
SELECT col_type_is('ve_element_eorifice', 'expl_id', 'int4', 'Column expl_id should be int4');
SELECT col_type_is('ve_element_eorifice', 'muni_id', 'int4', 'Column muni_id should be int4');
SELECT col_type_is('ve_element_eorifice', 'sector_id', 'int4', 'Column sector_id should be int4');
SELECT col_type_is('ve_element_eorifice', 'omzone_id', 'int4', 'Column omzone_id should be int4');
SELECT col_type_is('ve_element_eorifice', 'function_type', 'varchar(50)', 'Column function_type should be varchar(50)');
SELECT col_type_is('ve_element_eorifice', 'category_type', 'varchar(50)', 'Column category_type should be varchar(50)');
SELECT col_type_is('ve_element_eorifice', 'location_type', 'varchar(50)', 'Column location_type should be varchar(50)');
SELECT col_type_is('ve_element_eorifice', 'observ', 'varchar(254)', 'Column observ should be varchar(254)');
SELECT col_type_is('ve_element_eorifice', 'comment', 'varchar(254)', 'Column comment should be varchar(254)');
SELECT col_type_is('ve_element_eorifice', 'link', 'varchar(512)', 'Column link should be varchar(512)');
SELECT col_type_is('ve_element_eorifice', 'workcat_id', 'varchar(255)', 'Column workcat_id should be varchar(255)');
SELECT col_type_is('ve_element_eorifice', 'workcat_id_end', 'varchar(255)', 'Column workcat_id_end should be varchar(255)');
SELECT col_type_is('ve_element_eorifice', 'builtdate', 'date', 'Column builtdate should be date');
SELECT col_type_is('ve_element_eorifice', 'enddate', 'date', 'Column enddate should be date');
SELECT col_type_is('ve_element_eorifice', 'ownercat_id', 'varchar(30)', 'Column ownercat_id should be varchar(30)');
SELECT col_type_is('ve_element_eorifice', 'brand_id', 'varchar(50)', 'Column brand_id should be varchar(50)');
SELECT col_type_is('ve_element_eorifice', 'model_id', 'varchar(50)', 'Column model_id should be varchar(50)');
SELECT col_type_is('ve_element_eorifice', 'serial_number', 'varchar(30)', 'Column serial_number should be varchar(30)');
SELECT col_type_is('ve_element_eorifice', 'asset_id', 'varchar(50)', 'Column asset_id should be varchar(50)');
SELECT col_type_is('ve_element_eorifice', 'verified', 'int4', 'Column verified should be int4');
SELECT col_type_is('ve_element_eorifice', 'datasource', 'int4', 'Column datasource should be int4');
SELECT col_type_is('ve_element_eorifice', 'label_x', 'varchar(30)', 'Column label_x should be varchar(30)');
SELECT col_type_is('ve_element_eorifice', 'label_y', 'varchar(30)', 'Column label_y should be varchar(30)');
SELECT col_type_is('ve_element_eorifice', 'label_rotation', 'numeric(6,3)', 'Column label_rotation should be numeric(6,3)');
SELECT col_type_is('ve_element_eorifice', 'rotation', 'numeric(6,3)', 'Column rotation should be numeric(6,3)');
SELECT col_type_is('ve_element_eorifice', 'inventory', 'bool', 'Column inventory should be bool');
SELECT col_type_is('ve_element_eorifice', 'publish', 'bool', 'Column publish should be bool');
SELECT col_type_is('ve_element_eorifice', 'trace_featuregeom', 'bool', 'Column trace_featuregeom should be bool');
SELECT col_type_is('ve_element_eorifice', 'lock_level', 'int4', 'Column lock_level should be int4');
SELECT col_type_is('ve_element_eorifice', 'expl_visibility', 'int2[]', 'Column expl_visibility should be int2[]');
SELECT col_type_is('ve_element_eorifice', 'created_at', 'timestamp with time zone', 'Column created_at should be timestamp with time zone');
SELECT col_type_is('ve_element_eorifice', 'created_by', 'varchar(50)', 'Column created_by should be varchar(50)');
SELECT col_type_is('ve_element_eorifice', 'updated_at', 'timestamp with time zone', 'Column updated_at should be timestamp with time zone');
SELECT col_type_is('ve_element_eorifice', 'updated_by', 'varchar(50)', 'Column updated_by should be varchar(50)');
SELECT col_type_is('ve_element_eorifice', 'the_geom', 'geometry(point, SRID_VALUE)', 'Column the_geom should be geometry(point, SRID_VALUE)');
SELECT col_type_is('ve_element_eorifice', 'uuid', 'uuid', 'Column uuid should be uuid');
SELECT col_type_is('ve_element_eorifice', 'sector_visibility', 'int4[]', 'Column sector_visibility should be int4[]');
SELECT col_type_is('ve_element_eorifice', 'muni_visibility', 'int4[]', 'Column muni_visibility should be int4[]');
SELECT col_type_is('ve_element_eorifice', 'node_id', 'int4', 'Column node_id should be int4');
SELECT col_type_is('ve_element_eorifice', 'to_arc', 'int4', 'Column to_arc should be int4');
SELECT col_type_is('ve_element_eorifice', 'flwreg_length', 'numeric', 'Column flwreg_length should be numeric');
SELECT col_type_is('ve_element_eorifice', 'dataquality', 'int4', 'Column dataquality should be int4');
SELECT col_type_is('ve_element_eorifice', 'dataquality_obs', 'text[]', 'Column dataquality_obs should be text[]');
SELECT col_type_is('ve_element_eorifice', 'p_state', 'int2', 'Column p_state should be int2');
SELECT col_type_is('ve_element_eorifice', 'is_operative', 'bool', 'Column is_operative should be bool');

SELECT * FROM finish();

ROLLBACK;
