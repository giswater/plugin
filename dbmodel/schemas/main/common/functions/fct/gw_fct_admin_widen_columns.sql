/*
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
*/

--FUNCTION CODE: 3590

DROP FUNCTION IF EXISTS SCHEMA_NAME.gw_fct_admin_widen_columns(json);
CREATE OR REPLACE FUNCTION SCHEMA_NAME.gw_fct_admin_widen_columns(p_data json) RETURNS json AS
$BODY$

/*
SELECT SCHEMA_NAME.gw_fct_admin_widen_columns($${"data":{"onBlocked":"raise", "columns":[
	{"table":"plan_price", "column":"id", "dataType":"varchar(30)"},
	{"table":"doc_x_visit", "column":"visit_id", "dataType":"int8"},
	{"table":"ext_streetaxis", "column":"type", "dataType":"varchar(20)", "optional":true}]}}$$);

Widens columns of tables in this schema: varchar(n) to a longer varchar(n) or text, int2 to int4,
int2/int4 to int8. A column that is already as wide is left alone, so the call can be repeated.
A narrowing or any other type change raises.

Views in this schema that read the columns, directly or through other views, are dropped and
recreated from pg_get_viewdef, so a view edited in the project comes back as it is now. Reloptions,
owner, comments, column comments, grants, column grants, column defaults, triggers, rules and
policies of those views are put back. Triggers and policies that reference the columns are dropped
and recreated around the ALTER. No CASCADE.

Anything else that depends on the columns or on those views (a view in another schema, a
materialized view, a function, a generated column) is a blocker. onBlocked "raise" (default) raises
and the transaction rolls back; "skip" returns status "Skipped" with the blockers and changes nothing.
"optional": true skips a column whose table or column does not exist, instead of raising.
*/

DECLARE

	v_schema text := 'SCHEMA_NAME';
	v_on_blocked text;
	v_item json;
	v_table text;
	v_column text;
	v_type text;
	v_optional boolean;
	v_relid oid;
	v_relkind char;
	v_typid oid;
	v_typmod integer;
	v_kind text;
	v_len integer;
	v_todo boolean;
	v_view text;
	v_order text[] := ARRAY[]::text[];
	v_def text;
	v_opts text[];
	v_comment text;
	v_sql text;
	v_inserted integer;
	v_left text;
	v_blockers text;
	v_widened text[];
	rec record;
	i integer;

