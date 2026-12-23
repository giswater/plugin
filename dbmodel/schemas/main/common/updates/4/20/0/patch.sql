/*
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
*/


SET search_path = SCHEMA_NAME, public, pg_catalog;

-- The config dialog stores edit_connec_function_vdefault. Keep a value saved
-- under the old trigger name only when that user has no dialog value yet.
INSERT INTO config_param_user (parameter, value, cur_user)
SELECT 'edit_connec_function_vdefault', value, cur_user
FROM config_param_user
WHERE parameter = 'connec_function_vdefault'
ON CONFLICT (parameter, cur_user) DO NOTHING;

DELETE FROM config_param_user WHERE parameter = 'connec_function_vdefault';
