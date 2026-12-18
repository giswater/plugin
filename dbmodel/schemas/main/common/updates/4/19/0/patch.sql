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


-- EPA result names are varchar(50) on rpt_cat_result since 4.0.0. The tables below
-- still stored that same result_id as varchar(30) or varchar(16), so a name the
-- dialog accepts failed on the first child insert.
--
-- varchar(n) -> varchar(50) is a typmod change. No USING clause, so PostgreSQL does
-- not rewrite the table. gw_fct_admin_manage_fields always adds USING, which would
-- rewrite rpt_arc / rpt_node.
--
-- A view that reads the column blocks the ALTER. Views in this schema are dropped
-- and recreated from pg_get_viewdef, so a view edited in the project comes back as
-- it is now, not as the stock definition. Grants, column grants, comments, owner,
-- triggers, extra rules and policies are copied off first and put back.
-- No DROP CASCADE. If something we cannot rebuild depends on those views (another
-- schema, a materialized view or a function), the update raises and the
-- transaction rolls the whole step back.

DO $gw_widen_result_id$
DECLARE
	v_schema text := current_schema();
	v_tables text[] := ARRAY[
		'rpt_arc',
		'rpt_node',
		'rpt_inp_arc',
		'rpt_inp_node',
		'selector_rpt_main',
		'selector_rpt_compare',
		'selector_inp_result',
		'temp_arc',
		'temp_node',
		'archived_rpt_arc',
		'archived_rpt_node',
		'archived_rpt_inp_arc',
		'archived_rpt_inp_node'
	];
	v_table text;
	v_len integer;
	v_todo integer := 0;
	v_view text;
	v_order text[] := ARRAY[]::text[];
	v_def text;
	v_opts text[];
	v_owner text;
	v_comment text;
	v_sql text;
	v_inserted integer;
	v_left text;
	v_blockers text;
	rec record;
	i integer;
