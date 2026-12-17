/*
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
*/


SET search_path = SCHEMA_NAME, public, pg_catalog;

INSERT INTO config_info_layer (layer_id, is_parent, is_editable, formtemplate, headertext, orderby, tableparentepa_id, addparam)
SELECT 've_man_genelem', is_parent, is_editable, formtemplate, 'Element', orderby, tableparentepa_id, addparam
FROM config_info_layer
WHERE layer_id = 've_man_frelem'
ON CONFLICT (layer_id) DO NOTHING;

INSERT INTO config_info_layer (layer_id, is_parent, is_editable, formtemplate, headertext, orderby)
SELECT 've_man_genelem', false, true, 'info_feature', 'Element', 4
WHERE NOT EXISTS (SELECT 1 FROM config_info_layer WHERE layer_id = 've_man_genelem');

-- state_id = COALESCE(pp.state, feature.state) is opaque to eqsel (default 0.005).
-- Keep the feature state column bare so the planner uses its statistics. Same rows. (#1008)

CREATE OR REPLACE VIEW vf_node AS
SELECT
  n.node_id,
  pp.state AS p_state
FROM
  node n
  LEFT JOIN LATERAL (
    SELECT
      x.state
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
          pp_1.state
        FROM
          plan_psector_x_node pp_1
        WHERE
          pp_1.node_id = n.node_id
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
          pp_1.psector_id DESC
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
          AND ss.state_id = n.state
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
      n.sector_id IN (
        SELECT
          ssec.sector_id
        FROM
          selector_sector ssec
        WHERE
          ssec.cur_user = CURRENT_USER
      )
    )
    OR (
      EXISTS (
        SELECT
          1
        FROM
          node_x_sector_visibility sv
          JOIN selector_sector ssec ON ssec.sector_id = sv.sector_id
          AND ssec.cur_user = CURRENT_USER
        WHERE
          sv.node_id = n.node_id
      )
    )
    OR pp.state IS NOT NULL
  )
  AND (
    (
      n.muni_id IN (
        SELECT
          sm.muni_id
        FROM
          selector_municipality sm
        WHERE
          sm.cur_user = CURRENT_USER
      )
    )
    OR (
      EXISTS (
        SELECT
          1
        FROM
          node_x_municipality_visibility mv
          JOIN selector_municipality sm ON sm.muni_id = mv.muni_id
          AND sm.cur_user = CURRENT_USER
        WHERE
          mv.node_id = n.node_id
      )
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
          se.expl_id = n.expl_id
          OR (se.expl_id = ANY (n.expl_visibility))
        )
    )
  );

CREATE OR REPLACE VIEW vf_arc AS
SELECT
  a.arc_id,
  pp.state AS p_state
FROM
  arc a
  LEFT JOIN LATERAL (
    SELECT
      x.state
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
          pp_1.state
        FROM
          plan_psector_x_arc pp_1
        WHERE
          pp_1.arc_id = a.arc_id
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
          pp_1.psector_id DESC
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
          AND ss.state_id = a.state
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
      a.sector_id IN (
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
    a.muni_id IN (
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
          se.expl_id = a.expl_id
          OR (se.expl_id = ANY (a.expl_visibility))
        )
    )
  );

CREATE OR REPLACE VIEW vf_element AS
SELECT
  e.element_id,
  pp.state AS p_state
FROM
  element e
  LEFT JOIN man_frelem mf ON e.element_id = mf.element_id
  LEFT JOIN LATERAL (
    SELECT
      pp_1.state
    FROM
      plan_psector_x_node pp_1
    WHERE
      pp_1.node_id = mf.node_id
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
      pp_1.psector_id DESC
    LIMIT
      1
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
          AND ss.state_id = e.state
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
      e.sector_id IN (
        SELECT
          ssec.sector_id
        FROM
          selector_sector ssec
        WHERE
          ssec.cur_user = CURRENT_USER
      )
    )
    OR (
      EXISTS (
        SELECT
          1
        FROM
          element_x_sector_visibility sv
          JOIN selector_sector ssec ON ssec.sector_id = sv.sector_id
          AND ssec.cur_user = CURRENT_USER
        WHERE
          sv.element_id = e.element_id
      )
    )
    OR pp.state IS NOT NULL
  )
  AND (
    (
      e.muni_id IN (
        SELECT
          sm.muni_id
        FROM
          selector_municipality sm
        WHERE
          sm.cur_user = CURRENT_USER
      )
    )
    OR (
      EXISTS (
        SELECT
          1
        FROM
          element_x_municipality_visibility mv
          JOIN selector_municipality sm ON sm.muni_id = mv.muni_id
          AND sm.cur_user = CURRENT_USER
        WHERE
          mv.element_id = e.element_id
      )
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
          se.expl_id = e.expl_id
          OR (se.expl_id = ANY (e.expl_visibility))
        )
    )
  );

-- sys_role lists the toolbox groups. The check blocked any role outside the original set.
ALTER TABLE sys_role DROP CONSTRAINT IF EXISTS sys_role_check CASCADE;
