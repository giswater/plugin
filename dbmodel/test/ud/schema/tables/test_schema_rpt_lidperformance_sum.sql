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

-- Check table
SELECT has_table('rpt_lidperformance_sum'::name, 'Table rpt_lidperformance_sum should exist');

-- Check columns
SELECT columns_are(
    'rpt_lidperformance_sum',
    ARRAY[
        'id', 'result_id', 'subc_id', 'lidco_id', 'tot_inflow', 'evap_loss',
        'infil_loss', 'surf_outf', 'drain_outf', 'init_stor', 'final_stor', 'per_error'
    ],
    'Table rpt_lidperformance_sum should have the correct columns'
);

-- Check column types
SELECT col_type_is('rpt_lidperformance_sum', 'id', 'int4', 'Column id should be int4');
SELECT col_type_is('rpt_lidperformance_sum', 'result_id', 'varchar(50)', 'Column result_id should be varchar(50)');
SELECT col_type_is('rpt_lidperformance_sum', 'subc_id', 'varchar(16)', 'Column subc_id should be varchar(16)');
SELECT col_type_is('rpt_lidperformance_sum', 'lidco_id', 'varchar(16)', 'Column lidco_id should be varchar(16)');
SELECT col_type_is('rpt_lidperformance_sum', 'tot_inflow', 'numeric(12,4)', 'Column tot_inflow should be numeric(12,4)');
SELECT col_type_is('rpt_lidperformance_sum', 'evap_loss', 'numeric(12,4)', 'Column evap_loss should be numeric(12,4)');
SELECT col_type_is('rpt_lidperformance_sum', 'infil_loss', 'numeric(12,4)', 'Column infil_loss should be numeric(12,4)');
SELECT col_type_is('rpt_lidperformance_sum', 'surf_outf', 'numeric(12,4)', 'Column surf_outf should be numeric(12,4)');
SELECT col_type_is('rpt_lidperformance_sum', 'drain_outf', 'numeric(12,4)', 'Column drain_outf should be numeric(12,4)');
SELECT col_type_is('rpt_lidperformance_sum', 'init_stor', 'numeric(12,4)', 'Column init_stor should be numeric(12,4)');
SELECT col_type_is('rpt_lidperformance_sum', 'final_stor', 'numeric(12,4)', 'Column final_stor should be numeric(12,4)');
SELECT col_type_is('rpt_lidperformance_sum', 'per_error', 'numeric(12,4)', 'Column per_error should be numeric(12,4)');

-- Check foreign keys
SELECT has_fk('rpt_lidperformance_sum', 'Table rpt_lidperformance_sum should have foreign keys');

SELECT fk_ok('rpt_lidperformance_sum', 'result_id', 'rpt_cat_result', 'result_id', 'FK result_id → rpt_cat_result.result_id');

-- Finish
SELECT * FROM finish();

ROLLBACK;
