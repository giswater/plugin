/*
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
*/


SET search_path = SCHEMA_NAME, public, pg_catalog;

-- Reviews joined to the feature. ve_* keeps rows outside the exploitation selector out of the list.
CREATE OR REPLACE VIEW v_ui_feature_edit_request AS
SELECT r.id, r.table_name, r.table_id,
	COALESCE(n.code, a.code, c.code, l.code) AS feature_code,
	COALESCE(n.node_type, a.arc_type, c.connec_type, l.link_type) AS feature_type,
	COALESCE(n.expl_id, a.expl_id, c.expl_id, l.expl_id) AS expl_id,
	r.field_user, r.field_date, r.field_annotation, r.field_changes, r.review_changes,
	r.review_user, r.review_date, r.review_annotation,
	r.status, et.idval AS status_name
FROM feature_edit_request r
LEFT JOIN ve_node n ON r.table_name = 'node' AND n.node_id = r.table_id
LEFT JOIN ve_arc a ON r.table_name = 'arc' AND a.arc_id = r.table_id
LEFT JOIN ve_connec c ON r.table_name = 'connec' AND c.connec_id = r.table_id
LEFT JOIN ve_link l ON r.table_name = 'link' AND l.link_id = r.table_id
LEFT JOIN edit_typevalue et ON et.typevalue = 'review_status' AND et.id = r.status::text;

-- Connect to network: closest node / picked node, same controls UD already has.
INSERT INTO config_typevalue (typevalue, id, idval, camelstyle, addparam)
VALUES('layout_name_typevalue', 'lyt_node_selection', 'lyt_node_selection', 'lytNodeSelection', '{"lytOrientation": "horizontal"}'::json)
ON CONFLICT (typevalue, id) DO NOTHING;

INSERT INTO config_form_fields (formname, formtype, tabname, columnname, layoutname, layoutorder, "datatype", widgettype, "label", tooltip, placeholder, ismandatory, isparent, iseditable, isautoupdate, isfilter, dv_querytext, dv_orderby_id, dv_isnullvalue, dv_parent_id, dv_querytext_filterc, stylesheet, widgetcontrols, widgetfunction, linkedobject, hidden, web_layoutorder)
VALUES
('generic', 'link_to_connec', 'tab_none', 'force_node', 'lyt_link_configuration', 4, 'boolean', 'check', 'Force node:', 'Search closest node ignoring arcs (applies max distance)', NULL, false, false, true, false, false, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, false, 0),
('generic', 'link_to_connec', 'tab_none', 'node_id', 'lyt_node_selection', 1, 'text', 'text', 'Connect to node:', 'Node Id', NULL, false, NULL, false, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, false, 0),
('generic', 'link_to_connec', 'tab_none', 'btn_set_to_node', 'lyt_node_selection', 2, NULL, 'button', NULL, 'Set to node', NULL, false, false, true, false, false, NULL, NULL, NULL, NULL, NULL, '{
  "icon": "137"
}'::json, NULL, NULL, NULL, false, 0)
ON CONFLICT (formname, formtype, columnname, tabname) DO NOTHING;

