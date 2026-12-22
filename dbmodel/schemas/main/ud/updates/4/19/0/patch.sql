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
	COALESCE(n.code, a.code, c.code, l.code, g.code) AS feature_code,
	COALESCE(n.node_type, a.arc_type, c.connec_type, l.link_type, g.gully_type) AS feature_type,
	COALESCE(n.expl_id, a.expl_id, c.expl_id, l.expl_id, g.expl_id) AS expl_id,
	r.field_user, r.field_date, r.field_annotation, r.field_changes, r.review_changes,
	r.review_user, r.review_date, r.review_annotation,
	r.status, et.idval AS status_name
FROM feature_edit_request r
LEFT JOIN ve_node n ON r.table_name = 'node' AND n.node_id = r.table_id
LEFT JOIN ve_arc a ON r.table_name = 'arc' AND a.arc_id = r.table_id
LEFT JOIN ve_connec c ON r.table_name = 'connec' AND c.connec_id = r.table_id
LEFT JOIN ve_link l ON r.table_name = 'link' AND l.link_id = r.table_id
LEFT JOIN ve_gully g ON r.table_name = 'gully' AND g.gully_id = r.table_id
LEFT JOIN edit_typevalue et ON et.typevalue = 'review_status' AND et.id = r.status::text;

-- state_id = COALESCE(pp.state, feature.state) is opaque to eqsel (default 0.005).
-- Keep the feature state column bare so the planner uses its statistics. Same rows. (#1008)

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

CREATE OR REPLACE VIEW vf_gully AS
SELECT
  g.gully_id,
  pp.state AS p_state,
  pp.arc_id AS p_arc_id,
  pp.exit_id AS p_pjoint_id,
  pp.exit_type AS p_pjoint_type
FROM
  gully g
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
          plan_psector_x_gully pp_1
          LEFT JOIN link l ON l.link_id = pp_1.link_id
          AND l.state = 2
        WHERE
          pp_1.gully_id = g.gully_id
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
          AND ss.state_id = g.state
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
      g.sector_id IN (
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
    g.muni_id IN (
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
          se.expl_id = g.expl_id
          OR (se.expl_id = ANY (g.expl_visibility))
        )
    )
  );

CREATE OR REPLACE VIEW vf_link AS
SELECT
  l.link_id,
  pp.state AS p_state
FROM
  link l
  LEFT JOIN LATERAL (
    SELECT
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
          p.psector_id
        FROM
          (
            SELECT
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
            UNION ALL
            SELECT
              pg1.psector_id
            FROM
              plan_psector_x_gully pg1
            WHERE
              pg1.gully_id = l.feature_id
              AND (
                pg1.psector_id IN (
                  SELECT
                    sp.psector_id
                  FROM
                    selector_psector sp
                  WHERE
                    sp.cur_user = CURRENT_USER
                )
              )
          ) p
        ORDER BY
          p.psector_id DESC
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
          p.state
        FROM
          (
            SELECT
              pp2.state
            FROM
              plan_psector_x_connec pp2
            WHERE
              pp2.link_id = l.link_id
              AND pp2.psector_id = last_ps.psector_id
            UNION ALL
            SELECT
              pg2.state
            FROM
              plan_psector_x_gully pg2
            WHERE
              pg2.link_id = l.link_id
              AND pg2.psector_id = last_ps.psector_id
          ) p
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


-- ud EPA result_id to varchar(50), as in the common patch. onBlocked raise.
SELECT gw_fct_admin_widen_columns($${"data":{"onBlocked":"raise", "columns":[
	{"table":"rpt_arcflow_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_arcpolload_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_arcpollutant_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_condsurcharge_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_continuity_errors", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_control_actions_taken", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_critical_elements", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_flowclass_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_flowrouting_cont", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_groundwater_cont", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_high_conterrors", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_high_flowinest_ind", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_inp_raingage", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_instability_index", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_lidperformance_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_nodedepth_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_nodeflooding_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_nodeinflow_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_nodesurcharge_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_outfallflow_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_outfallload_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_pumping_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_qualrouting_cont", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_rainfall_dep", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_runoff_qual", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_runoff_quant", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_storagevol_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_subcatchment", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_subcatchrunoff_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_subcatchwashoff_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_summary_arc", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_summary_crossection", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_summary_node", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_summary_raingage", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_summary_subcatchment", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_timestep_critelem", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_warning_summary", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_inp_raingage", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_subcatchment", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_subcatchrunoff_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_subcatchwashoff_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_lidperformance_sum", "column":"result_id", "dataType":"varchar(50)"}
]}}$$);

-- ud catalog keys stored narrower than the catalog they reference. onBlocked skip.
SELECT gw_fct_admin_widen_columns($${"data":{"onBlocked":"skip", "columns":[
	{"table":"cat_arc", "column":"shape", "dataType":"varchar(30)"},
	{"table":"cat_link", "column":"shape", "dataType":"varchar(30)"},
	{"table":"man_netgully", "column":"gullycat_id", "dataType":"varchar(30)"},
	{"table":"cat_gully", "column":"brand_id", "dataType":"varchar(50)"},
	{"table":"cat_gully", "column":"model_id", "dataType":"varchar(50)"}
]}}$$);

-- ud feature tables. Their ve_* views are the ones projects customise most. onBlocked skip.
SELECT gw_fct_admin_widen_columns($${"data":{"onBlocked":"skip", "columns":[
	{"table":"arc", "column":"arc_type", "dataType":"varchar(30)"},
	{"table":"arc", "column":"soilcat_id", "dataType":"varchar(30)"},
	{"table":"node", "column":"soilcat_id", "dataType":"varchar(30)"},
	{"table":"gully", "column":"soilcat_id", "dataType":"varchar(30)"}
]}}$$);
