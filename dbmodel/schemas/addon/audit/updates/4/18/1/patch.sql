/*
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
*/

SET search_path = audit, public, pg_catalog;

ALTER TABLE audit.error ADD COLUMN IF NOT EXISTS body jsonb NOT NULL DEFAULT '{}'::jsonb;

-- Column INSERT only, same as 4.18.0. body carries the session, the tool and the ids.
GRANT INSERT (body) ON audit.error TO role_basic;
