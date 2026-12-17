/*
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
*/


SET search_path = SCHEMA_NAME, public, pg_catalog;

UPDATE config_form_fields
SET widgettype = 'combo'
WHERE formname = 'generic'
    AND formtype = 'form_featuretype_change'
    AND columnname = 'featurecat_id'
    AND tabname = 'tab_none';

-- Catalog ids were typeaheads, so any typed cat_* id was saved.
UPDATE config_form_fields
SET widgettype = 'combo'
WHERE widgettype = 'typeahead'
  AND columnname IN ('nodecat_id', 'arccat_id', 'conneccat_id', 'gullycat_id', 'gullycat2_id', 'linkcat_id');

-- "AND cat_arc.arc_type IS NULL OR cat_arc.arc_type" -> "AND arc_type".
-- The combo query is: queryText || filter || '::text = parent'.
UPDATE config_form_fields
SET dv_querytext_filterc = regexp_replace(dv_querytext_filterc, '^.*\.', ' AND ')
WHERE columnname IN ('nodecat_id', 'arccat_id', 'conneccat_id', 'gullycat_id', 'gullycat2_id', 'linkcat_id')
  AND dv_querytext_filterc LIKE '%IS NULL OR%';

-- 4.18.0 already applied 4.17.9, so that patch's DROP does not run again.
ALTER TABLE sys_role DROP CONSTRAINT IF EXISTS sys_role_check CASCADE;
