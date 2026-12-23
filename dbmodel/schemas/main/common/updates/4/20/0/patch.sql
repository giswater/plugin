/*
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
*/


SET search_path = SCHEMA_NAME, public, pg_catalog;

-- A real (non-sample) project starts with an empty om_visit_cat, so the visit
-- dialog's category combo has nothing to select (giswater/plugin#1018). Seed one
-- default category only when the catalog has no active row yet, so projects that
-- already configured their own categories are left untouched.
--
-- id is fixed at 999999 (not the sequence default) and the sequence is left
-- untouched: the ws/ud sample profiles unconditionally INSERT their own demo
-- category with a hardcoded id=1, so taking id=1 here via nextval() collides
-- with that insert once a sample project is built on top of this patch.
INSERT INTO om_visit_cat (id, name, alias, active)
SELECT 999999, 'Visit', 'Visit', true
WHERE NOT EXISTS (
	SELECT 1 FROM om_visit_cat WHERE active IS TRUE
);
