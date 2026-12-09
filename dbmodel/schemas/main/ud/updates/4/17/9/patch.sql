/*
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
*/


SET search_path = SCHEMA_NAME, public, pg_catalog;

-- 4.9 dropped this row on ud. The form reads it on insert to fill top_elev from the DEM.
INSERT INTO config_param_user (parameter, value, cur_user)
SELECT 'edit_insert_show_elevation_from_dem', 'TRUE', users.cur_user
FROM (SELECT DISTINCT cur_user FROM config_param_user) AS users
ON CONFLICT (parameter, cur_user) DO NOTHING;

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
