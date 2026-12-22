/*
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
*/


SET search_path = SCHEMA_NAME, public, pg_catalog;

-- Feature reviews: proposed field changes waiting to be accepted or rejected.
-- gw_fct_manage_feature_edit_request lives in base/fct (code 3588).

CREATE TABLE IF NOT EXISTS feature_edit_request (
	id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
	table_name text NOT NULL CHECK (table_name IN ('node', 'arc', 'connec', 'link', 'gully')),
	table_id int4 NOT NULL,
	field_user text DEFAULT current_user,
	field_date timestamptz DEFAULT now(),
	field_annotation text,
	field_changes jsonb NOT NULL,
	review_changes jsonb,
	review_annotation text,
	review_user text,
	review_date timestamptz,
	status int2 NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS feature_edit_request_feature_idx ON feature_edit_request (table_name, table_id);
CREATE INDEX IF NOT EXISTS feature_edit_request_status_idx ON feature_edit_request (status);

INSERT INTO edit_typevalue (typevalue, id, idval, descript, addparam) VALUES
	('review_status', '0', 'PENDING', NULL, NULL),
	('review_status', '1', 'ACCEPTED', NULL, NULL),
	('review_status', '2', 'REJECTED', NULL, NULL)
ON CONFLICT (typevalue, id) DO NOTHING;

INSERT INTO sys_table (id, descript, sys_role, alias, "source", addparam) VALUES
	('feature_edit_request', 'Proposed feature changes waiting for review', 'role_om', 'Feature review', 'core', '{"pkey": "id"}'::json),
	('v_ui_feature_edit_request', 'Feature reviews with the feature code and type', 'role_edit', 'Feature reviews', 'core', '{"pkey": "id"}'::json)
ON CONFLICT (id) DO UPDATE SET
	descript = EXCLUDED.descript,
	sys_role = EXCLUDED.sys_role,
	alias = EXCLUDED.alias,
	addparam = EXCLUDED.addparam;

INSERT INTO sys_function (id, function_name, project_type, function_type, input_params, return_type, descript, sys_role, sample_query, "source", function_alias)
VALUES
	(3578, 'gw_fct_core_feature_edit_request_create', 'utils', 'function', 'text, integer, jsonb, text', 'bigint',
		'Creates a feature review and returns its id', 'role_om', NULL, 'core', 'Create feature review'),
	(3580, 'gw_fct_core_feature_edit_request_get', 'utils', 'function', 'bigint',
		'TABLE(id bigint, table_name text, table_id integer, feature_code text, feature_type text, expl_id integer, field_user text, field_date timestamptz, field_annotation text, field_changes jsonb, review_changes jsonb, review_user text, review_date timestamptz, review_annotation text, status smallint, status_name text, child_layer text, current_values jsonb)',
		'Returns one feature edit request, including the live values of the proposed columns', 'role_om', NULL, 'core', 'Get feature edit request'),
	(3582, 'gw_fct_core_feature_edit_request_get_list', 'utils', 'function', '',
		'TABLE(id bigint, table_name text, table_id integer, feature_code text, feature_type text, expl_id integer, field_user text, field_date timestamptz, field_annotation text, field_changes jsonb, review_changes jsonb, review_user text, review_date timestamptz, review_annotation text, status smallint, status_name text)',
		'Returns every feature edit request, one row per request', 'role_om', NULL, 'core', 'List feature edit requests'),
	(3584, 'gw_fct_core_feature_edit_request_accept', 'utils', 'function', 'bigint, text, jsonb', 'boolean',
		'Applies a pending feature review through the child view', 'role_edit', NULL, 'core', 'Accept feature review'),
	(3586, 'gw_fct_core_feature_edit_request_reject', 'utils', 'function', 'bigint, text', 'boolean',
		'Rejects a pending feature review', 'role_edit', NULL, 'core', 'Reject feature review'),
	(3588, 'gw_fct_manage_feature_edit_request', 'utils', 'function', 'json', 'json',
		'JSON wrapper: creates a feature review, returns its form and accepts or rejects the proposed changes',
		'role_edit', NULL, 'core', 'Review feature')
ON CONFLICT (id) DO UPDATE SET
	function_name = EXCLUDED.function_name,
	input_params = EXCLUDED.input_params,
	return_type = EXCLUDED.return_type,
	descript = EXCLUDED.descript,
	sys_role = EXCLUDED.sys_role;

INSERT INTO sys_message (id, error_message, hint_message, log_level, show_user, project_type, "source", message_type) VALUES
	(4794, 'This review does not exist.', 'Refresh the list and open it again.', 2, true, 'utils', 'core', 'UI'),
	(4796, 'This review is no longer pending.', 'It was already accepted or rejected.', 2, true, 'utils', 'core', 'UI'),
	(4798, 'The feature for this review was not found.', 'It may have been deleted or it is outside the exploitation selector.', 2, true, 'utils', 'core', 'UI'),
	(4800, 'Column %column% is not a column of this feature.', 'Propose only columns that exist on the feature.', 2, true, 'utils', 'core', 'UI'),
	(4802, 'The change set is empty.', 'Propose at least one column.', 2, true, 'utils', 'core', 'UI'),
	(4804, 'Column %column% is not part of this proposal.', 'A review can only change columns the field user proposed.', 2, true, 'utils', 'core', 'UI'),
	(4806, 'Accepting or rejecting a review requires the edit role.', 'Sign in as a user with role_edit.', 2, true, 'utils', 'core', 'UI')
ON CONFLICT (id) DO NOTHING;

INSERT INTO config_typevalue (typevalue, id, idval, camelstyle, addparam) VALUES
	('layout_name_typevalue', 'lyt_review_mng_1', 'lyt_review_mng_1', 'layoutReviewManager1', '{"lytOrientation":"horizontal"}'::json),
	('layout_name_typevalue', 'lyt_review_mng_2', 'lyt_review_mng_2', 'layoutReviewManager2', '{"lytOrientation":"horizontal"}'::json),
	('formtype_typevalue', 'form_review', 'form_review', 'formReview', NULL)
ON CONFLICT (typevalue, id) DO NOTHING;

INSERT INTO config_form_fields (formname, formtype, tabname, columnname, layoutname, layoutorder, "datatype", widgettype, "label", tooltip, placeholder, ismandatory, isparent, iseditable, isautoupdate, isfilter, dv_querytext, dv_orderby_id, dv_isnullvalue, dv_parent_id, dv_querytext_filterc, stylesheet, widgetcontrols, widgetfunction, linkedobject, hidden, web_layoutorder)
VALUES
	('review_manager', 'form_review', 'tab_none', 'status', 'lyt_review_mng_1', 1, 'string', 'combo', 'Status:', NULL, NULL, false, false, true, false, true,
		'SELECT id, idval FROM edit_typevalue WHERE typevalue = ''review_status''', true, true, NULL, NULL, NULL,
		'{"saveValue": false, "filterSign": "=", "vdefault_value": "0"}'::json,
		'{"functionName": "filter_table", "parameters": {"columnfind": "status"}}'::json, 'v_ui_feature_edit_request', false, NULL),
	('review_manager', 'form_review', 'tab_none', 'table_name', 'lyt_review_mng_1', 2, 'string', 'combo', 'Table:', NULL, NULL, false, false, true, false, true,
		'SELECT id, id AS idval FROM (VALUES (''node''), (''arc''), (''connec''), (''link''), (''gully'')) AS t(id)', true, true, NULL, NULL, NULL,
		'{"saveValue": false, "filterSign": "="}'::json,
		'{"functionName": "filter_table", "parameters": {"columnfind": "table_name"}}'::json, 'v_ui_feature_edit_request', false, NULL),
	('review_manager', 'form_review', 'tab_none', 'field_user', 'lyt_review_mng_1', 3, 'string', 'typeahead', 'Field user:', NULL, NULL, false, false, true, false, true,
		'SELECT DISTINCT field_user AS id, field_user AS idval FROM feature_edit_request WHERE field_user IS NOT NULL', NULL, NULL, NULL, NULL, NULL,
		'{"saveValue": false, "filterSign": "ILIKE"}'::json,
		'{"functionName": "filter_table", "parameters": {"columnfind": "field_user"}}'::json, 'v_ui_feature_edit_request', false, NULL),
	('review_manager', 'form_review', 'tab_none', 'date_from', 'lyt_review_mng_1', 4, 'date', 'datetime', 'From:', NULL, NULL, false, false, true, false, true,
		NULL, NULL, NULL, NULL, NULL, NULL,
		'{"saveValue": false, "filterSign": ">="}'::json,
		'{"functionName": "filter_table", "parameters": {"columnfind": "date_from"}}'::json, 'v_ui_feature_edit_request', false, NULL),
	('review_manager', 'form_review', 'tab_none', 'date_to', 'lyt_review_mng_1', 5, 'date', 'datetime', 'To:', NULL, NULL, false, false, true, false, true,
		NULL, NULL, NULL, NULL, NULL, NULL,
		'{"saveValue": false, "filterSign": "<="}'::json,
		'{"functionName": "filter_table", "parameters": {"columnfind": "date_to"}}'::json, 'v_ui_feature_edit_request', false, NULL),
	('review_manager', 'form_review', 'tab_none', 'hspacer_lyt_review_mng_1', 'lyt_review_mng_1', 6, NULL, 'hspacer', NULL, NULL, NULL, false, false, true, false, NULL,
		NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, false, NULL),
	('review_manager', 'form_review', 'tab_none', 'tbl_review', 'lyt_review_mng_2', 1, NULL, 'tablewidget', NULL, NULL, NULL, false, false, false, false, false,
		NULL, NULL, NULL, NULL, NULL, NULL,
		'{"saveValue": false}'::json,
		'{"functionName": "open_review", "module": "feature_edit_request_manager", "parameters": {"columnfind": "id"}}'::json, 'v_ui_feature_edit_request', false, NULL),
	('review_manager', 'form_review', 'tab_none', 'hspacer_lyt_buttons', 'lyt_buttons', 1, NULL, 'hspacer', NULL, NULL, NULL, false, false, true, false, NULL,
		NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, false, NULL),
	('review_manager', 'form_review', 'tab_none', 'close', 'lyt_buttons', 2, NULL, 'button', NULL, 'Close', NULL, false, false, true, false, false,
		NULL, NULL, NULL, NULL, NULL, NULL,
		'{"saveValue": false, "text": "Close"}'::json,
		'{"functionName": "close_manager", "parameters": {}}'::json, NULL, false, NULL)
ON CONFLICT (formname, formtype, columnname, tabname) DO NOTHING;

-- date_from / date_to are aliases of field_date so both ends of the range can filter.
INSERT INTO config_form_list (listname, query_text, device, listtype, listclass, vdefault)
VALUES (
	'v_ui_feature_edit_request',
	'SELECT * FROM (SELECT id, table_name, table_id, feature_code, feature_type, expl_id, field_user, field_date, field_date::date AS date_from, field_date::date AS date_to, field_annotation, review_user, review_date, review_annotation, status, status_name FROM v_ui_feature_edit_request) a WHERE id IS NOT NULL',
	4, 'tab', 'list', '{"orderBy":"field_date", "orderType":"DESC"}'::json
)
ON CONFLICT (listname, device) DO NOTHING;

INSERT INTO config_form_tableview (location_type, project_type, objectname, columnname, columnindex, visible, alias) VALUES
	('review_manager', 'utils', 'v_ui_feature_edit_request', 'status_name', 0, true, 'Status'),
	('review_manager', 'utils', 'v_ui_feature_edit_request', 'table_name', 1, true, 'Table'),
	('review_manager', 'utils', 'v_ui_feature_edit_request', 'table_id', 2, true, 'Feature id'),
	('review_manager', 'utils', 'v_ui_feature_edit_request', 'feature_code', 3, true, 'Code'),
	('review_manager', 'utils', 'v_ui_feature_edit_request', 'feature_type', 4, true, 'Type'),
	('review_manager', 'utils', 'v_ui_feature_edit_request', 'expl_id', 5, true, 'Exploitation'),
	('review_manager', 'utils', 'v_ui_feature_edit_request', 'field_user', 6, true, 'Field user'),
	('review_manager', 'utils', 'v_ui_feature_edit_request', 'field_date', 7, true, 'Field date'),
	('review_manager', 'utils', 'v_ui_feature_edit_request', 'field_annotation', 8, true, 'Annotation'),
	('review_manager', 'utils', 'v_ui_feature_edit_request', 'review_user', 9, true, 'Review user'),
	('review_manager', 'utils', 'v_ui_feature_edit_request', 'review_date', 10, true, 'Review date'),
	('review_manager', 'utils', 'v_ui_feature_edit_request', 'review_annotation', 11, true, 'Review annotation'),
	('review_manager', 'utils', 'v_ui_feature_edit_request', 'id', 12, false, 'Id'),
	('review_manager', 'utils', 'v_ui_feature_edit_request', 'status', 13, false, 'Status id'),
	('review_manager', 'utils', 'v_ui_feature_edit_request', 'date_from', 14, false, 'From'),
	('review_manager', 'utils', 'v_ui_feature_edit_request', 'date_to', 15, false, 'To')
ON CONFLICT (objectname, columnname) DO NOTHING;

-- Node link messages are used by ws and ud (gw_fct_linktonetwork forceNode).
UPDATE sys_message SET project_type = 'utils' WHERE id IN (4682, 4684) AND project_type = 'ud';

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

UPDATE config_form_fields
SET widgettype = 'combo'
WHERE formname = 'generic'
    AND formtype = 'form_featuretype_change'
    AND columnname = 'featurecat_id'
    AND tabname = 'tab_none';


-- gw_fct_admin_widen_columns lives in base/fct (code 3590). It widens without a table rewrite
-- for varchar, rebuilds the views in this schema that read the columns from their current
-- definition and never uses CASCADE. See the function header for what it keeps and what blocks it.

INSERT INTO sys_function (id, function_name, project_type, function_type, input_params, return_type, descript, sys_role, sample_query, "source", function_alias)
VALUES
	(3590, 'gw_fct_admin_widen_columns', 'utils', 'function', 'json', 'json',
		'Widens table columns and rebuilds the views in the schema that read them, without CASCADE',
		'role_admin', NULL, 'core', 'Widen columns')
ON CONFLICT (id) DO UPDATE SET
	function_name = EXCLUDED.function_name,
	input_params = EXCLUDED.input_params,
	return_type = EXCLUDED.return_type,
	descript = EXCLUDED.descript,
	sys_role = EXCLUDED.sys_role;


-- EPA result names are varchar(50) on rpt_cat_result since 4.0.0, but the tables below stored the
-- same result_id as varchar(30), so a name the dialog accepts failed on the first child insert.
-- onBlocked raise: the update stops with nothing changed if another schema, a materialized view
-- or a function depends on these columns.
SELECT gw_fct_admin_widen_columns($${"data":{"onBlocked":"raise", "columns":[
	{"table":"rpt_arc", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_node", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_inp_arc", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_inp_node", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"selector_rpt_main", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"selector_rpt_compare", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"selector_inp_result", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"temp_arc", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"temp_node", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_arc", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_node", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_inp_arc", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_inp_node", "column":"result_id", "dataType":"varchar(50)"}
]}}$$);


-- The groups below use onBlocked skip: if something outside this schema depends on a column, that
-- group is left as it was (NOTICE with the blockers) and the update goes on.

-- Price ids. plan_price_cat.id and the catalog ids are varchar(30), and gw_fct_import_catalog /
-- gw_fct_import_dbprices write catalog ids and the user label as price ids, so every column that
-- holds a price id moves to varchar(30).
SELECT gw_fct_admin_widen_columns($${"data":{"onBlocked":"skip", "columns":[
	{"table":"plan_price", "column":"id", "dataType":"varchar(30)"},
	{"table":"plan_price", "column":"pricecat_id", "dataType":"varchar(30)"},
	{"table":"plan_price_compost", "column":"compost_id", "dataType":"varchar(30)"},
	{"table":"plan_price_compost", "column":"simple_id", "dataType":"varchar(30)"},
	{"table":"plan_psector_x_other", "column":"price_id", "dataType":"varchar(30)"},
	{"table":"plan_reh_result_arc", "column":"pcompost_id", "dataType":"varchar(30)"},
	{"table":"plan_reh_result_node", "column":"pcompost_id", "dataType":"varchar(30)"},
	{"table":"cat_arc", "column":"cost", "dataType":"varchar(30)"},
	{"table":"cat_arc", "column":"m2bottom_cost", "dataType":"varchar(30)"},
	{"table":"cat_arc", "column":"m3protec_cost", "dataType":"varchar(30)"},
	{"table":"cat_node", "column":"cost", "dataType":"varchar(30)"},
	{"table":"cat_link", "column":"cost", "dataType":"varchar(30)"},
	{"table":"cat_link", "column":"m2bottom_cost", "dataType":"varchar(30)"},
	{"table":"cat_link", "column":"m3protec_cost", "dataType":"varchar(30)"},
	{"table":"cat_soil", "column":"m2trenchl_cost", "dataType":"varchar(30)"},
	{"table":"cat_soil", "column":"m3exc_cost", "dataType":"varchar(30)"},
	{"table":"cat_soil", "column":"m3excess_cost", "dataType":"varchar(30)"},
	{"table":"cat_soil", "column":"m3fill_cost", "dataType":"varchar(30)"},
	{"table":"cat_pavement", "column":"m2_cost", "dataType":"varchar(30)"}
]}}$$);

-- Catalog keys stored narrower than the catalog they reference. Brand and model go to varchar(50)
-- in both project types; ws already had it, ud had varchar(30).
SELECT gw_fct_admin_widen_columns($${"data":{"onBlocked":"skip", "columns":[
	{"table":"plan_arc_x_pavement", "column":"pavcat_id", "dataType":"varchar(30)"},
	{"table":"plan_reh_result_arc", "column":"arc_type", "dataType":"varchar(30)"},
	{"table":"doc_x_workcat", "column":"workcat_id", "dataType":"varchar(255)"},
	{"table":"doc_x_visit", "column":"visit_id", "dataType":"int8"},
	{"table":"ext_streetaxis", "column":"type", "dataType":"varchar(20)", "optional":true},
	{"table":"ext_hydrometer", "column":"state_id", "dataType":"int4", "optional":true},
	{"table":"cat_brand", "column":"id", "dataType":"varchar(50)"},
	{"table":"cat_brand_model", "column":"id", "dataType":"varchar(50)"},
	{"table":"cat_brand_model", "column":"catbrand_id", "dataType":"varchar(50)"},
	{"table":"cat_element", "column":"brand", "dataType":"varchar(50)"},
	{"table":"cat_element", "column":"model", "dataType":"varchar(50)"},
	{"table":"cat_arc", "column":"brand_id", "dataType":"varchar(50)"},
	{"table":"cat_arc", "column":"model_id", "dataType":"varchar(50)"},
	{"table":"cat_node", "column":"brand_id", "dataType":"varchar(50)"},
	{"table":"cat_node", "column":"model_id", "dataType":"varchar(50)"},
	{"table":"cat_connec", "column":"brand_id", "dataType":"varchar(50)"},
	{"table":"cat_connec", "column":"model_id", "dataType":"varchar(50)"},
	{"table":"cat_link", "column":"brand_id", "dataType":"varchar(50)"},
	{"table":"cat_link", "column":"model_id", "dataType":"varchar(50)"}
]}}$$);

-- Feature tables. Their ve_* views are the ones projects customise most.
SELECT gw_fct_admin_widen_columns($${"data":{"onBlocked":"skip", "columns":[
	{"table":"connec", "column":"soilcat_id", "dataType":"varchar(30)"},
	{"table":"element", "column":"workcat_id", "dataType":"varchar(255)"},
	{"table":"element", "column":"workcat_id_end", "dataType":"varchar(255)"}
]}}$$);