BEGIN
	FOREACH v_table IN ARRAY v_tables LOOP
		v_len := NULL;
		SELECT character_maximum_length INTO v_len
		FROM information_schema.columns
		WHERE table_schema = v_schema
			AND table_name = v_table
			AND column_name = 'result_id'
			AND udt_name = 'varchar';
		IF v_len IS NULL THEN
			RAISE EXCEPTION 'result_id varchar is missing on %.%', v_schema, v_table;
		ELSIF v_len < 50 THEN
			v_todo := v_todo + 1;
		END IF;
	END LOOP;
	IF v_todo = 0 THEN
		RETURN;
	END IF;

	DROP TABLE IF EXISTS _gw_result_id_views;
	DROP TABLE IF EXISTS _gw_result_id_grants;
	DROP TABLE IF EXISTS _gw_result_id_col_comments;
	DROP TABLE IF EXISTS _gw_result_id_extra;

	CREATE TEMP TABLE _gw_result_id_views (
		view_name text PRIMARY KEY,
		view_def text NOT NULL,
		reloptions text[],
		owner_name text,
		view_comment text,
		pending boolean NOT NULL DEFAULT true
	);
	CREATE TEMP TABLE _gw_result_id_grants (
		view_name text NOT NULL,
		col_name text,
		grantee text NOT NULL,
		privilege_type text NOT NULL,
		is_grantable boolean NOT NULL
	);
	CREATE TEMP TABLE _gw_result_id_col_comments (
		view_name text NOT NULL,
		col_name text NOT NULL,
		col_comment text NOT NULL
	);
	CREATE TEMP TABLE _gw_result_id_extra (
		view_name text NOT NULL,
		def text NOT NULL
	);

	INSERT INTO _gw_result_id_views (view_name, view_def, reloptions, owner_name, view_comment)
	SELECT DISTINCT ON (c.relname)
		c.relname,
		regexp_replace(pg_get_viewdef(c.oid, false), ';\s*$', ''),
		c.reloptions,
		pg_get_userbyid(c.relowner),
		obj_description(c.oid, 'pg_class')
	FROM pg_depend d
	JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
	JOIN pg_class c ON c.oid = r.ev_class
	JOIN pg_namespace cn ON cn.oid = c.relnamespace
	JOIN pg_attribute a ON a.attrelid = d.refobjid AND a.attnum = d.refobjsubid AND NOT a.attisdropped
	JOIN pg_class t ON t.oid = a.attrelid
	JOIN pg_namespace tn ON tn.oid = t.relnamespace
	WHERE d.refclassid = 'pg_class'::regclass
		AND d.deptype = 'n'
		AND tn.nspname = v_schema
		AND cn.nspname = v_schema
		AND t.relname = ANY (v_tables)
		AND a.attname = 'result_id'
		AND c.relkind = 'v'
		AND c.oid <> t.oid
	ORDER BY c.relname;

	LOOP
		INSERT INTO _gw_result_id_views (view_name, view_def, reloptions, owner_name, view_comment)
		SELECT DISTINCT ON (c.relname)
			c.relname,
			regexp_replace(pg_get_viewdef(c.oid, false), ';\s*$', ''),
			c.reloptions,
			pg_get_userbyid(c.relowner),
			obj_description(c.oid, 'pg_class')
		FROM pg_depend d
		JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
		JOIN pg_class c ON c.oid = r.ev_class
		JOIN pg_namespace cn ON cn.oid = c.relnamespace
		JOIN pg_class parent ON parent.oid = d.refobjid AND d.refclassid = 'pg_class'::regclass
		JOIN _gw_result_id_views known ON known.view_name = parent.relname
		WHERE d.deptype = 'n'
			AND cn.nspname = v_schema
			AND parent.relnamespace = cn.oid
			AND c.relkind = 'v'
			AND c.relname <> parent.relname
			AND NOT EXISTS (
				SELECT 1 FROM _gw_result_id_views x WHERE x.view_name = c.relname
			)
		ORDER BY c.relname;
		GET DIAGNOSTICS v_inserted = ROW_COUNT;
		EXIT WHEN v_inserted = 0;
	END LOOP;

	SELECT string_agg(view_name, ', ' ORDER BY view_name) INTO v_left
	FROM _gw_result_id_views
	WHERE btrim(view_def) = '';
	IF v_left IS NOT NULL THEN
		RAISE EXCEPTION 'empty view definition, result_id was not widened: %', v_left;
	END IF;

	-- Anything that DROP VIEW / ALTER TYPE would refuse without CASCADE, except the
	-- same-schema views we rebuild and the constraints, indexes and policies that a
	-- typmod change does not disturb. Policies on the views themselves are saved below.
	SELECT string_agg(label, ', ' ORDER BY label) INTO v_blockers
	FROM (
		SELECT DISTINCT pg_describe_object(d.classid, d.objid, d.objsubid) AS label
		FROM pg_depend d
		JOIN pg_class parent ON parent.oid = d.refobjid AND d.refclassid = 'pg_class'::regclass
		JOIN pg_namespace pn ON pn.oid = parent.relnamespace
		WHERE pn.nspname = v_schema
			AND parent.relname IN (SELECT view_name FROM _gw_result_id_views)
			AND d.deptype IN ('n', 'p', 'e')
			AND d.classid NOT IN ('pg_constraint'::regclass, 'pg_attrdef'::regclass, 'pg_policy'::regclass, 'pg_trigger'::regclass)
			AND NOT (
				d.classid = 'pg_rewrite'::regclass
				AND EXISTS (
					SELECT 1
					FROM pg_rewrite r
					JOIN pg_class cv ON cv.oid = r.ev_class
					JOIN pg_namespace cn ON cn.oid = cv.relnamespace
					WHERE r.oid = d.objid
						AND cv.relkind = 'v'
						AND cn.nspname = v_schema
						AND cv.relname IN (SELECT view_name FROM _gw_result_id_views)
				)
			)
			AND NOT (
				d.classid = 'pg_class'::regclass
				AND EXISTS (
					SELECT 1 FROM pg_class ix
					WHERE ix.oid = d.objid AND ix.relkind IN ('i', 'I')
				)
			)
		UNION
		SELECT DISTINCT pg_describe_object(d.classid, d.objid, d.objsubid) AS label
		FROM pg_depend d
		JOIN pg_type ty ON ty.oid = d.refobjid AND d.refclassid = 'pg_type'::regclass
		JOIN pg_class parent ON parent.oid = ty.typrelid
		JOIN pg_namespace pn ON pn.oid = parent.relnamespace
		WHERE pn.nspname = v_schema
			AND parent.relname IN (SELECT view_name FROM _gw_result_id_views)
			AND d.deptype IN ('n', 'p', 'e')
			AND (
				d.classid = 'pg_proc'::regclass
				OR (
					d.classid = 'pg_class'::regclass
					AND EXISTS (
						SELECT 1 FROM pg_class other
						WHERE other.oid = d.objid
							AND other.relkind IN ('v', 'm')
							AND other.relname NOT IN (SELECT view_name FROM _gw_result_id_views)
					)
				)
				OR (
					d.classid = 'pg_rewrite'::regclass
					AND NOT EXISTS (
						SELECT 1
						FROM pg_rewrite r
						JOIN pg_class cv ON cv.oid = r.ev_class
						WHERE r.oid = d.objid
							AND cv.relnamespace = parent.relnamespace
							AND cv.relname IN (SELECT view_name FROM _gw_result_id_views)
					)
				)
			)
		UNION
		SELECT DISTINCT pg_describe_object(d.classid, d.objid, d.objsubid) AS label
		FROM pg_depend d
		JOIN pg_attribute a ON a.attrelid = d.refobjid AND a.attnum = d.refobjsubid AND NOT a.attisdropped
		JOIN pg_class t ON t.oid = a.attrelid AND d.refclassid = 'pg_class'::regclass
		JOIN pg_namespace tn ON tn.oid = t.relnamespace
		WHERE tn.nspname = v_schema
			AND t.relname = ANY (v_tables)
			AND a.attname = 'result_id'
			AND d.deptype IN ('n', 'p', 'e')
			AND d.classid NOT IN ('pg_constraint'::regclass, 'pg_attrdef'::regclass, 'pg_policy'::regclass, 'pg_trigger'::regclass)
			AND NOT (
				d.classid = 'pg_rewrite'::regclass
				AND EXISTS (
					SELECT 1
					FROM pg_rewrite r
					JOIN pg_class cv ON cv.oid = r.ev_class
					JOIN pg_namespace cn ON cn.oid = cv.relnamespace
					WHERE r.oid = d.objid
						AND cv.relkind = 'v'
						AND cn.nspname = v_schema
						AND cv.relname IN (SELECT view_name FROM _gw_result_id_views)
				)
			)
			AND NOT (
				d.classid = 'pg_class'::regclass
				AND EXISTS (
					SELECT 1 FROM pg_class ix
					WHERE ix.oid = d.objid AND ix.relkind IN ('i', 'I')
				)
			)
	) blockers;
	IF v_blockers IS NOT NULL THEN
		RAISE EXCEPTION
			'result_id was not widened. These objects depend on it and this update does not use DROP CASCADE: %',
			v_blockers;
	END IF;

	INSERT INTO _gw_result_id_grants (view_name, col_name, grantee, privilege_type, is_grantable)
	SELECT c.relname, NULL,
		CASE WHEN x.grantee = 0 THEN 'PUBLIC' ELSE pg_get_userbyid(x.grantee) END,
		x.privilege_type, x.is_grantable
	FROM pg_class c
	JOIN pg_namespace n ON n.oid = c.relnamespace
	JOIN _gw_result_id_views v ON v.view_name = c.relname
	CROSS JOIN LATERAL aclexplode(c.relacl) AS x
	WHERE n.nspname = v_schema
		AND c.relacl IS NOT NULL;

	INSERT INTO _gw_result_id_grants (view_name, col_name, grantee, privilege_type, is_grantable)
	SELECT c.relname, a.attname,
		CASE WHEN x.grantee = 0 THEN 'PUBLIC' ELSE pg_get_userbyid(x.grantee) END,
		x.privilege_type, x.is_grantable
	FROM pg_class c
	JOIN pg_namespace n ON n.oid = c.relnamespace
	JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
	JOIN _gw_result_id_views v ON v.view_name = c.relname
	CROSS JOIN LATERAL aclexplode(a.attacl) AS x
	WHERE n.nspname = v_schema
		AND a.attacl IS NOT NULL;

	INSERT INTO _gw_result_id_col_comments (view_name, col_name, col_comment)
	SELECT c.relname, a.attname, col_description(c.oid, a.attnum)
	FROM pg_class c
	JOIN pg_namespace n ON n.oid = c.relnamespace
	JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
	JOIN _gw_result_id_views v ON v.view_name = c.relname
	WHERE n.nspname = v_schema
		AND col_description(c.oid, a.attnum) IS NOT NULL;

	INSERT INTO _gw_result_id_extra (view_name, def)
	SELECT c.relname, pg_get_triggerdef(t.oid, true)
	FROM pg_trigger t
	JOIN pg_class c ON c.oid = t.tgrelid
	JOIN pg_namespace n ON n.oid = c.relnamespace
	JOIN _gw_result_id_views v ON v.view_name = c.relname
	WHERE n.nspname = v_schema
		AND NOT t.tgisinternal;

	INSERT INTO _gw_result_id_extra (view_name, def)
	SELECT c.relname, pg_get_ruledef(r.oid, true)
	FROM pg_rewrite r
	JOIN pg_class c ON c.oid = r.ev_class
	JOIN pg_namespace n ON n.oid = c.relnamespace
	JOIN _gw_result_id_views v ON v.view_name = c.relname
	WHERE n.nspname = v_schema
		AND r.rulename <> '_RETURN';

	INSERT INTO _gw_result_id_extra (view_name, def)
	SELECT c.relname,
		'CREATE POLICY ' || quote_ident(pol.polname)
		|| ' ON ' || quote_ident(n.nspname) || '.' || quote_ident(c.relname)
		|| ' AS ' || CASE WHEN pol.polpermissive THEN 'PERMISSIVE' ELSE 'RESTRICTIVE' END
		|| ' FOR ' || CASE pol.polcmd
			WHEN 'r' THEN 'SELECT'
			WHEN 'a' THEN 'INSERT'
			WHEN 'w' THEN 'UPDATE'
			WHEN 'd' THEN 'DELETE'
			ELSE 'ALL'
		END
		|| ' TO ' || coalesce((
			SELECT string_agg(
				CASE WHEN role_id = 0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(role_id)) END,
				', ' ORDER BY role_id
			)
			FROM unnest(pol.polroles) AS u(role_id)
		), 'PUBLIC')
		|| CASE
			WHEN pol.polqual IS NOT NULL
			THEN ' USING (' || pg_get_expr(pol.polqual, pol.polrelid) || ')'
			ELSE ''
		END
		|| CASE
			WHEN pol.polwithcheck IS NOT NULL
			THEN ' WITH CHECK (' || pg_get_expr(pol.polwithcheck, pol.polrelid) || ')'
			ELSE ''
		END
	FROM pg_policy pol
	JOIN pg_class c ON c.oid = pol.polrelid
	JOIN pg_namespace n ON n.oid = c.relnamespace
	JOIN _gw_result_id_views v ON v.view_name = c.relname
	WHERE n.nspname = v_schema;

	LOOP
		SELECT v.view_name INTO v_view
		FROM _gw_result_id_views v
		WHERE v.pending
			AND NOT EXISTS (
				SELECT 1
				FROM pg_depend d
				JOIN pg_rewrite rw ON rw.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
				JOIN pg_class c ON c.oid = rw.ev_class
				JOIN pg_class parent ON parent.oid = d.refobjid AND d.refclassid = 'pg_class'::regclass
				JOIN _gw_result_id_views pending ON pending.view_name = c.relname AND pending.pending
				WHERE d.deptype = 'n'
					AND parent.relname = v.view_name
					AND parent.relnamespace = c.relnamespace
					AND c.relnamespace = (SELECT oid FROM pg_namespace WHERE nspname = v_schema)
					AND c.relkind = 'v'
					AND c.relname <> parent.relname
			)
		ORDER BY v.view_name
		LIMIT 1;
		EXIT WHEN NOT FOUND;
		v_order := array_append(v_order, v_view);
		UPDATE _gw_result_id_views SET pending = false WHERE view_name = v_view;
	END LOOP;

	SELECT string_agg(view_name, ', ' ORDER BY view_name) INTO v_left
	FROM _gw_result_id_views
	WHERE pending;
	IF v_left IS NOT NULL THEN
		RAISE EXCEPTION 'circular view dependency, result_id was not widened: %', v_left;
	END IF;

	IF coalesce(array_length(v_order, 1), 0) > 0 THEN
		FOREACH v_view IN ARRAY v_order LOOP
			EXECUTE 'DROP VIEW ' || quote_ident(v_schema) || '.' || quote_ident(v_view);
		END LOOP;
	END IF;

	FOREACH v_table IN ARRAY v_tables LOOP
		v_len := NULL;
		SELECT character_maximum_length INTO v_len
		FROM information_schema.columns
		WHERE table_schema = v_schema
			AND table_name = v_table
			AND column_name = 'result_id'
			AND udt_name = 'varchar';
		IF v_len IS NULL THEN
			RAISE EXCEPTION 'result_id varchar is missing on %.%', v_schema, v_table;
		ELSIF v_len < 50 THEN
			EXECUTE 'ALTER TABLE ' || quote_ident(v_schema) || '.' || quote_ident(v_table)
				|| ' ALTER COLUMN result_id TYPE varchar(50)';
		END IF;
	END LOOP;

	IF coalesce(array_length(v_order, 1), 0) > 0 THEN
		FOR i IN REVERSE array_length(v_order, 1) .. 1 LOOP
			v_view := v_order[i];
			SELECT view_def, reloptions, owner_name, view_comment
			INTO v_def, v_opts, v_owner, v_comment
			FROM _gw_result_id_views
			WHERE view_name = v_view;

			v_sql := 'CREATE VIEW ' || quote_ident(v_schema) || '.' || quote_ident(v_view);
			IF v_opts IS NOT NULL AND cardinality(v_opts) > 0 THEN
				v_sql := v_sql || ' WITH (' || array_to_string(v_opts, ', ') || ')';
			END IF;
			v_sql := v_sql || ' AS ' || v_def;
			EXECUTE v_sql;

			IF to_regclass(format('%I.%I', v_schema, v_view)) IS NULL THEN
				RAISE EXCEPTION 'view % was not recreated', v_view;
			END IF;

			IF v_comment IS NOT NULL THEN
				EXECUTE 'COMMENT ON VIEW ' || quote_ident(v_schema) || '.' || quote_ident(v_view)
					|| ' IS ' || quote_literal(v_comment);
			END IF;
		END LOOP;
	END IF;

	FOR rec IN
		SELECT view_name, col_name, col_comment
		FROM _gw_result_id_col_comments
	LOOP
		EXECUTE 'COMMENT ON COLUMN ' || quote_ident(v_schema) || '.' || quote_ident(rec.view_name)
			|| '.' || quote_ident(rec.col_name) || ' IS ' || quote_literal(rec.col_comment);
	END LOOP;

	FOR rec IN
		SELECT view_name, col_name, grantee, privilege_type, is_grantable
		FROM _gw_result_id_grants
	LOOP
		IF rec.privilege_type NOT IN (
			'SELECT', 'INSERT', 'UPDATE', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER', 'MAINTAIN'
		) THEN
			RAISE EXCEPTION 'unexpected privilege % on %.%', rec.privilege_type, v_schema, rec.view_name;
		END IF;
		v_sql := 'GRANT ' || rec.privilege_type;
		IF rec.col_name IS NOT NULL THEN
			v_sql := v_sql || ' (' || quote_ident(rec.col_name) || ')';
		END IF;
		v_sql := v_sql || ' ON ' || quote_ident(v_schema) || '.' || quote_ident(rec.view_name)
			|| ' TO ' || CASE WHEN rec.grantee = 'PUBLIC' THEN 'PUBLIC' ELSE quote_ident(rec.grantee) END;
		IF rec.is_grantable THEN
			v_sql := v_sql || ' WITH GRANT OPTION';
		END IF;
		EXECUTE v_sql;
	END LOOP;

	FOR rec IN SELECT def FROM _gw_result_id_extra LOOP
		EXECUTE rec.def;
	END LOOP;

	FOR rec IN
		SELECT view_name, owner_name
		FROM _gw_result_id_views
		WHERE owner_name IS NOT NULL
			AND owner_name <> CURRENT_USER
	LOOP
		IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = rec.owner_name) THEN
			RAISE EXCEPTION 'view % is owned by %, which does not exist', rec.view_name, rec.owner_name;
		END IF;
		EXECUTE 'ALTER VIEW ' || quote_ident(v_schema) || '.' || quote_ident(rec.view_name)
			|| ' OWNER TO ' || quote_ident(rec.owner_name);
	END LOOP;

	DROP TABLE _gw_result_id_views;
	DROP TABLE _gw_result_id_grants;
	DROP TABLE _gw_result_id_col_comments;
	DROP TABLE _gw_result_id_extra;
END
$gw_widen_result_id$;
