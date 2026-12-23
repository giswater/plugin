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

SELECT plan(1);

-- A foreign key column narrower than the key it references rejects valid parent values.
-- sys_feature_type holds fixed values (NODE, ARC, ...) and _-prefixed columns are deprecated.
-- ext_streetaxis and ext_hydrometer are replaced by utils and cibs views on integration: widen them with the addon.
SELECT is_empty(
    $$
    SELECT format('%s.%s %s -> %s.%s %s',
        c.conrelid::regclass, a.attname, format_type(a.atttypid, a.atttypmod),
        c.confrelid::regclass, af.attname, format_type(af.atttypid, af.atttypmod))
    FROM pg_constraint c
    CROSS JOIN LATERAL unnest(c.conkey, c.confkey) AS k(src, dst)
    JOIN pg_attribute a ON a.attrelid = c.conrelid AND a.attnum = k.src
    JOIN pg_attribute af ON af.attrelid = c.confrelid AND af.attnum = k.dst
    WHERE c.contype = 'f'
        AND c.connamespace = 'SCHEMA_NAME'::regnamespace
        AND c.confrelid <> 'sys_feature_type'::regclass
        AND a.attname NOT LIKE '\_%'
        AND (c.conrelid::regclass::text, a.attname) NOT IN (('ext_streetaxis', 'type'), ('ext_hydrometer', 'state_id'))
        AND (
            (a.atttypid = 'varchar'::regtype AND a.atttypmod <> -1
                AND af.atttypid IN ('varchar'::regtype, 'text'::regtype)
                AND (af.atttypmod = -1 OR a.atttypmod < af.atttypmod))
            OR (a.atttypid = 'int2'::regtype AND af.atttypid IN ('int4'::regtype, 'int8'::regtype))
            OR (a.atttypid = 'int4'::regtype AND af.atttypid = 'int8'::regtype)
        )
    $$,
    'No foreign key column is narrower than the key it references'
);

SELECT * FROM finish();

ROLLBACK;
