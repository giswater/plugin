/*
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
*/

--FUNCTION CODE: 2832

CREATE OR REPLACE FUNCTION "SCHEMA_NAME".gw_fct_getprofilevalues(p_data json)
RETURNS json AS
$BODY$

/*example
current petition from client:
SELECT SCHEMA_NAME.gw_fct_getprofilevalues($${"data":{"initNode":"6970", "endNode":"147", "linksDistance":5}}$$);
SELECT SCHEMA_NAME.gw_fct_getprofilevalues($${"data":{"initNode":"6970", "endNode":"147", "linksDistance":5}}$$);

SELECT SCHEMA_NAME.gw_fct_getprofilevalues($${"client":{}, "form":{}, "feature":{}, "data":{"initNode":"64", "endNode":"38", "linksDistance":1, "scale":{ "eh":1000, "ev":1000}}}$$);

-----------
further petitions from client:
SELECT SCHEMA_NAME.gw_fct_getprofilevalues($${"client":{},
	"data":{"initNode":"116", "endNode":"111", "composer":"mincutA4", "legendFactor":1, "linksDistance":1, "scale":{"scaleToFit":false, "eh":2000, "ev":500}, "papersize":{"id":0, "customDim":{"xdim":300, "ydim":200}},
		"ComposerTemplates":[{"ComposerTemplate":"mincutA4", "ComposerMap":[{"width":"179.0","height":"140.826","index":0, "name":"map0"},{"width":"77.729","height":"55.9066","index":1, "name":"map7"}]},
				     {"ComposerTemplate":"mincutA3","ComposerMap":[{"width":"53.44","height":"55.9066","index":0, "name":"map7"},{"width":"337.865","height":"275.914","index":1, "name":"map6"}]}]
				     }}$$);

SELECT SCHEMA_NAME.gw_fct_getprofilevalues($${"client":{},
	"data":{"initNode":"116", "endNode":"111", "composer":"mincutA4", "legendFactor":1, "linksDistance":1, "scale":{"scaleToFit":false, "eh":2000, "ev":500},"papersize":{"id":2, "customDim":{}},
		"ComposerTemplates":[{"ComposerTemplate":"mincutA4", "ComposerMap":[{"width":"179.0","height":"140.826","index":0, "name":"map0"},{"width":"77.729","height":"55.9066","index":1, "name":"map7"}]},
				     {"ComposerTemplate":"mincutA3","ComposerMap":[{"width":"53.44","height":"55.9066","index":0, "name":"map7"},{"width":"337.865","height":"275.914","index":1, "name":"map6"}]}]
				     }}$$);

 SELECT gw_fct_getprofilevalues($${"client":{"device":4, "infoType":1, "lang":"ES"}, "form":{}, "feature":{}, "data":{"filterFields":{}, "pageInfo":{}, "initNode":"64", "endNode":"38", "linksDistance":, "scale":{ "eh":1000, "ev":1000}}}$$);


-- fid: 222

Mains:
- surface_type	of nodes
	- TOP: Normal case, dimensions provided and node has representation on surface
	- BOTTOM: Node has not representation on surface (node_type WHERE isprofilesurface IS FALSE)
	- VNODES: vnodes, to represent only terrain
- data_type of nodes and arcs
	- nodes/vnodes: REAL, INTERPOLATED
	- arcs: SLOPE-REAL, SLOPE-ESTIMATED
	- REAL: Data is fullfilled on nodes (sys_top_elev, sys_elev, sys_ymax)
	- INTERPOLATED: When data is missed in some intermediate node, values are interpolated. Vnodes are automatic disabled

- profile works with user-friendly variables
	- Vnode min distance: Value to prevent on guitar when text is overlaped with another text

Is mandatory start-end nodes must have data, and must be profile_surface = true

*/

DECLARE

	v_init  integer;
	v_mid text;
	v_end text;
	v_nodes integer[];
	v_hs float;
	v_vs float;
	v_arc json;
	v_node json;
	v_terrain json;
	v_stylesheet json;
	v_version text;
	v_status text = 'Accepted';
	v_level integer = 3;
	v_message text = 'Profile done successfully';
	v_guitarlegend json;
	v_textarc text;
	v_textnode text;
	v_vdefault json;
	v_composer text;
	v_templates json;
	v_json json;
	v_project_type text;
	v_index integer;
	v_mapcomposer_name text;
	v_scaletofit boolean;
	v_array_width float[];
	v_scale text;
	v_extension json;
	v_vstext text;
	v_hstext text;
	v_legendfactor float;
	v_linksdistance float;
	v_arc_geom1 float;
	v_node_geom1 float;
	v_elevation float;
	v_distance float;
	v_compheight float;
	v_compwidth float;
	v_profheigtht float;
	v_profwidth float;
	v_error_context text;
	v_initv float;
	v_inith float;
	v_initpoint json;
	v_fid integer = 222;


	-- field variables to work with UD/WS
	-- temp_anl_arc
	v_cat_geom1 text;
	v_elev1 text;
	v_elev2 text;
	v_y1 text;
	v_y2 text;
	v_omunit_id text;
	--temp_anl_node
	v_ymax text;
	v_node_elev text;

	v_querytext text;
	v_papersize integer;
	v_count integer;
	object_rec record;
	v_vnode_status boolean;
	v_result json;
	v_result_line json;
	v_result_point json;
	v_result_polygon json;
	v_device integer;
	v_nonpriority_statetype text;
	v_cost_string text;
	v_last_dist float;
	v_last_id integer;
	v_last_surfacetype text;

	v_disconnected integer[];