BEGIN

	SET search_path = "SCHEMA_NAME", public;

	v_on_blocked := coalesce(lower(p_data->'data'->>'onBlocked'), 'raise');
	IF v_on_blocked NOT IN ('raise', 'skip') THEN
		RAISE EXCEPTION 'onBlocked must be raise or skip, not %', v_on_blocked;
	END IF;

	DROP TABLE IF EXISTS _gw_widen_cols;
	DROP TABLE IF EXISTS _gw_widen_views;
	DROP TABLE IF EXISTS _gw_widen_grants;
	DROP TABLE IF EXISTS _gw_widen_col_comments;
	DROP TABLE IF EXISTS _gw_widen_extra;
	DROP TABLE IF EXISTS _gw_widen_objs;

	CREATE TEMP TABLE _gw_widen_cols (
		relid oid NOT NULL,
		table_name text NOT NULL,
		column_name text NOT NULL,
		attnum int2 NOT NULL,
		data_type text NOT NULL,
		PRIMARY KEY (relid, attnum)
	);

	FOR v_item IN SELECT json_array_elements(p_data->'data'->'columns') LOOP
		v_table := v_item->>'table';
		v_column := v_item->>'column';
		v_type := lower(regexp_replace(v_item->>'dataType', '\s+', '', 'g'));
		v_optional := coalesce((v_item->>'optional')::boolean, false);

		IF v_table IS NULL OR v_column IS NULL OR v_type IS NULL THEN
			RAISE EXCEPTION 'each column needs table, column and dataType: %', v_item;
		END IF;

		v_relid := NULL;
		v_relkind := NULL;
		v_typid := NULL;
		SELECT c.oid, c.relkind INTO v_relid, v_relkind
		FROM pg_class c
		JOIN pg_namespace n ON n.oid = c.relnamespace
		WHERE n.nspname = v_schema AND c.relname = v_table;

		IF v_relid IS NOT NULL AND v_relkind IN ('r', 'p') THEN
			SELECT a.atttypid, a.atttypmod INTO v_typid, v_typmod
			FROM pg_attribute a
			WHERE a.attrelid = v_relid AND a.attname = v_column AND a.attnum > 0 AND NOT a.attisdropped;
		END IF;

		IF v_typid IS NULL THEN
			IF v_optional THEN
				RAISE NOTICE 'gw_fct_admin_widen_columns: %.% is not a table column, skipped', v_table, v_column;
				CONTINUE;
			END IF;
			RAISE EXCEPTION 'column %.%.% does not exist or is not on a table', v_schema, v_table, v_column;
		END IF;

		IF v_type ~ '^(varchar|charactervarying)\(\d+\)$' THEN
			v_kind := 'varchar';
			v_len := substring(v_type FROM '\((\d+)\)')::integer;
			v_type := 'varchar(' || v_len || ')';
		ELSIF v_type = 'text' THEN
			v_kind := 'text';
		ELSIF v_type IN ('int8', 'bigint') THEN
			v_kind := 'int8';
			v_type := 'int8';
		ELSIF v_type IN ('int4', 'integer') THEN
			v_kind := 'int4';
			v_type := 'int4';
		ELSE
			RAISE EXCEPTION 'dataType % is not supported for %.%', v_item->>'dataType', v_table, v_column;
		END IF;

		v_todo := CASE
			WHEN v_kind = 'varchar' AND v_typid = 'varchar'::regtype THEN v_typmod <> -1 AND v_typmod - 4 < v_len
			WHEN v_kind = 'varchar' AND v_typid = 'text'::regtype THEN false
			WHEN v_kind = 'text' AND v_typid = 'varchar'::regtype THEN true
			WHEN v_kind = 'text' AND v_typid = 'text'::regtype THEN false
			WHEN v_kind = 'int8' AND v_typid IN ('int2'::regtype, 'int4'::regtype) THEN true
			WHEN v_kind = 'int8' AND v_typid = 'int8'::regtype THEN false
			WHEN v_kind = 'int4' AND v_typid = 'int2'::regtype THEN true
			WHEN v_kind = 'int4' AND v_typid IN ('int4'::regtype, 'int8'::regtype) THEN false
		END;
		IF v_todo IS NULL THEN
			RAISE EXCEPTION 'cannot widen %.% from % to %', v_table, v_column, format_type(v_typid, v_typmod), v_type;
		END IF;

		IF v_todo THEN
			INSERT INTO _gw_widen_cols (relid, table_name, column_name, attnum, data_type)
			SELECT v_relid, v_table, v_column, a.attnum, v_type
			FROM pg_attribute a
			WHERE a.attrelid = v_relid AND a.attname = v_column
			ON CONFLICT (relid, attnum) DO UPDATE SET data_type = EXCLUDED.data_type;
		END IF;
	END LOOP;

	IF NOT EXISTS (SELECT 1 FROM _gw_widen_cols) THEN
		DROP TABLE _gw_widen_cols;
		RETURN json_build_object('status', 'Accepted', 'widened', json_build_array());
	END IF;

	CREATE TEMP TABLE _gw_widen_views (
		view_name text PRIMARY KEY,
		view_def text NOT NULL,
		reloptions text[],
		owner_name text,
		view_comment text,
		pending boolean NOT NULL DEFAULT true
	);
	CREATE TEMP TABLE _gw_widen_grants (
		view_name text NOT NULL,
		col_name text,
		grantee text NOT NULL,
		privilege_type text NOT NULL,
		is_grantable boolean NOT NULL
	);
	CREATE TEMP TABLE _gw_widen_col_comments (
		view_name text NOT NULL,
		col_name text NOT NULL,
		col_comment text NOT NULL
	);
	CREATE TEMP TABLE _gw_widen_extra (
		view_name text NOT NULL,
		def text NOT NULL
	);
	CREATE TEMP TABLE _gw_widen_objs (
		label text NOT NULL,
		drop_sql text NOT NULL,
		create_sql text NOT NULL
	);

	-- views in this schema that read the columns
	INSERT INTO _gw_widen_views (view_name, view_def, reloptions, owner_name, view_comment)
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
	JOIN _gw_widen_cols w ON w.relid = d.refobjid AND w.attnum = d.refobjsubid
	WHERE d.refclassid = 'pg_class'::regclass
		AND d.deptype = 'n'
		AND cn.nspname = v_schema
		AND c.relkind = 'v'
		AND c.oid <> w.relid
	ORDER BY c.relname;

	-- and the views in this schema built on those views
	LOOP
		INSERT INTO _gw_widen_views (view_name, view_def, reloptions, owner_name, view_comment)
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
		JOIN _gw_widen_views known ON known.view_name = parent.relname
		WHERE d.deptype = 'n'
			AND cn.nspname = v_schema
			AND parent.relnamespace = cn.oid
			AND c.relkind = 'v'
			AND c.relname <> parent.relname
			AND NOT EXISTS (
				SELECT 1 FROM _gw_widen_views x WHERE x.view_name = c.relname
			)
		ORDER BY c.relname;
		GET DIAGNOSTICS v_inserted = ROW_COUNT;
		EXIT WHEN v_inserted = 0;
	END LOOP;

	SELECT string_agg(view_name, ', ' ORDER BY view_name) INTO v_left
	FROM _gw_widen_views
	WHERE btrim(view_def) = '';
	IF v_left IS NOT NULL THEN
		RAISE EXCEPTION 'empty view definition, columns were not widened: %', v_left;
	END IF;

	-- Anything that DROP VIEW / ALTER TYPE would refuse without CASCADE, except the views we
	-- rebuild, the triggers and policies we recreate, and the constraints, defaults, indexes and
	-- extended statistics that ALTER TYPE rebuilds by itself.
	SELECT string_agg(label, ', ' ORDER BY label) INTO v_blockers
	FROM (
		-- dependents of the views we drop
		SELECT DISTINCT pg_describe_object(d.classid, d.objid, d.objsubid) AS label
		FROM pg_depend d
		JOIN pg_class parent ON parent.oid = d.refobjid AND d.refclassid = 'pg_class'::regclass
		JOIN pg_namespace pn ON pn.oid = parent.relnamespace
		WHERE pn.nspname = v_schema
			AND parent.relname IN (SELECT view_name FROM _gw_widen_views)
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
						AND cv.relname IN (SELECT view_name FROM _gw_widen_views)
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
		-- dependents of the row type of the views we drop
		SELECT DISTINCT pg_describe_object(d.classid, d.objid, d.objsubid) AS label
		FROM pg_depend d
		JOIN pg_type ty ON ty.oid = d.refobjid AND d.refclassid = 'pg_type'::regclass
		JOIN pg_class parent ON parent.oid = ty.typrelid
		JOIN pg_namespace pn ON pn.oid = parent.relnamespace
		WHERE pn.nspname = v_schema
			AND parent.relname IN (SELECT view_name FROM _gw_widen_views)
			AND d.deptype IN ('n', 'p', 'e')
			AND (
				d.classid = 'pg_proc'::regclass
				OR (
					d.classid = 'pg_class'::regclass
					AND NOT EXISTS (
						SELECT 1 FROM pg_class other
						JOIN pg_namespace onn ON onn.oid = other.relnamespace
						WHERE other.oid = d.objid
							AND other.relkind = 'v'
							AND onn.nspname = v_schema
							AND other.relname IN (SELECT view_name FROM _gw_widen_views)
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
							AND cv.relname IN (SELECT view_name FROM _gw_widen_views)
					)
				)
			)
		UNION
		-- dependents of the columns themselves
		SELECT DISTINCT pg_describe_object(d.classid, d.objid, d.objsubid) AS label
		FROM pg_depend d
		JOIN _gw_widen_cols w ON w.relid = d.refobjid AND w.attnum = d.refobjsubid
		WHERE d.refclassid = 'pg_class'::regclass
			AND d.deptype IN ('n', 'p', 'e')
			AND d.classid NOT IN ('pg_constraint'::regclass, 'pg_attrdef'::regclass, 'pg_policy'::regclass, 'pg_trigger'::regclass, 'pg_statistic_ext'::regclass)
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
						AND cv.relname IN (SELECT view_name FROM _gw_widen_views)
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
		-- generated columns computed from the columns (recorded as auto dependencies)
		SELECT DISTINCT format('generated column %s.%s', ad.adrelid::regclass, ga.attname) AS label
		FROM pg_depend d
		JOIN _gw_widen_cols w ON w.relid = d.refobjid AND w.attnum = d.refobjsubid
		JOIN pg_attrdef ad ON ad.oid = d.objid
		JOIN pg_attribute ga ON ga.attrelid = ad.adrelid AND ga.attnum = ad.adnum
		WHERE d.classid = 'pg_attrdef'::regclass
			AND d.refclassid = 'pg_class'::regclass
			AND ga.attgenerated <> ''
			AND NOT (ad.adrelid = d.refobjid AND ad.adnum = d.refobjsubid)
	) blockers;

	IF v_blockers IS NOT NULL THEN
		IF v_on_blocked = 'skip' THEN
			RAISE NOTICE 'gw_fct_admin_widen_columns: skipped, these objects depend on the columns: %', v_blockers;
			DROP TABLE _gw_widen_cols;
			DROP TABLE _gw_widen_views;
			DROP TABLE _gw_widen_grants;
			DROP TABLE _gw_widen_col_comments;
			DROP TABLE _gw_widen_extra;
			DROP TABLE _gw_widen_objs;
			RETURN json_build_object('status', 'Skipped', 'blockers', v_blockers);
		END IF;
		RAISE EXCEPTION
			'columns were not widened. These objects depend on them and this update does not use DROP CASCADE: %',
			v_blockers;
	END IF;

	-- what goes away with the views
	INSERT INTO _gw_widen_grants (view_name, col_name, grantee, privilege_type, is_grantable)
	SELECT c.relname, NULL,
		CASE WHEN x.grantee = 0 THEN 'PUBLIC' ELSE pg_get_userbyid(x.grantee) END,
		x.privilege_type, x.is_grantable
	FROM pg_class c
	JOIN pg_namespace n ON n.oid = c.relnamespace
	JOIN _gw_widen_views v ON v.view_name = c.relname
	CROSS JOIN LATERAL aclexplode(c.relacl) AS x
	WHERE n.nspname = v_schema
		AND c.relacl IS NOT NULL;

	INSERT INTO _gw_widen_grants (view_name, col_name, grantee, privilege_type, is_grantable)
	SELECT c.relname, a.attname,
		CASE WHEN x.grantee = 0 THEN 'PUBLIC' ELSE pg_get_userbyid(x.grantee) END,
		x.privilege_type, x.is_grantable
	FROM pg_class c
	JOIN pg_namespace n ON n.oid = c.relnamespace
	JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
	JOIN _gw_widen_views v ON v.view_name = c.relname
	CROSS JOIN LATERAL aclexplode(a.attacl) AS x
	WHERE n.nspname = v_schema
		AND a.attacl IS NOT NULL;

	INSERT INTO _gw_widen_col_comments (view_name, col_name, col_comment)
	SELECT c.relname, a.attname, col_description(c.oid, a.attnum)
	FROM pg_class c
	JOIN pg_namespace n ON n.oid = c.relnamespace
	JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
	JOIN _gw_widen_views v ON v.view_name = c.relname
	WHERE n.nspname = v_schema
		AND col_description(c.oid, a.attnum) IS NOT NULL;

	INSERT INTO _gw_widen_extra (view_name, def)
	SELECT c.relname,
		'ALTER VIEW ' || quote_ident(n.nspname) || '.' || quote_ident(c.relname)
		|| ' ALTER COLUMN ' || quote_ident(a.attname)
		|| ' SET DEFAULT ' || pg_get_expr(ad.adbin, ad.adrelid)
	FROM pg_attrdef ad
	JOIN pg_class c ON c.oid = ad.adrelid
	JOIN pg_namespace n ON n.oid = c.relnamespace
	JOIN pg_attribute a ON a.attrelid = ad.adrelid AND a.attnum = ad.adnum
	JOIN _gw_widen_views v ON v.view_name = c.relname
	WHERE n.nspname = v_schema;

	INSERT INTO _gw_widen_extra (view_name, def)
	SELECT c.relname, pg_get_triggerdef(t.oid, true)
	FROM pg_trigger t
	JOIN pg_class c ON c.oid = t.tgrelid
	JOIN pg_namespace n ON n.oid = c.relnamespace
	JOIN _gw_widen_views v ON v.view_name = c.relname
	WHERE n.nspname = v_schema
		AND NOT t.tgisinternal;

	INSERT INTO _gw_widen_extra (view_name, def)
	SELECT c.relname, pg_get_ruledef(r.oid, true)
	FROM pg_rewrite r
	JOIN pg_class c ON c.oid = r.ev_class
	JOIN pg_namespace n ON n.oid = c.relnamespace
	JOIN _gw_widen_views v ON v.view_name = c.relname
	WHERE n.nspname = v_schema
		AND r.rulename <> '_RETURN';

	-- policies: on the views we drop, and anywhere a policy expression reads one of the columns
	FOR rec IN
		SELECT pol.oid, pol.polname, pol.polpermissive, pol.polcmd, pol.polroles,
			pol.polqual, pol.polwithcheck, pol.polrelid, n.nspname, c.relname,
			(v.view_name IS NOT NULL) AS on_view
		FROM pg_policy pol
		JOIN pg_class c ON c.oid = pol.polrelid
		JOIN pg_namespace n ON n.oid = c.relnamespace
		LEFT JOIN _gw_widen_views v ON v.view_name = c.relname AND n.nspname = v_schema
		WHERE v.view_name IS NOT NULL
			OR EXISTS (
				SELECT 1 FROM pg_depend d
				JOIN _gw_widen_cols w ON w.relid = d.refobjid AND w.attnum = d.refobjsubid
				WHERE d.classid = 'pg_policy'::regclass AND d.objid = pol.oid
					AND d.refclassid = 'pg_class'::regclass
			)
	LOOP
		v_sql := 'CREATE POLICY ' || quote_ident(rec.polname)
			|| ' ON ' || quote_ident(rec.nspname) || '.' || quote_ident(rec.relname)
			|| ' AS ' || CASE WHEN rec.polpermissive THEN 'PERMISSIVE' ELSE 'RESTRICTIVE' END
			|| ' FOR ' || CASE rec.polcmd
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
				FROM unnest(rec.polroles) AS u(role_id)
			), 'PUBLIC')
			|| CASE
				WHEN rec.polqual IS NOT NULL
				THEN ' USING (' || pg_get_expr(rec.polqual, rec.polrelid) || ')'
				ELSE ''
			END
			|| CASE
				WHEN rec.polwithcheck IS NOT NULL
				THEN ' WITH CHECK (' || pg_get_expr(rec.polwithcheck, rec.polrelid) || ')'
				ELSE ''
			END;

		IF rec.on_view THEN
			INSERT INTO _gw_widen_extra (view_name, def) VALUES (rec.relname, v_sql);
		ELSE
			INSERT INTO _gw_widen_objs (label, drop_sql, create_sql) VALUES (
				format('policy %s on %s.%s', rec.polname, rec.nspname, rec.relname),
				'DROP POLICY ' || quote_ident(rec.polname) || ' ON ' || quote_ident(rec.nspname) || '.' || quote_ident(rec.relname),
				v_sql
			);
		END IF;
	END LOOP;

	-- triggers whose UPDATE OF list or WHEN clause reads one of the columns
	INSERT INTO _gw_widen_objs (label, drop_sql, create_sql)
	SELECT DISTINCT
		format('trigger %s on %s.%s', t.tgname, n.nspname, c.relname),
		'DROP TRIGGER ' || quote_ident(t.tgname) || ' ON ' || quote_ident(n.nspname) || '.' || quote_ident(c.relname),
		pg_get_triggerdef(t.oid, true)
	FROM pg_trigger t
	JOIN pg_class c ON c.oid = t.tgrelid
	JOIN pg_namespace n ON n.oid = c.relnamespace
	JOIN pg_depend d ON d.classid = 'pg_trigger'::regclass AND d.objid = t.oid AND d.refclassid = 'pg_class'::regclass
	JOIN _gw_widen_cols w ON w.relid = d.refobjid AND w.attnum = d.refobjsubid
	WHERE NOT t.tgisinternal;

	-- drop order: a view goes before the views it reads
	LOOP
		SELECT v.view_name INTO v_view
		FROM _gw_widen_views v
		WHERE v.pending
			AND NOT EXISTS (
				SELECT 1
				FROM pg_depend d
				JOIN pg_rewrite rw ON rw.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
				JOIN pg_class c ON c.oid = rw.ev_class
				JOIN pg_class parent ON parent.oid = d.refobjid AND d.refclassid = 'pg_class'::regclass
				JOIN _gw_widen_views pending ON pending.view_name = c.relname AND pending.pending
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
		UPDATE _gw_widen_views SET pending = false WHERE view_name = v_view;
	END LOOP;

	SELECT string_agg(view_name, ', ' ORDER BY view_name) INTO v_left
	FROM _gw_widen_views
	WHERE pending;
	IF v_left IS NOT NULL THEN
		RAISE EXCEPTION 'circular view dependency, columns were not widened: %', v_left;
	END IF;

	IF coalesce(array_length(v_order, 1), 0) > 0 THEN
		FOREACH v_view IN ARRAY v_order LOOP
			EXECUTE 'DROP VIEW ' || quote_ident(v_schema) || '.' || quote_ident(v_view);
		END LOOP;
	END IF;

	FOR rec IN SELECT drop_sql FROM _gw_widen_objs LOOP
		EXECUTE rec.drop_sql;
	END LOOP;

	-- one ALTER per table; no USING, so a varchar typmod change does not rewrite the table
	FOR rec IN
		SELECT relid, table_name,
			string_agg('ALTER COLUMN ' || quote_ident(column_name) || ' TYPE ' || data_type, ', ' ORDER BY attnum) AS clauses,
			array_agg(table_name || '.' || column_name ORDER BY attnum) AS cols
		FROM _gw_widen_cols
		GROUP BY relid, table_name
		ORDER BY table_name
	LOOP
		EXECUTE 'ALTER TABLE ' || quote_ident(v_schema) || '.' || quote_ident(rec.table_name) || ' ' || rec.clauses;
		v_widened := coalesce(v_widened, ARRAY[]::text[]) || rec.cols;
	END LOOP;

	IF coalesce(array_length(v_order, 1), 0) > 0 THEN
		FOR i IN REVERSE array_length(v_order, 1) .. 1 LOOP
			v_view := v_order[i];
			SELECT view_def, reloptions, view_comment
			INTO v_def, v_opts, v_comment
			FROM _gw_widen_views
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
		FROM _gw_widen_col_comments
	LOOP
		EXECUTE 'COMMENT ON COLUMN ' || quote_ident(v_schema) || '.' || quote_ident(rec.view_name)
			|| '.' || quote_ident(rec.col_name) || ' IS ' || quote_literal(rec.col_comment);
	END LOOP;

	FOR rec IN
		SELECT view_name, col_name, grantee, privilege_type, is_grantable
		FROM _gw_widen_grants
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

	FOR rec IN SELECT def FROM _gw_widen_extra LOOP
		EXECUTE rec.def;
	END LOOP;

	FOR rec IN SELECT create_sql FROM _gw_widen_objs LOOP
		EXECUTE rec.create_sql;
	END LOOP;

	FOR rec IN
		SELECT view_name, owner_name
		FROM _gw_widen_views
		WHERE owner_name IS NOT NULL
			AND owner_name <> CURRENT_USER
	LOOP
		IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = rec.owner_name) THEN
			RAISE EXCEPTION 'view % is owned by %, which does not exist', rec.view_name, rec.owner_name;
		END IF;
		EXECUTE 'ALTER VIEW ' || quote_ident(v_schema) || '.' || quote_ident(rec.view_name)
			|| ' OWNER TO ' || quote_ident(rec.owner_name);
	END LOOP;

	DROP TABLE _gw_widen_cols;
	DROP TABLE _gw_widen_views;
	DROP TABLE _gw_widen_grants;
	DROP TABLE _gw_widen_col_comments;
	DROP TABLE _gw_widen_extra;
	DROP TABLE _gw_widen_objs;

	RETURN json_build_object('status', 'Accepted', 'widened', to_json(coalesce(v_widened, ARRAY[]::text[])),
		'views', coalesce(array_length(v_order, 1), 0));

END;
$BODY$
LANGUAGE plpgsql VOLATILE
COST 100;
