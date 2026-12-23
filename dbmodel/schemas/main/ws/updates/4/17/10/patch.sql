/*
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
*/

SET search_path = "SCHEMA_NAME", public, pg_catalog;

-- Upgrades reloaded gw_trg_edit_controls() with DROP ... CASCADE, which removed these triggers.
-- Without them lock_level and the protected mapzones (0 and -1) are not enforced.

DROP TRIGGER IF EXISTS gw_trg_edit_controls ON arc;
CREATE TRIGGER gw_trg_edit_controls BEFORE DELETE OR UPDATE ON arc FOR EACH ROW EXECUTE FUNCTION gw_trg_edit_controls('arc_id');

DROP TRIGGER IF EXISTS gw_trg_edit_controls ON connec;
CREATE TRIGGER gw_trg_edit_controls BEFORE DELETE OR UPDATE ON connec FOR EACH ROW EXECUTE FUNCTION gw_trg_edit_controls('connec_id');

DROP TRIGGER IF EXISTS gw_trg_edit_controls ON dqa;
CREATE TRIGGER gw_trg_edit_controls BEFORE DELETE OR UPDATE ON dqa FOR EACH ROW EXECUTE FUNCTION gw_trg_edit_controls('dqa_id');

DROP TRIGGER IF EXISTS gw_trg_edit_controls ON element;
CREATE TRIGGER gw_trg_edit_controls AFTER DELETE OR UPDATE ON element FOR EACH ROW EXECUTE FUNCTION gw_trg_edit_controls('element_id');

DROP TRIGGER IF EXISTS gw_trg_edit_controls ON exploitation;
CREATE TRIGGER gw_trg_edit_controls BEFORE DELETE OR UPDATE ON exploitation FOR EACH ROW EXECUTE FUNCTION gw_trg_edit_controls('expl_id');

DROP TRIGGER IF EXISTS gw_trg_edit_controls ON link;
CREATE TRIGGER gw_trg_edit_controls BEFORE DELETE OR UPDATE ON link FOR EACH ROW EXECUTE FUNCTION gw_trg_edit_controls('link_id');

DROP TRIGGER IF EXISTS gw_trg_edit_controls ON macrodma;
CREATE TRIGGER gw_trg_edit_controls BEFORE DELETE OR UPDATE ON macrodma FOR EACH ROW EXECUTE FUNCTION gw_trg_edit_controls('macrodma_id');

DROP TRIGGER IF EXISTS gw_trg_edit_controls ON macrodqa;
CREATE TRIGGER gw_trg_edit_controls BEFORE DELETE OR UPDATE ON macrodqa FOR EACH ROW EXECUTE FUNCTION gw_trg_edit_controls('macrodqa_id');

DROP TRIGGER IF EXISTS gw_trg_edit_controls ON macroexploitation;
CREATE TRIGGER gw_trg_edit_controls BEFORE DELETE OR UPDATE ON macroexploitation FOR EACH ROW EXECUTE FUNCTION gw_trg_edit_controls('macroexpl_id');

DROP TRIGGER IF EXISTS gw_trg_edit_controls ON macrosector;
CREATE TRIGGER gw_trg_edit_controls BEFORE DELETE OR UPDATE ON macrosector FOR EACH ROW EXECUTE FUNCTION gw_trg_edit_controls('macrosector_id');

DROP TRIGGER IF EXISTS gw_trg_edit_controls ON node;
CREATE TRIGGER gw_trg_edit_controls BEFORE DELETE OR UPDATE ON node FOR EACH ROW EXECUTE FUNCTION gw_trg_edit_controls('node_id');

DROP TRIGGER IF EXISTS gw_trg_edit_controls ON presszone;
CREATE TRIGGER gw_trg_edit_controls BEFORE DELETE OR UPDATE ON presszone FOR EACH ROW EXECUTE FUNCTION gw_trg_edit_controls('presszone_id');

DROP TRIGGER IF EXISTS gw_trg_edit_controls ON sector;
CREATE TRIGGER gw_trg_edit_controls BEFORE DELETE OR UPDATE ON sector FOR EACH ROW EXECUTE FUNCTION gw_trg_edit_controls('sector_id');

DROP TRIGGER IF EXISTS gw_trg_edit_controls ON supplyzone;
CREATE TRIGGER gw_trg_edit_controls BEFORE DELETE OR UPDATE ON supplyzone FOR EACH ROW EXECUTE FUNCTION gw_trg_edit_controls('supplyzone_id');
