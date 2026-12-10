/*
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
*/

SET search_path = cmms, public;

-- Parents integrated at 4.18.0 keep the old views and feature-info tab.
-- integration/common/integration.sql is not re-run on update, so replay its
-- post-4.18.0 half here. DELETE + INSERT is a no-op when that file already ran.
-- Dynamic SQL so the plan is not cached on the first parent.
DO $cmms_4181$
DECLARE
	v_parent text;
BEGIN
	FOR v_parent IN
		SELECT btrim(elem)
		FROM cmms.sys_version AS s
		CROSS JOIN LATERAL jsonb_array_elements_text(
			COALESCE(s.addparam -> 'parent_schemas', '[]'::jsonb)
		) AS elem
		WHERE s.id = (SELECT max(id) FROM cmms.sys_version)
	LOOP
		CONTINUE WHEN v_parent IS NULL OR v_parent = '';
		CONTINUE WHEN to_regnamespace(v_parent) IS NULL;

		PERFORM cmms.gw_fct_cmms_create_parent_views(v_parent);

		IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'role_basic') THEN
			EXECUTE format(
				'GRANT SELECT ON %1$I.v_ui_cmms_visit, %1$I.v_ui_cmms_attachment, '
				'%1$I.v_cmms_visit, %1$I.v_cmms_attachment TO role_basic',
				v_parent
			);
		END IF;

		PERFORM set_config('search_path', format('%I, public', v_parent), true);

		-- EXECUTE takes one statement. The inner DO is planned once per parent.
		EXECUTE $cmms_form$
			DO $cmms_form_body$
			BEGIN
			DELETE FROM config_form_fields WHERE tabname = 'tab_cmms';

			INSERT INTO config_form_fields (
				formname, formtype, tabname, columnname, layoutname, layoutorder, widgettype,
				ismandatory, isparent, iseditable, isautoupdate, isfilter, widgetcontrols, widgetfunction, linkedobject, hidden
			)
			SELECT f.formname, 'form_feature', 'tab_cmms', 'tbl_visit', 'lyt_cmms_v_3', 1, 'tableview',
				false, false, false, false, false, '{"saveValue": false}'::json,
				'{"functionName": "open_cmms_visit"}'::json, 'v_ui_cmms_visit', false
			FROM unnest(ARRAY['node', 'arc', 'connec', 'link', 'gully', 'element']) AS f(formname)
			WHERE f.formname <> 'gully' OR to_regclass('gully') IS NOT NULL;

			INSERT INTO config_form_fields (
				formname, formtype, tabname, columnname, layoutname, layoutorder, widgettype,
				ismandatory, isparent, iseditable, isautoupdate, isfilter, widgetcontrols, widgetfunction, linkedobject, hidden
			)
			SELECT f.formname, 'form_feature', 'tab_cmms', 'tbl_attachment', 'lyt_cmms_a_3', 1, 'tableview',
				false, false, false, false, false, '{"saveValue": false}'::json,
				'{"functionName": "open_cmms_attachment"}'::json, 'tbl_cmms_attachments', false
			FROM unnest(ARRAY['node', 'arc', 'connec', 'link', 'gully', 'element']) AS f(formname)
			WHERE f.formname <> 'gully' OR to_regclass('gully') IS NOT NULL;

			DELETE FROM config_form_fields WHERE formtype IN ('cmms_visit', 'cmms_attachment');

			INSERT INTO config_form_fields (
				formname, formtype, tabname, columnname, layoutname, layoutorder, datatype, widgettype,
				label, tooltip, ismandatory, isparent, iseditable, isautoupdate, isfilter, widgetcontrols, widgetfunction,
				linkedobject, hidden
			)
			VALUES
				('generic', 'cmms_visit', 'tab_none', 'visit_id', 'lyt_cmms_main', 1, 'string', 'text',
					'Visit id', 'Visit id', false, false, false, false, false, NULL, NULL, NULL, false),
				('generic', 'cmms_visit', 'tab_none', 'ext_visit_id', 'lyt_cmms_main', 2, 'string', 'text',
					'External id', 'External id', false, false, false, false, false, NULL, NULL, NULL, false),
				('generic', 'cmms_visit', 'tab_none', 'type', 'lyt_cmms_main', 3, 'string', 'text',
					'Type', 'Type', false, false, false, false, false, NULL, NULL, NULL, false),
				('generic', 'cmms_visit', 'tab_none', 'status', 'lyt_cmms_main', 4, 'string', 'text',
					'Status', 'Status', false, false, false, false, false, NULL, NULL, NULL, false),
				('generic', 'cmms_visit', 'tab_none', 'title', 'lyt_cmms_main', 5, 'string', 'text',
					'Title', 'Title', false, false, false, false, false, NULL, NULL, NULL, false),
				('generic', 'cmms_visit', 'tab_none', 'start_date', 'lyt_cmms_main', 6, 'string', 'text',
					'Start date', 'Start date', false, false, false, false, false, NULL, NULL, NULL, false),
				('generic', 'cmms_visit', 'tab_none', 'end_date', 'lyt_cmms_main', 7, 'string', 'text',
					'End date', 'End date', false, false, false, false, false, NULL, NULL, NULL, false),
				('generic', 'cmms_visit', 'tab_none', 'description', 'lyt_cmms_main', 8, 'string', 'textarea',
					'Description', 'Description', false, false, false, false, false, NULL, NULL, NULL, false),
				('generic', 'cmms_visit', 'tab_none', 'tbl_attachment', 'lyt_cmms_main', 9, NULL, 'tableview',
					'Attachments', 'Attachments', false, false, false, false, false, '{"saveValue": false}'::json,
					'{"functionName": "open_cmms_attachment"}'::json, 'v_ui_cmms_attachment', false),
				('generic', 'cmms_attachment', 'tab_none', 'name', 'lyt_cmms_main', 1, 'string', 'text',
					'Name', 'Name', false, false, false, false, false, NULL, NULL, NULL, false),
				('generic', 'cmms_attachment', 'tab_none', 'attachment_type', 'lyt_cmms_main', 2, 'string', 'text',
					'Type', 'Type', false, false, false, false, false, NULL, NULL, NULL, false),
				('generic', 'cmms_attachment', 'tab_none', 'content_type', 'lyt_cmms_main', 3, 'string', 'text',
					'Content type', 'Content type', false, false, false, false, false, NULL, NULL, NULL, false),
				('generic', 'cmms_attachment', 'tab_none', 'uploaded_at', 'lyt_cmms_main', 4, 'string', 'text',
					'Uploaded at', 'Uploaded at', false, false, false, false, false, NULL, NULL, NULL, false),
				('generic', 'cmms_attachment', 'tab_none', 'uploaded_by', 'lyt_cmms_main', 5, 'string', 'text',
					'Uploaded by', 'Uploaded by', false, false, false, false, false, NULL, NULL, NULL, false),
				('generic', 'cmms_attachment', 'tab_none', 'path', 'lyt_cmms_main', 6, 'string', 'text',
					'Path', 'Path', false, false, false, false, false, NULL, NULL, NULL, false),
				('generic', 'cmms_attachment', 'tab_none', 'description', 'lyt_cmms_main', 7, 'string', 'textarea',
					'Description', 'Description', false, false, false, false, false, NULL, NULL, NULL, false),
				('generic', 'cmms_attachment', 'tab_none', 'btn_open', 'lyt_cmms_main', 8, NULL, 'button',
					NULL, 'Open', false, false, true, false, false, '{"text": "Open"}'::json,
					'{"functionName": "open_cmms_link", "parameters": {"columnname": "path"}}'::json, NULL, false),
				('generic', 'cmms_attachment', 'tab_none', 'thumbnail_path', 'lyt_cmms_main', 9, 'string', 'text',
					'Thumbnail path', 'Thumbnail path', false, false, false, false, false, NULL, NULL, NULL, true);

			DELETE FROM config_form_list WHERE listname = 'tbl_cmms_attachments';

			INSERT INTO config_form_list (listname, query_text, device, listtype, listclass)
			VALUES (
				'tbl_cmms_attachments',
				'SELECT * FROM v_ui_cmms_attachment WHERE visit_id IS NULL',
				4, 'tab', 'list'
			);

			DELETE FROM config_form_tableview
			WHERE objectname IN ('v_ui_cmms_visit', 'v_ui_cmms_attachment', 'tbl_cmms_attachments');

			INSERT INTO config_form_tableview (location_type, project_type, objectname, columnname, columnindex, visible, alias)
			VALUES
				('info form', 'utils', 'v_ui_cmms_visit', 'feature_id', 0, false, 'Feature id'),
				('info form', 'utils', 'v_ui_cmms_visit', 'feature_type', 1, false, 'Feature type'),
				('info form', 'utils', 'v_ui_cmms_visit', 'element_id', 2, true, 'Element id'),
				('info form', 'utils', 'v_ui_cmms_visit', 'visit_id', 3, true, 'Visit id'),
				('info form', 'utils', 'v_ui_cmms_visit', 'ext_visit_id', 4, false, 'External id'),
				('info form', 'utils', 'v_ui_cmms_visit', 'type', 5, true, 'Type'),
				('info form', 'utils', 'v_ui_cmms_visit', 'status', 6, true, 'Status'),
				('info form', 'utils', 'v_ui_cmms_visit', 'title', 7, true, 'Title'),
				('info form', 'utils', 'v_ui_cmms_visit', 'description', 8, true, 'Description'),
				('info form', 'utils', 'v_ui_cmms_visit', 'start_date', 9, true, 'Start date'),
				('info form', 'utils', 'v_ui_cmms_visit', 'end_date', 10, true, 'End date'),
				('info form', 'utils', 'v_ui_cmms_visit', 'has_attachment', 11, true, 'Has attachment'),
				('info form', 'utils', 'v_ui_cmms_attachment', 'feature_id', 0, false, 'Feature id'),
				('info form', 'utils', 'v_ui_cmms_attachment', 'feature_type', 1, false, 'Feature type'),
				('info form', 'utils', 'v_ui_cmms_attachment', 'element_id', 2, true, 'Element id'),
				('info form', 'utils', 'v_ui_cmms_attachment', 'visit_id', 3, true, 'Visit id'),
				('info form', 'utils', 'v_ui_cmms_attachment', 'attachment_id', 4, false, 'Attachment id'),
				('info form', 'utils', 'v_ui_cmms_attachment', 'name', 5, true, 'Name'),
				('info form', 'utils', 'v_ui_cmms_attachment', 'attachment_type', 6, true, 'Type'),
				('info form', 'utils', 'v_ui_cmms_attachment', 'content_type', 7, true, 'Content type'),
				('info form', 'utils', 'v_ui_cmms_attachment', 'description', 8, true, 'Description'),
				('info form', 'utils', 'v_ui_cmms_attachment', 'uploaded_at', 9, true, 'Uploaded at'),
				('info form', 'utils', 'v_ui_cmms_attachment', 'uploaded_by', 10, true, 'Uploaded by'),
				('info form', 'utils', 'v_ui_cmms_attachment', 'path', 11, true, 'Path'),
				('info form', 'utils', 'v_ui_cmms_attachment', 'thumbnail_path', 12, false, 'Thumbnail path'),
				('info form', 'utils', 'tbl_cmms_attachments', 'feature_id', 0, false, 'Feature id'),
				('info form', 'utils', 'tbl_cmms_attachments', 'feature_type', 1, false, 'Feature type'),
				('info form', 'utils', 'tbl_cmms_attachments', 'element_id', 2, true, 'Element id'),
				('info form', 'utils', 'tbl_cmms_attachments', 'visit_id', 3, false, 'Visit id'),
				('info form', 'utils', 'tbl_cmms_attachments', 'attachment_id', 4, false, 'Attachment id'),
				('info form', 'utils', 'tbl_cmms_attachments', 'name', 5, true, 'Name'),
				('info form', 'utils', 'tbl_cmms_attachments', 'attachment_type', 6, true, 'Type'),
				('info form', 'utils', 'tbl_cmms_attachments', 'content_type', 7, true, 'Content type'),
				('info form', 'utils', 'tbl_cmms_attachments', 'description', 8, true, 'Description'),
				('info form', 'utils', 'tbl_cmms_attachments', 'uploaded_at', 9, true, 'Uploaded at'),
				('info form', 'utils', 'tbl_cmms_attachments', 'uploaded_by', 10, true, 'Uploaded by'),
				('info form', 'utils', 'tbl_cmms_attachments', 'path', 11, true, 'Path'),
				('info form', 'utils', 'tbl_cmms_attachments', 'thumbnail_path', 12, false, 'Thumbnail path');

			INSERT INTO config_form_tabs (formname, tabname, label, tooltip, sys_role, tabactions, device, orderby)
			SELECT f.formname, 'tab_cmms', 'CMMS', 'CMMS visits and attachments', 'role_basic',
				e.tabactions, COALESCE(e.device, '{4,5}'::integer[]), COALESCE(e.orderby, 6)
			FROM unnest(ARRAY['ve_node', 've_arc', 've_connec', 've_link', 've_gully', 've_element']) AS f(formname)
			LEFT JOIN LATERAL (
				SELECT tabactions, device, orderby
				FROM config_form_tabs
				WHERE formname = f.formname AND tabname = 'tab_event'
				LIMIT 1
			) e ON true
			WHERE to_regclass(f.formname) IS NOT NULL
			ON CONFLICT DO NOTHING;

			UPDATE config_form_tabs
			SET label = 'CMMS', tooltip = 'CMMS visits and attachments'
			WHERE tabname = 'tab_cmms';
			END
			$cmms_form_body$;
		$cmms_form$;
	END LOOP;

	PERFORM set_config('search_path', 'cmms, public', true);
END
$cmms_4181$;
