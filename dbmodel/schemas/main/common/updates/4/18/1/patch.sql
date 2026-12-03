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
