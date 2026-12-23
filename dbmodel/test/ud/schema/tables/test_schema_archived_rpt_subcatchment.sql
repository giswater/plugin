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
SELECT has_table('archived_rpt_subcatchment'::name, 'Table archived_rpt_subcatchment should exist');

-- Check columns
SELECT columns_are(
    'archived_rpt_subcatchment',
    ARRAY[
        'id', 'result_id', 'subc_id', 'resultdate', 'resulttime', 'precip',
        'losses', 'runoff'
    ],
    'Table archived_rpt_subcatchment should have the correct columns'
);

-- Check column types
SELECT col_type_is('archived_rpt_subcatchment', 'id', 'int8', 'Column id should be int8');
SELECT col_type_is('archived_rpt_subcatchment', 'result_id', 'varchar(50)', 'Column result_id should be varchar(50)');
SELECT col_type_is('archived_rpt_subcatchment', 'subc_id', 'varchar(16)', 'Column subc_id should be varchar(16)');
SELECT col_type_is('archived_rpt_subcatchment', 'resultdate', 'varchar(16)', 'Column resultdate should be varchar(16)');
SELECT col_type_is('archived_rpt_subcatchment', 'resulttime', 'varchar(12)', 'Column resulttime should be varchar(12)');
SELECT col_type_is('archived_rpt_subcatchment', 'precip', 'float8', 'Column precip should be float8');
SELECT col_type_is('archived_rpt_subcatchment', 'losses', 'float8', 'Column losses should be float8');
SELECT col_type_is('archived_rpt_subcatchment', 'runoff', 'float8', 'Column runoff should be float8');

-- Finish
SELECT * FROM finish();

ROLLBACK;
