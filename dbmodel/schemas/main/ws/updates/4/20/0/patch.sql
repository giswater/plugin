/*
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
*/


SET search_path = SCHEMA_NAME, public, pg_catalog;

-- Valves keep to_arc under Closed and Broken. Other node forms put it first in column 2.
DO $$
DECLARE
  rec record;
  v_anchor integer;
BEGIN
  FOR rec IN
    SELECT f.formname, f.layoutname, f.layoutorder,
           c.layoutorder AS closed_order,
           b.layoutorder AS broken_order
    FROM config_form_fields f
    LEFT JOIN config_form_fields c
      ON c.formname = f.formname AND c.formtype = f.formtype AND c.tabname = f.tabname
     AND c.columnname = 'closed' AND c.layoutname = 'lyt_data_2'
    LEFT JOIN config_form_fields b
      ON b.formname = f.formname AND b.formtype = f.formtype AND b.tabname = f.tabname
     AND b.columnname = 'broken' AND b.layoutname = 'lyt_data_2'
    WHERE f.formtype = 'form_feature'
      AND f.tabname = 'tab_data'
      AND f.columnname = 'to_arc'
      AND f.formname LIKE 've_node_%'
  LOOP
    IF rec.closed_order IS NOT NULL AND rec.broken_order IS NOT NULL THEN
      v_anchor := GREATEST(rec.closed_order, rec.broken_order);
      IF rec.layoutname = 'lyt_data_2' AND rec.layoutorder < v_anchor THEN
        UPDATE config_form_fields
           SET layoutorder = layoutorder - 1
         WHERE formname = rec.formname
           AND formtype = 'form_feature'
           AND tabname = 'tab_data'
           AND layoutname = 'lyt_data_2'
           AND columnname <> 'to_arc'
           AND layoutorder > rec.layoutorder
           AND layoutorder <= v_anchor;

        UPDATE config_form_fields
           SET layoutorder = v_anchor
         WHERE formname = rec.formname
           AND formtype = 'form_feature'
           AND tabname = 'tab_data'
           AND columnname = 'to_arc';
      END IF;
      CONTINUE;
    END IF;

    IF rec.layoutname = 'lyt_data_2' AND rec.layoutorder = 1 THEN
      CONTINUE;
    END IF;

    IF rec.layoutname = 'lyt_data_2' THEN
      UPDATE config_form_fields
         SET layoutorder = layoutorder + 1
       WHERE formname = rec.formname
         AND formtype = 'form_feature'
         AND tabname = 'tab_data'
         AND layoutname = 'lyt_data_2'
         AND columnname <> 'to_arc'
         AND layoutorder < rec.layoutorder;
    ELSE
      UPDATE config_form_fields
         SET layoutorder = layoutorder + 1
       WHERE formname = rec.formname
         AND formtype = 'form_feature'
         AND tabname = 'tab_data'
         AND layoutname = 'lyt_data_2'
         AND layoutorder IS NOT NULL;

      UPDATE config_form_fields
         SET layoutorder = layoutorder - 1
       WHERE formname = rec.formname
         AND formtype = 'form_feature'
         AND tabname = 'tab_data'
         AND layoutname = rec.layoutname
         AND columnname <> 'to_arc'
         AND layoutorder > rec.layoutorder;
    END IF;

    UPDATE config_form_fields
       SET layoutname = 'lyt_data_2',
           layoutorder = 1
     WHERE formname = rec.formname
       AND formtype = 'form_feature'
       AND tabname = 'tab_data'
       AND columnname = 'to_arc';
  END LOOP;
END $$;