-- state_id = COALESCE(pp.state, feature.state) is opaque to eqsel (default 0.005).
-- Keep the feature state column bare so the planner uses its statistics. Same rows. (#1008)

CREATE OR REPLACE VIEW vf_link AS
SELECT
  l.link_id,
  pp.state AS p_state
FROM
  link l
  LEFT JOIN LATERAL (
    SELECT
      x.connec_id,
      x.psector_id
    FROM
      (
        SELECT
          1
        WHERE
          (
            EXISTS (
              SELECT
                1
              FROM
                selector_psector sp
              WHERE
                sp.cur_user = CURRENT_USER
            )
          )
      ) gate
      CROSS JOIN LATERAL (
        SELECT
          pp1.connec_id,
          pp1.psector_id
        FROM
          plan_psector_x_connec pp1
        WHERE
          pp1.connec_id = l.feature_id
          AND (
            pp1.psector_id IN (
              SELECT
                sp.psector_id
              FROM
                selector_psector sp
              WHERE
                sp.cur_user = CURRENT_USER
            )
          )
        ORDER BY
          pp1.psector_id DESC
        LIMIT
          1
      ) x
  ) last_ps ON TRUE
  LEFT JOIN LATERAL (
    SELECT
      x.state
    FROM
      (
        SELECT
          1
        WHERE
          last_ps.psector_id IS NOT NULL
      ) gate
      CROSS JOIN LATERAL (
        SELECT
          pp2.state
        FROM
          plan_psector_x_connec pp2
        WHERE
          pp2.link_id = l.link_id
          AND pp2.psector_id = last_ps.psector_id
        LIMIT
          1
      ) x
  ) pp ON TRUE
WHERE
  (
    (
      pp.state IS NULL
      AND EXISTS (
        SELECT
          1
        FROM
          selector_state ss
        WHERE
          ss.cur_user = CURRENT_USER
          AND ss.state_id = l.state
      )
    )
    OR (
      pp.state IS NOT NULL
      AND EXISTS (
        SELECT
          1
        FROM
          selector_state ss
        WHERE
          ss.cur_user = CURRENT_USER
          AND ss.state_id = pp.state
      )
    )
  )
  AND (
    (
      l.sector_id IN (
        SELECT
          ssec.sector_id
        FROM
          selector_sector ssec
        WHERE
          ssec.cur_user = CURRENT_USER
      )
    )
    OR pp.state IS NOT NULL
  )
  AND (
    l.muni_id IN (
      SELECT
        sm.muni_id
      FROM
        selector_municipality sm
      WHERE
        sm.cur_user = CURRENT_USER
    )
  )
  AND (
    EXISTS (
      SELECT
        1
      FROM
        selector_expl se
      WHERE
        se.cur_user = CURRENT_USER
        AND (
          se.expl_id = l.expl_id
          OR (se.expl_id = ANY (l.expl_visibility))
        )
    )
  );

CREATE OR REPLACE VIEW vf_connec AS
SELECT
  c.connec_id,
  pp.state AS p_state,
  pp.arc_id AS p_arc_id,
  pp.exit_id AS p_pjoint_id,
  pp.exit_type AS p_pjoint_type
FROM
  connec c
  LEFT JOIN LATERAL (
    SELECT
      x.state,
      x.arc_id,
      x.exit_id,
      x.exit_type
    FROM
      (
        SELECT
          1
        WHERE
          (
            EXISTS (
              SELECT
                1
              FROM
                selector_psector sp
              WHERE
                sp.cur_user = CURRENT_USER
            )
          )
      ) gate
      CROSS JOIN LATERAL (
        SELECT
          pp_1.state,
          pp_1.arc_id,
          l.exit_id,
          l.exit_type
        FROM
          plan_psector_x_connec pp_1
          LEFT JOIN link l ON l.link_id = pp_1.link_id
          AND l.state = 2
        WHERE
          pp_1.connec_id = c.connec_id
          AND (
            pp_1.psector_id IN (
              SELECT
                sp.psector_id
              FROM
                selector_psector sp
              WHERE
                sp.cur_user = CURRENT_USER
            )
          )
        ORDER BY
          pp_1.psector_id DESC,
          pp_1.state DESC
        LIMIT
          1
      ) x
  ) pp ON TRUE
WHERE
  (
    (
      pp.state IS NULL
      AND EXISTS (
        SELECT
          1
        FROM
          selector_state ss
        WHERE
          ss.cur_user = CURRENT_USER
          AND ss.state_id = c.state
      )
    )
    OR (
      pp.state IS NOT NULL
      AND EXISTS (
        SELECT
          1
        FROM
          selector_state ss
        WHERE
          ss.cur_user = CURRENT_USER
          AND ss.state_id = pp.state
      )
    )
  )
  AND (
    (
      c.sector_id IN (
        SELECT
          ssec.sector_id
        FROM
          selector_sector ssec
        WHERE
          ssec.cur_user = CURRENT_USER
      )
    )
    OR pp.state IS NOT NULL
  )
  AND (
    c.muni_id IN (
      SELECT
        sm.muni_id
      FROM
        selector_municipality sm
      WHERE
        sm.cur_user = CURRENT_USER
    )
  )
  AND (
    EXISTS (
      SELECT
        1
      FROM
        selector_expl se
      WHERE
        se.cur_user = CURRENT_USER
        AND (
          se.expl_id = c.expl_id
          OR (se.expl_id = ANY (c.expl_visibility))
        )
    )
  );


-- ws EPA result_id to varchar(50), as in the common patch. onBlocked raise.
SELECT gw_fct_admin_widen_columns($${"data":{"onBlocked":"raise", "columns":[
	{"table":"rpt_energy_usage", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_hydraulic_status", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_arc_stats", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_node_stats", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_energy_usage", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_hydraulic_status", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_arc_stats", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_node_stats", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_inp_pattern_value", "column":"result_id", "dataType":"varchar(50)"}
]}}$$);

-- ws catalog keys stored narrower than the catalog they reference. onBlocked skip.
SELECT gw_fct_admin_widen_columns($${"data":{"onBlocked":"skip", "columns":[
	{"table":"cat_connec", "column":"connec_type", "dataType":"varchar(30)"}
]}}$$);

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
