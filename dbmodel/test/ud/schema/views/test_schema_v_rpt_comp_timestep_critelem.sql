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

-- Check view v_rpt_comp_timestep_critelem
SELECT has_view('v_rpt_comp_timestep_critelem'::name, 'View v_rpt_comp_timestep_critelem should exist');

-- Check view columns
SELECT columns_are(
    'v_rpt_comp_timestep_critelem',
    ARRAY[
        'id', 'result_id', 'text'
    ],
    'View v_rpt_comp_timestep_critelem should have the correct columns'
);

-- Check column types
SELECT col_type_is('v_rpt_comp_timestep_critelem', 'id', 'int4', 'Column id should be int4');
SELECT col_type_is('v_rpt_comp_timestep_critelem', 'result_id', 'varchar(50)', 'Column result_id should be varchar(50)');
SELECT col_type_is('v_rpt_comp_timestep_critelem', 'text', 'varchar(255)', 'Column text should be varchar(255)');

SELECT * FROM finish();

ROLLBACK;
