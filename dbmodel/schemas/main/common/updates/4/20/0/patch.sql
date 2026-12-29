/*
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
*/


SET search_path = SCHEMA_NAME, public, pg_catalog;

-- Dscenario properties: a long log did not fit in a single-line text widget.
UPDATE config_form_fields
SET widgettype = 'textarea',
	widgetcontrols = (COALESCE(widgetcontrols::jsonb, '{}'::jsonb) || '{"setMultiline": true}'::jsonb)::json
WHERE formname IN ('ve_cat_dscenario', 'cat_dscenario')
	AND columnname = 'log'
	AND formtype = 'form_feature';