BEGIN

	--  Search path
	SET search_path = "SCHEMA_NAME", public;

	-- get projectytpe
	SELECT project_type, giswater FROM sys_version ORDER BY id DESC LIMIT 1 INTO v_project_type, v_version;

	--  Get input data
	v_init = (p_data->>'data')::json->>'initNode';
	v_mid = (p_data->>'data')::json->>'midFeatures';
	v_end = (p_data->>'data')::json->>'endNode';
	v_hs = ((p_data->>'data')::json->>'scale')::json->>'eh';
	v_vs = ((p_data->>'data')::json->>'scale')::json->>'ev';
	v_scaletofit := ((p_data->>'data')::json->>'scale')::json->>'scaleToFit';
	v_legendfactor = (p_data->>'data')::json->>'legendFactor';
	v_linksdistance = (p_data->>'data')::json->>'linksDistance';
	v_composer := (p_data ->> 'data')::json->> 'composer';
	v_templates := (p_data ->> 'data')::json->> 'ComposerTemplates';
	v_papersize := ((p_data ->> 'data')::json->> 'papersize')::json->>'id';
	v_device := (p_data ->> 'client')::json->> 'device';

	-- get systemvalues
	SELECT value INTO v_guitarlegend FROM config_param_system WHERE parameter = 'om_profile_guitarlegend';
	SELECT value INTO v_stylesheet FROM config_param_user WHERE parameter = 'om_profile_stylesheet' AND cur_user = current_user;
	SELECT value::json->>'arc' INTO v_textarc FROM config_param_system WHERE parameter = 'om_profile_guitartext';
	SELECT value::json->>'node' INTO v_textnode FROM config_param_system WHERE parameter = 'om_profile_guitartext';
	SELECT value INTO v_vdefault FROM config_param_system WHERE parameter = 'om_profile_vdefault';
	SELECT value::json->>'vs' INTO v_vstext FROM config_param_system WHERE parameter = 'om_profile_guitarlegend';
  	SELECT value::json->>'hs' INTO v_hstext FROM config_param_system WHERE parameter = 'om_profile_guitarlegend';
  	SELECT (value::json->>'arc')::json->>'cat_geom1' INTO v_arc_geom1 FROM config_param_system WHERE parameter = 'om_profile_vdefault';
  	SELECT (value::json->>'node')::json->>'cat_geom1' INTO v_node_geom1 FROM config_param_system WHERE parameter = 'om_profile_vdefault';
  	SELECT (value::json->>'vnodeStatus') INTO v_vnode_status FROM config_param_system WHERE parameter = 'om_profile_vdefault';

	-- drop temporary tables
	DROP TABLE IF EXISTS temp_anl_arc;
	DROP TABLE IF EXISTS temp_anl_node;
	DROP TABLE IF EXISTS temp_vnode;
	DROP TABLE IF EXISTS temp_link;
	DROP TABLE IF EXISTS temp_pgr_dijkstra;

	CREATE TEMP TABLE temp_vnode (
		id serial NOT NULL,
		l1 integer,
		v1 integer,
		l2 integer,
		v2 integer,
		CONSTRAINT temp_vnode_pkey PRIMARY KEY (id)
	);

	CREATE TEMP TABLE temp_link(
		link_id integer NOT NULL,
		vnode_id integer,
		vnode_type text,
		feature_id integer,
		feature_type character varying(16),
		exit_id integer,
		exit_type character varying(16),
		state smallint,
		expl_id integer,
		sector_id integer,
		omzone_id integer,
		exit_topelev double precision,
		exit_elev double precision,
		the_geom geometry(LineString,SRID_VALUE),
		the_geom_endpoint geometry(Point,SRID_VALUE),
		flag boolean,
		CONSTRAINT temp_link_pkey PRIMARY KEY (link_id)
	);
	CREATE INDEX IF NOT EXISTS temp_link_exit_id_idx ON temp_link USING btree (exit_id);
	CREATE INDEX IF NOT EXISTS  temp_link_index ON temp_link USING gist (the_geom_endpoint);

	IF v_project_type = 'WS' THEN
		ALTER TABLE temp_link ADD COLUMN dma_id integer;
		ALTER TABLE temp_link ADD COLUMN supplyzone_id integer;
	END IF;

	CREATE TEMP TABLE temp_pgr_dijkstra(
		seq INTEGER NOT NULL,
		path_id INTEGER NOT NULL,
		path_seq INTEGER NOT NULL,
		start_vid INTEGER NULL,
		end_vid INTEGER NULL,
		node INTEGER NULL,
		edge INTEGER NULL,
		"cost" FLOAT8 NULL,
		agg_cost FLOAT8 NULL,
		route_agg_cost FLOAT8 NULL,
		CONSTRAINT temp_pgr_dijkstra_pkey PRIMARY KEY (seq)
	);
	CREATE INDEX IF NOT EXISTS temp_pgr_dijkstra_node_idx ON temp_pgr_dijkstra USING btree (node);
	CREATE INDEX IF NOT EXISTS temp_pgr_dijkstra_edge_idx ON temp_pgr_dijkstra USING btree (edge);

	CREATE TEMP TABLE temp_anl_arc (
		id serial PRIMARY KEY,
		arc_id integer,
		code text,
		reversed boolean,
		node_1 integer,
		node_2 integer,
		data_type text,
		arccat_id text,
		cat_geom1 numeric(12,4),
		length numeric(12,3),
		total_length numeric(12,3),
		slope numeric(12,4),
		z1 numeric(12,3),
		z2 numeric(12,3),
		y1 numeric(12,3),
		y2 numeric(12,3),
		elev1 numeric(12,3),
		elev2 numeric(12,3),
		expl_id integer,
		omunit_id integer,
		the_geom geometry(LineString, SRID_VALUE),
		descript text
	);
	CREATE INDEX IF NOT EXISTS temp_anl_arc_arc_id ON temp_anl_arc USING btree (arc_id);
	CREATE INDEX IF NOT EXISTS temp_anl_arc_node_1 ON temp_anl_arc USING btree (node_1);
	CREATE INDEX IF NOT EXISTS temp_anl_arc_node_2 ON temp_anl_arc USING btree (node_2);

	CREATE TEMP TABLE temp_anl_node (
		id serial PRIMARY KEY,
		node_id integer,
		code text,
		surface_type text,
		data_type text,
		feature_type text,
		nodecat_id text,
		top_elev numeric(12,3),
		ymax numeric(12,3),
		elev numeric(12,3),
		cat_geom1 numeric(12,4),
		arc_id integer,
		arc_distance numeric(12,3),
		total_distance numeric(12,3),
		expl_id integer,
		the_geom geometry(Point, SRID_VALUE),
		descript text
	);
	CREATE INDEX IF NOT EXISTS temp_anl_node_arc_id ON temp_anl_node USING btree (arc_id);
	CREATE INDEX IF NOT EXISTS temp_anl_node_index ON temp_anl_node USING gist (the_geom);
	CREATE INDEX IF NOT EXISTS temp_anl_node_node_id_index ON temp_anl_node USING btree (node_id);


	-- set value to v_linksdistance if null
	IF v_linksdistance IS NULL OR v_linksdistance < 0 THEN
		v_linksdistance = 0;
	END IF;

	SELECT json_extract_path_text(value::json,'state_type') INTO v_nonpriority_statetype
	FROM config_param_system WHERE parameter = 'om_profile_nonpriority_statetype';

	IF v_nonpriority_statetype IS NULL or v_nonpriority_statetype='' THEN
		 v_cost_string = 'st_length(a.the_geom)::numeric(12,2) / 2';
	ELSE
		v_cost_string := format(
			'CASE WHEN a.state_type = %s THEN -1 ELSE st_length(a.the_geom)::numeric(12,2) / 2 END',
			v_nonpriority_statetype::integer
		);
	END IF;

	-- Check start-end nodes
	IF v_project_type = 'UD' THEN
		IF (SELECT COUNT(*) FROM ve_node JOIN cat_feature_node ON node_type = id
			WHERE sys_elev IS NOT NULL AND sys_top_elev IS NOT NULL AND sys_ymax IS NOT NULL AND node_id = v_init) < 1
		THEN
			EXECUTE 'SELECT gw_fct_getmessage($${"client":{"device":4, "infoType":1, "lang":"ES"},"feature":{},
		    "data":{"message":"4466", "function":"2832", "parameters":{}, "fid":'||v_fid||', "criticity":"2",  "is_process":true}}$$)';
		END IF;
	END IF;

	IF v_level = 3 THEN

		v_nodes := ARRAY [v_init] || (SELECT array_agg(value::integer) FROM json_array_elements_text(v_mid::json)) || ARRAY [v_end::integer];

		SELECT COALESCE(array_agg(q.nid), '{}')
		INTO v_disconnected
		FROM (
			WITH via AS (
				SELECT unnest(v_nodes) AS nid
			)
			SELECT v.nid
			FROM via v
			WHERE NOT EXISTS (
				SELECT 1 
				FROM vf_node n 
				WHERE n.node_id = v.nid
			)
			AND NOT EXISTS (
				SELECT 1 
				FROM vf_arc a 
				WHERE v.nid = a.arc_id
			)
		) q;

		IF cardinality(v_disconnected) > 0 THEN
			EXECUTE 'SELECT gw_fct_getmessage($${"data":{"message":"4528", "function":"2832","parameters":{"v_disconnected":"'||array_to_string(v_disconnected, ',')||'"}, "is_process":true}}$$);';
		END IF;

		v_querytext := format($sql$
			SELECT
				a.arc_id * 2 AS id,
				a.node_1 AS source,
				a.arc_id AS target,
				(%s) AS cost
			FROM vf_arc va
			JOIN arc a ON va.arc_id = a.arc_id
			JOIN node n1 ON a.node_1 = n1.node_id
			UNION ALL
			SELECT
				a.arc_id * 2 + 1 AS id,
				a.node_2 AS source,
				a.arc_id AS target,
				(%s) AS cost
			FROM vf_arc va
			JOIN arc a ON va.arc_id = a.arc_id
			JOIN node n2 ON a.node_2 = n2.node_id
		$sql$, v_cost_string, v_cost_string);

		INSERT INTO temp_pgr_dijkstra (seq, path_id, path_seq, start_vid, end_vid, node, edge, cost, agg_cost, route_agg_cost)
		SELECT seq, path_id, path_seq, start_vid, end_vid, node, edge, cost, agg_cost, route_agg_cost
		FROM pgr_dijkstraVia (v_querytext, v_nodes, directed => FALSE, strict => TRUE, U_turn_on_edge => FALSE);

		-- insert nodes-arc on temp_anl_arc table
		-- filter edge = -1 marks intermediate nodes in dijkstra table
		IF v_project_type = 'UD' THEN
			v_cat_geom1 := 'ca.geom1';
			v_y1 := 'a.y1';
			v_y2 := 'a.y2';
			v_elev1 := 'COALESCE(a.custom_elev1, a.elev1)';
			v_elev2 := 'COALESCE(a.custom_elev2, a.elev2)';
			v_omunit_id := 'a.omunit_id';

		ELSIF v_project_type = 'WS' THEN
			v_cat_geom1 := 'ca.dnom::float * 0.001';
			v_y1 := 'NULL';
			v_y2 := 'NULL';
			v_elev1 := 'NULL';
			v_elev2 := 'NULL';
			v_omunit_id := 'NULL';

		END IF;

		EXECUTE format($sql$
			WITH dijkstra AS (
				SELECT
					seq,
					node,
					LAG(node) OVER (ORDER BY seq) AS pred,
					cost,
					route_agg_cost
				FROM temp_pgr_dijkstra
				WHERE edge <> -1
			)
			INSERT INTO temp_anl_arc (
				reversed,
				arc_id,
				code,
				node_1,
				node_2,
				arccat_id,
				length,
				expl_id,
				the_geom,
				total_length,
				cat_geom1,
				y1,
				y2,
				elev1,
				elev2,
				omunit_id
			)
			SELECT
				CASE WHEN d.pred = a.node_1 THEN false ELSE true END AS reversed,
				a.arc_id,
				a.code,
				a.node_1,
				a.node_2,
				a.arccat_id,
				st_length(a.the_geom)::numeric(12,2) AS length,
				a.expl_id,
				a.the_geom,
				d.cost + d.route_agg_cost AS total_length,
				%s AS cat_geom1,
				%s AS y1,
				%s AS y2,
				%s AS elev1,
				%s AS elev2,
				%s AS omunit_id
			FROM dijkstra d
			JOIN arc a ON d.node = a.arc_id
			JOIN cat_arc ca ON a.arccat_id = ca.id;
		$sql$,
			v_cat_geom1,
			v_y1,
			v_y2,
			v_elev1,
			v_elev2,
			v_omunit_id
		);

		-- orient arcs according to the profile path direction
		UPDATE temp_anl_arc SET
			node_1 = node_2,       node_2 = node_1,
			y1 = y2,               y2 = y1,
			elev1 = elev2,         elev2 = elev1,
			the_geom = ST_Reverse(the_geom)
		WHERE reversed;

		-- insert nodes-node on temp_anl_node table
		IF v_project_type = 'UD' THEN
			v_ymax := 'COALESCE(COALESCE(n.custom_top_elev, n.top_elev) - COALESCE(n.custom_elev, n.elev), n.ymax)';
			v_node_elev := 'COALESCE(n.custom_elev, n.elev)';

		ELSIF v_project_type = 'WS' THEN
			v_ymax := 'n.depth';
			v_node_elev := 'COALESCE(n.custom_top_elev, n.top_elev) - n.depth';

		END IF;

		-- filter edge = -1 marks intermediate nodes in dijkstra table
		EXECUTE format($sql$
			INSERT INTO temp_anl_node (
				node_id,
				code,
				surface_type,
				feature_type,
				nodecat_id,
				top_elev,
				ymax,
				elev,
				arc_id,
				arc_distance,
				total_distance,
				expl_id,
				the_geom
			)
			SELECT
				n.node_id,
				n.code,
				CASE WHEN cfn.isprofilesurface IS FALSE THEN 'BOTTOM' ELSE 'TOP' END AS surface_type,
				'NODE' AS feature_type,
				n.nodecat_id,
				COALESCE(n.custom_top_elev, n.top_elev) AS top_elev,
				%s AS ymax,
				%s AS elev,
				n.arc_id,
				0 AS arc_distance,
				d.route_agg_cost AS total_distance,
				n.expl_id,
				n.the_geom
			FROM temp_pgr_dijkstra d
			JOIN node n ON n.node_id = d.node
			JOIN cat_node cn ON n.nodecat_id = cn.id
			JOIN cat_feature_node cfn ON cn.node_type = cfn.id
			WHERE d.edge <> -1
			ORDER BY d.seq;
		$sql$,
			v_ymax,
			v_node_elev
		);

		-- UPDATE data_type 
		-- set data_typefor nodes with top_elev and elev values (nodes with no elevation data will be INTERPOLATED)
		UPDATE temp_anl_node SET
			data_type = CASE
				WHEN top_elev IS NOT NULL AND elev IS NOT NULL THEN 'REAL'
				ELSE 'INTERPOLATED'
			END;

		-- complete arc elevations, depths and real slope from real nodes (arcs already oriented)
		UPDATE temp_anl_arc t SET
			elev1 = COALESCE(t.elev1, n1.elev),
			elev2 = COALESCE(t.elev2, n2.elev),
			y1 = COALESCE(n1.top_elev - COALESCE(t.elev1, n1.elev), t.y1),
			y2 = COALESCE(n2.top_elev - COALESCE(t.elev2, n2.elev), t.y2),
			z1 = COALESCE(t.elev1, n1.elev) - n1.elev,
			z2 = COALESCE(t.elev2, n2.elev) - n2.elev,
			slope = ((COALESCE(t.elev1, n1.elev) - COALESCE(t.elev2, n2.elev))::double precision / NULLIF(st_length(t.the_geom), 0))::numeric(12,4)
		FROM temp_anl_node n1, temp_anl_node n2
		WHERE n1.node_id = t.node_1
		AND n2.node_id = t.node_2;

		-- set data_type for arcs (before interpolation)
		UPDATE temp_anl_arc SET 
			data_type = CASE
				WHEN slope IS NOT NULL THEN 'SLOPE-REAL'
				ELSE 'SLOPE-ESTIMATED'
			END;

		-- links are only generated for the arcs that have both nodes with real data
		SELECT count(*) INTO v_count
		FROM temp_anl_arc a
		JOIN temp_anl_node n1 ON a.node_1 = n1.node_id
		JOIN temp_anl_node n2 ON a.node_2 = n2.node_id
		WHERE n1.data_type = 'REAL' AND n2.data_type = 'REAL';

		IF v_linksdistance > 0 AND v_count > 0 and v_vnode_status IS NOT False THEN

			-- generate temp link table
			PERFORM gw_fct_linkexitgenerator(2);

			-- get vnode-connec/gully values
			INSERT INTO temp_anl_node (
				node_id,
				data_type,
				surface_type,
				feature_type,
				top_elev,
				elev,
				ymax,
				arc_id,
				arc_distance,
				total_distance
			)
			SELECT
				a.feature_id AS node_id,
				a.data_type,
				'VNODE' AS surface_type,
				a.feature_type,
				a.top_elev,
				a.elev,
				a.top_elev - a.elev AS ymax,
				a.arc_id,
				(a.length * a.locate)::numeric(12,3) AS arc_distance,
				(a.total_length - a.length + a.length * a.locate)::numeric(12,3) AS total_distance
			FROM (
				SELECT
					l.feature_id,
					CASE WHEN l.exit_topelev IS NOT NULL AND l.exit_elev IS NOT NULL THEN 'REAL'
					ELSE 'INTERPOLATED'
					END AS data_type,
					l.feature_type,
					COALESCE(l.exit_topelev, tn1.top_elev - p.locate * (tn1.top_elev - tn2.top_elev))::numeric(12,3) AS top_elev,
					COALESCE(l.exit_elev, ta.elev1 - p.locate * (ta.elev1 - ta.elev2))::numeric(12,3) AS elev,
					p.locate,
					ta.total_length,
					ta.length,
					ta.arc_id
				FROM temp_link l
				JOIN temp_anl_arc ta ON ta.arc_id = l.exit_id
				JOIN temp_anl_node tn1 ON tn1.node_id = ta.node_1
				JOIN temp_anl_node tn2 ON tn2.node_id = ta.node_2
				JOIN LATERAL (
					SELECT ST_LineLocatePoint(ta.the_geom, l.the_geom_endpoint) AS locate
				) p ON TRUE
				WHERE tn1.data_type = 'REAL' AND tn2.data_type = 'REAL'
				AND l.link_id = l.vnode_id
			) a;

			-- delete links overlaped with nodes using the user's parameter
			-- initNode
			SELECT id, surface_type, 0
			INTO v_last_id, v_last_surfacetype, v_last_dist
			FROM temp_anl_node
			WHERE total_distance = 0;

			-- start with the second id from temp_anl_node
			FOR object_rec IN
				SELECT id, surface_type, total_distance
				FROM temp_anl_node
				WHERE total_distance > 0
				ORDER BY total_distance, id
			LOOP
				IF object_rec.surface_type = 'VNODE' THEN
					IF object_rec.total_distance < (v_last_dist + v_linksdistance) THEN
						DELETE FROM temp_anl_node WHERE id = object_rec.id;
					ELSE
						v_last_id := object_rec.id;
						v_last_surfacetype:= object_rec.surface_type;
						v_last_dist := object_rec.total_distance;
					END IF;
				ELSE -- object_rec.id - NODE REAL
					IF v_last_surfacetype = 'VNODE' AND v_last_dist > (object_rec.total_distance - v_linksdistance) THEN
						DELETE FROM temp_anl_node WHERE id = v_last_id;
					END IF;
					v_last_id := object_rec.id;
					v_last_surfacetype:= object_rec.surface_type;
					v_last_dist := object_rec.total_distance;
				END IF;
			END LOOP;

			-- UPDATE code FOR nodes with connec/gully code values
			UPDATE temp_anl_node n SET code = c.code, nodecat_id = c.conneccat_id, expl_id = c.expl_id, the_geom = c.the_geom
			FROM connec c
			WHERE c.connec_id = n.node_id;

			IF v_project_type = 'UD' THEN
				UPDATE temp_anl_node n SET code = g.code, nodecat_id = g.gullycat_id, expl_id = g.expl_id, the_geom = g.the_geom
				FROM gully g
				WHERE g.gully_id = n.node_id;
			END IF;

		ELSIF v_linksdistance > 0 AND v_count = 0 THEN
			v_level = 3;
			v_message = 'Profile done, but during the execution vnode information have been disabled because only is possible to interpolate missed data on intermediate nodes, but not vnodes.';
		END IF;

		-- update arc descript from guitar config
		EXECUTE format($sql$
			UPDATE temp_anl_arc t
			SET descript = row_to_json(r)::text
			FROM (%s) r
			WHERE r.arc_id = t.arc_id
		$sql$, v_textarc);

		-- delete keys that are always set from profile table
		UPDATE temp_anl_arc SET descript = gw_fct_json_object_delete_keys(descript::json, 'arc_id', 'elev1', 'elev2', 'y1', 'y2', 'z1', 'z2', 'slope', 'length', 'total_length')::text;

		-- append mandatory values from profile table (slope shown in the real arc direction)
		UPDATE temp_anl_arc SET descript =
			CASE WHEN descript IS NULL OR descript = '{}' THEN '{' ELSE left(descript, -1) || ', ' END
			|| substr(json_build_object(
				'elev1', COALESCE(to_json(elev1::float8), to_json('None'::text)),
				'elev2', COALESCE(to_json(elev2::float8), to_json('None'::text)),
				'y1', COALESCE(to_json(y1::float8), to_json('None'::text)),
				'y2', COALESCE(to_json(y2::float8), to_json('None'::text)),
				'z1', COALESCE(to_json(z1::float8), to_json('None'::text)),
				'z2', COALESCE(to_json(z2::float8), to_json('None'::text)),
				'slope', COALESCE(to_json((CASE WHEN reversed THEN -slope ELSE slope END)::float8), to_json('None'::text)),
				'length', length,
				'total_length', total_length
			)::text, 2);

		-- update node descript from guitar config
		EXECUTE format($sql$
			UPDATE temp_anl_node t
			SET descript = row_to_json(r)::text
			FROM (%s) r
			WHERE r.node_id = t.node_id
		$sql$, v_textnode);

		-- delete keys that are always set from profile table
		UPDATE temp_anl_node SET descript = gw_fct_json_object_delete_keys(descript::json, 'node_id', 'code', 'top_elev', 'ymax', 'elev', 'total_distance')::text;

		-- append mandatory values from profile table
		UPDATE temp_anl_node SET descript =
			CASE WHEN descript IS NULL OR descript = '{}' THEN '{' ELSE left(descript, -1) || ', ' END
			|| substr(json_build_object(
				'code', COALESCE(code, node_id::varchar),
				'top_elev', COALESCE(to_json(top_elev::float8), to_json('None'::text)),
				'ymax', COALESCE(to_json(ymax::float8), to_json('None'::text)),
				'elev', COALESCE(to_json(elev::float8), to_json('None'::text)),
				'total_distance', total_distance
			)::text, 2);

		-- update node table setting default values
		UPDATE temp_anl_arc SET cat_geom1 = v_arc_geom1 WHERE cat_geom1 IS NULL ;
		UPDATE temp_anl_node SET cat_geom1 = v_node_geom1 WHERE cat_geom1 IS NULL AND surface_type IS DISTINCT FROM 'VNODE';

		-- update node table when node has not values and need to be interpolated
		-- (neighbours at positions -1/-2 and +1/+2, ordered by total_distance)
		WITH v AS (
			SELECT
				id,
				total_distance AS dist,
				LAG(total_distance, 1)  OVER w AS dist_p1,
				LAG(total_distance, 2)  OVER w AS dist_p2,
				LEAD(total_distance, 1) OVER w AS dist_n1,
				LEAD(total_distance, 2) OVER w AS dist_n2,
				LAG(top_elev, 1)  OVER w AS telev_p1,
				LAG(top_elev, 2)  OVER w AS telev_p2,
				LEAD(top_elev, 1) OVER w AS telev_n1,
				LEAD(top_elev, 2) OVER w AS telev_n2,
				LAG(elev, 1)  OVER w AS elev_p1,
				LAG(elev, 2)  OVER w AS elev_p2,
				LEAD(elev, 1) OVER w AS elev_n1,
				LEAD(elev, 2) OVER w AS elev_n2
			FROM temp_anl_node
			WHERE surface_type != 'VNODE'
			WINDOW w AS (ORDER BY total_distance, id)
		)
		UPDATE temp_anl_node n SET
			top_elev = COALESCE(n.top_elev, (CASE
				WHEN v.telev_n1 IS NOT NULL AND v.telev_p1 IS NOT NULL THEN v.telev_p1 + (v.dist - v.dist_p1) * (v.telev_n1 - v.telev_p1) / (v.dist_n1 - v.dist_p1)
				WHEN v.telev_n1 IS NOT NULL AND v.telev_p2 IS NOT NULL THEN v.telev_p2 + (v.dist - v.dist_p2) * (v.telev_n1 - v.telev_p2) / (v.dist_n1 - v.dist_p2)
				WHEN v.telev_n2 IS NOT NULL AND v.telev_p1 IS NOT NULL THEN v.telev_p1 + (v.dist - v.dist_p1) * (v.telev_n2 - v.telev_p1) / (v.dist_n2 - v.dist_p1)
				WHEN v.telev_n2 IS NOT NULL AND v.telev_p2 IS NOT NULL THEN v.telev_p2 + (v.dist - v.dist_p2) * (v.telev_n2 - v.telev_p2) / (v.dist_n2 - v.dist_p2)
			END)::numeric(12,3)),
			elev = COALESCE(n.elev, (CASE
				WHEN v.elev_n1 IS NOT NULL AND v.elev_p1 IS NOT NULL THEN v.elev_p1 + (v.dist - v.dist_p1) * (v.elev_n1 - v.elev_p1) / (v.dist_n1 - v.dist_p1)
				WHEN v.elev_n1 IS NOT NULL AND v.elev_p2 IS NOT NULL THEN v.elev_p2 + (v.dist - v.dist_p2) * (v.elev_n1 - v.elev_p2) / (v.dist_n1 - v.dist_p2)
				WHEN v.elev_n2 IS NOT NULL AND v.elev_p1 IS NOT NULL THEN v.elev_p1 + (v.dist - v.dist_p1) * (v.elev_n2 - v.elev_p1) / (v.dist_n2 - v.dist_p1)
				WHEN v.elev_n2 IS NOT NULL AND v.elev_p2 IS NOT NULL THEN v.elev_p2 + (v.dist - v.dist_p2) * (v.elev_n2 - v.elev_p2) / (v.dist_n2 - v.dist_p2)
			END)::numeric(12,3))
		FROM v
		WHERE v.id = n.id
		AND (n.top_elev IS NULL OR n.elev IS NULL);

		-- values that could not be interpolated (more than two consecutive missing)
		IF EXISTS (SELECT 1 FROM temp_anl_node WHERE top_elev IS NULL OR elev IS NULL) THEN
			v_level = 2;
			v_message = 'Interpolation tool it is designed to interpolate with data missed maximun at two consecutives nodes. Please check your data!';
			v_status = 'Failed';
		END IF;

		-- update ymax for interpolated nodes with top_elev and elev values
		UPDATE temp_anl_node SET
			ymax = top_elev - elev
		WHERE data_type = 'INTERPOLATED' AND surface_type != 'VNODE';

		-- complete estimated arcs from interpolated nodes (same logic as ve_arc)
		UPDATE temp_anl_arc t SET
			elev1 = COALESCE(t.elev1, n1.elev),
			elev2 = COALESCE(t.elev2, n2.elev),
			y1 = COALESCE(n1.top_elev - COALESCE(t.elev1, n1.elev), t.y1),
			y2 = COALESCE(n2.top_elev - COALESCE(t.elev2, n2.elev), t.y2),
			z1 = COALESCE(COALESCE(t.elev1, n1.elev) - n1.elev, 0),
			z2 = COALESCE(COALESCE(t.elev2, n2.elev) - n2.elev, 0),
			slope = ((COALESCE(t.elev1, n1.elev) - COALESCE(t.elev2, n2.elev))::double precision / NULLIF(st_length(t.the_geom), 0))::numeric(12,4)
		FROM temp_anl_node n1, temp_anl_node n2
		WHERE n1.node_id = t.node_1
		AND n2.node_id = t.node_2
		AND t.data_type = 'SLOPE-ESTIMATED';

		-- calculate the layers before the scale
		-- use SELECT DISTINCT because arc_id or node_id can appear multiple times
		-- when the route traverses the same element in both directions
		SELECT jsonb_build_object(
			'type', 'FeatureCollection',
			'layerName', 'Profile line',
			'features', COALESCE(jsonb_agg(features.feature), '[]'::jsonb)
		) INTO v_result
		FROM (
			SELECT jsonb_build_object(
				'type', 'Feature',
				'geometry', ST_AsGeoJSON(ST_Transform(the_geom, 4326))::jsonb,
				'properties', to_jsonb(row) - 'the_geom'
			) AS feature
			FROM (
				SELECT DISTINCT
					arc_id AS feature_id,
					arccat_id AS featurecat_id,
					'ARC' AS feature_type,
					data_type,
					cat_geom1,
					elev1,
					elev2,
					y1,
					y2,
					z1,
					z2,
					CASE WHEN reversed THEN -slope ELSE slope END AS slope,
					length,
					total_length,
					NULLIF(descript, '') AS descript,
					expl_id,
					the_geom
				FROM temp_anl_arc
				UNION ALL
				SELECT DISTINCT
					l.link_id AS feature_id,
					l.linkcat_id AS featurecat_id,
					'LINK' AS feature_type,
					n.data_type,
					NULL::numeric AS cat_geom1,
					NULL::numeric AS elev1,
					n.elev AS elev2,
					NULL::numeric AS y1,
					n.ymax AS y2,
					NULL::numeric AS z1,
					0::numeric AS z2,
					NULL::numeric AS slope,
					st_length(l.the_geom)::numeric(12,2) AS length,
					NULL::numeric AS total_length,
					NULL::text AS descript,
					l.expl_id,
					l.the_geom
				FROM temp_anl_node n
				JOIN temp_link tl ON tl.feature_id = n.node_id
				JOIN link l ON l.link_id = tl.link_id
			) row
		) features;

		v_result_line = v_result;

		SELECT jsonb_build_object(
			'type', 'FeatureCollection',
			'layerName', 'Profile point',
			'features', COALESCE(jsonb_agg(features.feature), '[]'::jsonb)
		) INTO v_result
		FROM (
			SELECT jsonb_build_object(
				'type', 'Feature',
				'geometry', ST_AsGeoJSON(ST_Transform(the_geom, 4326))::jsonb,
				'properties', to_jsonb(row) - 'the_geom'
			) AS feature
			FROM (
				SELECT DISTINCT
					node_id AS feature_id,
					nodecat_id AS featurecat_id,
					data_type,
					surface_type,
					feature_type,
					NULLIF(descript, '') AS descript,
					expl_id,
					the_geom,
					top_elev,
					ymax,
					elev,
					cat_geom1,
					arc_id,
					arc_distance,
					total_distance
				FROM temp_anl_node
			) row
		) features;

		v_result_point = v_result;

		-- get profile dimensions
		EXECUTE 'SELECT max(top_elev)-min(elev) FROM temp_anl_node '
		INTO v_elevation;
		v_distance = (SELECT max(total_distance) FROM temp_anl_node);

		-- get leaflet dimensions
		v_profheigtht = 1000*v_elevation/v_vs + v_legendfactor*50 + 10;
		v_profwidth = 1000*v_distance/v_hs + v_legendfactor*20 + 10; -- profile + guitar + margin

		-- get portrait extension
		IF v_composer !='' THEN
			SELECT * INTO v_json FROM json_array_elements(v_templates) AS a WHERE a->>'ComposerTemplate' = v_composer;

			-- select map with maximum width
			SELECT array_agg(a->>'width') INTO v_array_width FROM json_array_elements( v_json ->'ComposerMap') AS a;
			SELECT max (a) INTO v_compwidth FROM unnest(v_array_width) AS a;
			SELECT a->>'name' INTO v_mapcomposer_name FROM json_array_elements( v_json ->'ComposerMap') AS a WHERE (a->>'width')::float = v_compwidth::float;
			SELECT a->>'height' INTO v_compheight FROM json_array_elements( v_json ->'ComposerMap') AS a WHERE a->>'name' = v_mapcomposer_name;
			SELECT a->>'index' INTO v_index FROM json_array_elements( v_json ->'ComposerMap') AS a WHERE a->>'name' = v_mapcomposer_name;

			IF v_scaletofit IS FALSE THEN
				IF v_compheight < v_profheigtht THEN
					v_level = 2;
					v_message = 'Profile too large. You need to modify the vertical scale or change the composer';
					RETURN (concat('{"status":"Failed", "message":{"level":',v_level,', "text":"',v_message,'"}}')::json);
				END IF;
				IF v_compwidth < v_profwidth THEN
					v_level = 2;
					v_message = 'Profile too long. You need to modify the horitzontal scale or change the composer';
					RETURN (concat('{"status":"Failed", "message":{"level":',v_level,', "text":"',v_message,'"}}')::json);
				END IF;
			END IF;
		ELSE
			-- set values for v_compheight & v_compwidth
			v_compheight = v_profheigtht;
			v_compwidth = v_profwidth;
		END IF;

		-- get portrait extension
		IF v_papersize = 0 THEN
			v_compwidth = (((p_data ->> 'data')::json->> 'papersize')::json->>'customDim')::json->>'xdim';
			v_compheight = (((p_data ->> 'data')::json->> 'papersize')::json->>'customDim')::json->>'ydim';
		ELSE
			v_compwidth = (SELECT addparam->>'xdim' FROM om_typevalue WHERE typevalue = 'profile_papersize' AND id = v_papersize::text);
			v_compheight = (SELECT addparam->>'ydim' FROM om_typevalue WHERE typevalue = 'profile_papersize' AND id = v_papersize::text);
		END IF;

		-- check dimensions against scale
		IF v_scaletofit IS FALSE THEN
			IF v_compheight < v_profheigtht THEN
				v_level = 2;
				v_message = 'Profile too large. You need to modify the vertical scale or change the composer';
				RETURN (concat('{"status":"Failed", "message":{"level":',v_level,', "text":"',v_message,'"}}')::json);
			END IF;
			IF v_compwidth < v_profwidth THEN
				v_level = 2;
				v_message = 'Profile too long. You need to modify the horitzontal scale or change the composer';
				RETURN (concat('{"status":"Failed", "message":{"level":',v_level,', "text":"',v_message,'"}}')::json);
			END IF;
			-- calculate the init point to start to draw profile
			v_initv = (v_compheight - v_profheigtht)/2;
			v_inith = (v_compwidth - v_profwidth)/2;
		ELSE
			-- calculate scale
			v_vs = (1000*v_elevation)/(v_compheight - v_legendfactor*50 - 10);
			v_hs = (1000*v_distance)/(v_compwidth - v_legendfactor*20 - 10);

			-- calculate the init point to start to draw profile
			v_initv = v_legendfactor*50;
			v_inith = v_legendfactor*20;
		END IF;

		IF v_compwidth IS NOT NULL  and v_compheight IS NOT NULL AND v_inith IS NOT NULL  and v_initv IS NOT NULL
			AND v_hs IS NOT NULL  AND v_hstext IS NOT NULL  AND v_vs IS NOT NULL AND v_vstext IS NOT NULL THEN

			-- extension as composer (redundant to fit the image as is)
			v_extension = (concat('{"width":', v_compwidth,', "height":', v_compheight,'}'))::json;

			-- initpoint to start to draw profile
			v_initpoint = (concat('{"initx":', v_inith,', "inity":', v_initv,'}'))::json;

			-- scale text
			v_scale = concat('1:',v_hs, '(',v_hstext,') - 1:',v_vs,'(',v_vstext,')');

			-- update values using scale factor
			v_hs = 2000/v_hs;
			v_vs = 500/v_vs;
		ELSE
			v_vs = 1;
			v_hs= 1;
		END IF;

		-- vertical (v_vs): all elevations and depths; horizontal (v_hs): all distances
		UPDATE temp_anl_arc SET
			cat_geom1 = cat_geom1*v_vs,
			elev1 = elev1*v_vs, elev2 = elev2*v_vs,
			y1 = y1*v_vs, y2 = y2*v_vs,
			z1 = z1*v_vs, z2 = z2*v_vs,
			length = length*v_hs,
			total_length = total_length*v_hs;

		UPDATE temp_anl_node SET
			cat_geom1 = cat_geom1*v_vs,
			top_elev = top_elev*v_vs,
			elev = elev*v_vs,
			ymax = ymax*v_vs,
			total_distance = total_distance*v_hs,
			arc_distance = arc_distance*v_hs;

		-- recover values from temp table into response (filtering by spacing certain distance of length in order to not collapse profile)
		IF v_project_type = 'UD' THEN
			SELECT array_to_json(array_agg(row_to_json(row))) INTO v_arc
			FROM (SELECT arc_id, data_type, reversed, descript, cat_geom1, length, z1, z2, y1, y2, elev1, elev2, node_1, node_2, omunit_id FROM temp_anl_arc ORDER BY total_length) row;
		ELSE
			SELECT array_to_json(array_agg(row_to_json(row))) INTO v_arc
			FROM (SELECT arc_id, data_type, reversed, descript, cat_geom1, length, z1, z2, y1, y2, elev1, elev2, node_1, node_2 FROM temp_anl_arc ORDER BY total_length) row;
		END IF;

		SELECT array_to_json(array_agg(row_to_json(row))) INTO v_node
		FROM (
			SELECT DISTINCT node_id, surface_type, data_type, descript,
				cat_geom1, top_elev, elev, ymax, total_distance
			FROM temp_anl_node
			WHERE surface_type != 'VNODE'
			ORDER BY total_distance
		) row;

		SELECT array_to_json(array_agg(row_to_json(row))) INTO v_terrain
		FROM (
			SELECT
				row_number() OVER w AS rid,
				top_elev AS top_n1,
				LEAD(top_elev) OVER w AS top_n2,
				(LEAD(top_elev) OVER w - top_elev)::numeric(12,3) AS delta_y,
				LEAD(total_distance) OVER w - total_distance AS delta_x,
				total_distance AS total_x,
				descript AS label_n1,
				surface_type
			FROM temp_anl_node
			WINDOW w AS (ORDER BY total_distance, id)
			ORDER BY total_distance, id
		) row;

	END IF;

	IF v_arc IS NULL THEN
		EXECUTE 'SELECT gw_fct_getmessage($${"data":{"message":"4530", "function":"2832","parameters":null, "is_process":true}}$$);';
	END IF;

	-- control null values
	IF v_guitarlegend IS NULL THEN v_guitarlegend='{}'; END IF;
	IF v_stylesheet IS NULL THEN v_stylesheet='{}'; END IF;

	v_scale := COALESCE(v_scale, '{}');
	v_extension := COALESCE(v_extension, '{}');
	v_initpoint := COALESCE(v_initpoint, '{}');
	v_arc := COALESCE(v_arc, '{}');
	v_node := COALESCE(v_node, '{}');
	v_terrain := COALESCE(v_terrain, '{}');
	v_result_line := COALESCE(v_result_line, '{}');
	v_result_point := COALESCE(v_result_point, '{}');
	v_result_polygon = '{}';

	DROP TABLE IF EXISTS temp_anl_arc;
	DROP TABLE IF EXISTS temp_anl_node;
	DROP TABLE IF EXISTS temp_vnode;
	DROP TABLE IF EXISTS temp_link;
	DROP TABLE IF EXISTS temp_pgr_dijkstra;

	--  Return
	RETURN gw_fct_json_create_return(('{"status":"'||v_status||'", "message":{"level":'||v_level||', "text":"'||v_message||'"}, "version":"'||v_version||'"'||
               ',"body":{"form":{}'||
               ',"data":{"legend":'||v_guitarlegend||','||
			'"scale":"'||v_scale||'",'||
			'"extension":'||v_extension||','||
			'"initpoint":'||v_initpoint||','||
			'"stylesheet":'||v_stylesheet||','||
			'"node":'||v_node||','||
			'"terrain":'||v_terrain||','||
			'"arc":'||v_arc||','||
			'"point":'||v_result_point||','||
			'"line":'||v_result_line||','||
			'"polygon":'||v_result_polygon||'}}}')::json, 2832, null, null, null);

	--EXCEPTION WHEN OTHERS THEN
	GET STACKED DIAGNOSTICS v_error_context = PG_EXCEPTION_CONTEXT;
	RETURN json_build_object('status', 'Failed', 'NOSQLERR', SQLERRM, 'message', json_build_object('level', right(SQLSTATE, 1), 'text', SQLERRM), 'SQLSTATE', SQLSTATE, 'SQLCONTEXT', v_error_context)::json;

END;
$BODY$
  LANGUAGE plpgsql VOLATILE
  COST 100;