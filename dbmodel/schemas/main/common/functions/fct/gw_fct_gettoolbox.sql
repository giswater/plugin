/*
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
*/

--FUNCTION CODE: 2770

CREATE OR REPLACE FUNCTION SCHEMA_NAME.gw_fct_gettoolbox(p_data json)
 RETURNS json
 LANGUAGE plpgsql
AS $function$

/*EXAMPLE:
SELECT SCHEMA_NAME.gw_fct_gettoolbox($${
"client":{"device":4, "infoType":1, "lang":"ES"},
"data":{"filterText":"Import inp epanet file"}}$$)

SELECT SCHEMA_NAME.gw_fct_gettoolbox($${"client":{"device":4, "lang":"CA", "infoType":1, "epsg":SRID_VALUE}, "form":{}, "feature":{}, "data":{"filterFields":{}, "pageInfo":{}, "isToolbox":true}}$$);

*/

DECLARE

v_version text;
v_projectype text;
v_filter text;
v_device integer;
v_process json;
v_reports json;
v_return json;
v_errcontext text;
v_debug_vars json;
v_debug json;
v_msgerr json;

BEGIN

	-- Set search path to local schema
	SET search_path = "SCHEMA_NAME", public;

	SELECT giswater, lower(project_type)
	INTO v_version, v_projectype
	FROM sys_version
	ORDER BY id DESC
	LIMIT 1;

	v_filter := COALESCE(p_data -> 'data' ->> 'filterText', '');
	v_device := (p_data -> 'client' ->> 'device')::integer;

	v_debug_vars := json_build_object('v_filter', v_filter, 'v_projectype', v_projectype, 'v_device', v_device);
	v_debug := json_build_object('querystring', 'toolbox grouped by sys_role', 'vars', v_debug_vars, 'funcname', 'gw_fct_gettoolbox', 'flag', 10);
	SELECT gw_fct_debugsql(v_debug) INTO v_msgerr;

	-- One pass over sys_role. The json key is context (om, edit, epa, plan, admin, ...).
	-- ord follows the GRANT chain (role_basic -> role_om -> ... -> role_admin), so a new
	-- role shows up as soon as it exists in sys_role and the user is a member of it.
	-- Addon rows (source other than core) are kept only when that schema is installed.
	WITH roles AS (
		SELECT r.id,
			COALESCE(NULLIF(r.context, ''), regexp_replace(r.id, '^role_', '')) AS grp,
			count(o.id) AS ord
		FROM sys_role r
		JOIN pg_roles pr ON pr.rolname = r.id
		LEFT JOIN sys_role o ON o.id <> r.id AND pg_has_role(r.id, o.id, 'member')
		WHERE pg_has_role(current_user, pr.oid, 'member')
		GROUP BY r.id, r.context
	), processes AS (
		SELECT ro.grp, min(ro.ord) AS ord,
			json_agg(json_build_object(
				'id', t.id,
				'alias', t.alias,
				'functionname', f.function_name
			) ORDER BY t.alias) AS fields
		FROM roles ro
		JOIN v_sys_function f ON f.sys_role = ro.id
		JOIN v_config_toolbox t ON t.id = f.id
		WHERE t.active IS TRUE
			AND t.alias ILIKE '%' || v_filter || '%'
			AND (f.project_type = v_projectype OR f.project_type = 'utils')
			AND v_device = ANY(t.device)
			AND (
				COALESCE(NULLIF(btrim(f.source), ''), 'core') = 'core'
				OR EXISTS (
					SELECT 1 FROM information_schema.schemata s
					WHERE s.schema_name = f.source
				)
			)
		GROUP BY ro.grp
	), reports AS (
		SELECT ro.grp, min(ro.ord) AS ord,
			json_agg(json_build_object(
				'id', rep.id,
				'alias', rep.alias,
				'addparam', rep.addparam
			) ORDER BY rep.id) AS fields
		FROM roles ro
		JOIN v_config_report rep ON rep.sys_role = ro.id
		WHERE rep.active IS TRUE
			AND rep.alias ILIKE '%' || v_filter || '%'
			AND v_device = ANY(rep.device)
		GROUP BY ro.grp
	)
	SELECT
		COALESCE((SELECT json_object_agg(grp, fields ORDER BY ord, grp) FROM processes), '{}'::json),
		COALESCE((SELECT json_object_agg(grp, fields ORDER BY ord, grp) FROM reports), '{}'::json)
	INTO v_process, v_reports;

	v_return := json_build_object(
		'status', 'Accepted',
		'message', json_build_object('level', 1, 'text', 'Process done successfully'),
		'version', v_version,
		'body', json_build_object(
			'form', '{}'::json,
			'feature', '{}'::json,
			'data', json_build_object(
				'processes', json_build_object('fields', v_process),
				'reports', json_build_object('fields', v_reports)
			)
		)
	);

	RETURN v_return;

	-- Exception handling
	EXCEPTION WHEN OTHERS THEN
	GET STACKED DIAGNOSTICS v_errcontext = pg_exception_context;
	RETURN json_build_object('status', 'Failed','NOSQLERR', SQLERRM, 'message', json_build_object('level', right(SQLSTATE, 1), 'text', SQLERRM), 'version', v_version, 'SQLSTATE', SQLSTATE, 'MSGERR', (v_msgerr::json ->> 'MSGERR'))::json;

END;
$function$
;
