/*
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
*/

SET search_path = am, public, pg_catalog;

-- 4.18.0 added AM 4.17.0 and 4.17.1 after those versions were already stamped.
-- A 4.17.x AM upgrade therefore ran only 4.18.0, which is defensive and left
-- the schema on the pre-prefix tables. Replay the skipped files only when that
-- stale shape is still present. Each statement is EXECUTEd so later DDL can
-- see columns added earlier in the same catch-up.

DROP PROCEDURE IF EXISTS am.gw_tmp_4181_catchup();

CREATE PROCEDURE am.gw_tmp_4181_catchup()
LANGUAGE plpgsql
AS $am4181$
BEGIN
	EXECUTE $gwstmt1$
-- >>> replay 4.17.0
/*
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
*/

SET search_path = am, public, pg_catalog
$gwstmt1$;
	EXECUTE $gwstmt2$
-- Rename pre-prefix work tables (4.16 / early 4.17.0) → ws_*. Fresh installs already have ws_*.
DO $$
BEGIN
	IF to_regclass('am.arc_input') IS NOT NULL AND to_regclass('am.ws_arc_input') IS NULL THEN
		DROP VIEW IF EXISTS am.v_asset_arc_input CASCADE;
		DROP VIEW IF EXISTS am.v_asset_arc_output CASCADE;
		DROP VIEW IF EXISTS am.v_asset_arc_output_compare CASCADE;
		DROP VIEW IF EXISTS am.v_asset_arc_corporate CASCADE;
		DROP VIEW IF EXISTS am.v_asset_node_input CASCADE;
		DROP VIEW IF EXISTS am.v_asset_node_output CASCADE;
		DROP VIEW IF EXISTS am.v_asset_node_output_compare CASCADE;
		DROP VIEW IF EXISTS am.v_asset_node_corporate CASCADE;
		DROP VIEW IF EXISTS am.v_asset_link_input CASCADE;
		DROP VIEW IF EXISTS am.v_asset_link_output CASCADE;
		DROP VIEW IF EXISTS am.v_asset_link_output_compare CASCADE;
		DROP VIEW IF EXISTS am.v_asset_link_corporate CASCADE;
		ALTER TABLE am.arc_input RENAME TO ws_arc_input;
		ALTER TABLE am.arc_engine_sh RENAME TO ws_arc_engine_sh;
		ALTER TABLE am.arc_engine_wm RENAME TO ws_arc_engine_wm;
		ALTER TABLE am.arc_output RENAME TO ws_arc_output;
		IF to_regclass('am.node_input') IS NOT NULL THEN
			ALTER TABLE am.node_input RENAME TO ws_node_input;
			ALTER TABLE am.node_engine_wm RENAME TO ws_node_engine_wm;
			ALTER TABLE am.node_output RENAME TO ws_node_output;
		END IF;
		IF to_regclass('am.link_input') IS NOT NULL THEN
			ALTER TABLE am.link_input RENAME TO ws_link_input;
			ALTER TABLE am.link_engine_wm RENAME TO ws_link_engine_wm;
			ALTER TABLE am.link_output RENAME TO ws_link_output;
		END IF;
	END IF;
END $$
$gwstmt2$;
	EXECUTE $gwstmt3$
-- Stage 1: Mincut criticity + Stage 2: WS nodes (Weighted Method)

-- Stage 1: Mincut criticity (Weighted Method)

ALTER TABLE am.ws_arc_input
	ADD COLUMN IF NOT EXISTS mincut_customers integer,
	ADD COLUMN IF NOT EXISTS mincut_criticity numeric(4,2)
$gwstmt3$;
	EXECUTE $gwstmt4$
ALTER TABLE am.ws_arc_engine_wm
	ADD COLUMN IF NOT EXISTS mincut_customers integer,
	ADD COLUMN IF NOT EXISTS mincut_criticity numeric(4,2)
$gwstmt4$;
	EXECUTE $gwstmt5$
ALTER TABLE am.ws_arc_output
	ADD COLUMN IF NOT EXISTS mincut_customers integer,
	ADD COLUMN IF NOT EXISTS mincut_criticity numeric(4,2)
$gwstmt5$;
	EXECUTE $gwstmt6$
-- Stage 2: WS nodes Weighted Method

-- ws_arc_input: data quality bookkeeping fields
ALTER TABLE am.ws_arc_input
	ADD COLUMN IF NOT EXISTS data_quality integer,
	ADD COLUMN IF NOT EXISTS data_quality_obs varchar[]
$gwstmt6$;
	EXECUTE $gwstmt7$
-- cat_result: asset_type discriminator (ARC results keep their previous behaviour)
-- Undo accidental rename feature_type → asset_type if someone applied that draft
DO $$
BEGIN
	IF EXISTS (
		SELECT 1 FROM information_schema.columns
		WHERE table_schema = 'am' AND table_name = 'cat_result' AND column_name = 'feature_type'
	) AND NOT EXISTS (
		SELECT 1 FROM information_schema.columns
		WHERE table_schema = 'am' AND table_name = 'cat_result' AND column_name = 'asset_type'
	) THEN
		ALTER TABLE am.cat_result RENAME COLUMN feature_type TO asset_type;
	END IF;
END $$
$gwstmt7$;
	EXECUTE $gwstmt8$
ALTER TABLE am.cat_result
	ADD COLUMN IF NOT EXISTS asset_type varchar(10) DEFAULT 'ARC'
$gwstmt8$;
	EXECUTE $gwstmt9$
UPDATE am.cat_result SET asset_type = 'ARC' WHERE asset_type IS NULL
$gwstmt9$;
	EXECUTE $gwstmt10$
ALTER TABLE am.cat_result
	ADD COLUMN IF NOT EXISTS project_type varchar(2)
$gwstmt10$;
	EXECUTE $gwstmt11$
UPDATE am.cat_result SET project_type = 'WS' WHERE project_type IS NULL
$gwstmt11$;
	EXECUTE $gwstmt12$
ALTER TABLE am.cat_result
	ALTER COLUMN project_type SET DEFAULT 'WS',
	ALTER COLUMN project_type SET NOT NULL
$gwstmt12$;
	EXECUTE $gwstmt13$
ALTER TABLE am.cat_result DROP CONSTRAINT IF EXISTS cat_result_project_type_check
$gwstmt13$;
	EXECUTE $gwstmt14$
ALTER TABLE am.cat_result
	ADD CONSTRAINT cat_result_project_type_check CHECK (project_type = ANY (ARRAY['WS', 'UD']))
$gwstmt14$;
	EXECUTE $gwstmt15$
ALTER TABLE am.cat_result DROP CONSTRAINT IF EXISTS cat_result_link_ws_check
$gwstmt15$;
	EXECUTE $gwstmt16$
ALTER TABLE am.cat_result
	ADD CONSTRAINT cat_result_link_ws_check CHECK (asset_type IS DISTINCT FROM 'LINK' OR project_type = 'WS')
$gwstmt16$;
	EXECUTE $gwstmt17$
ALTER TABLE am.cat_result DROP CONSTRAINT IF EXISTS cat_result_result_name_key
$gwstmt17$;
	EXECUTE $gwstmt18$
ALTER TABLE am.cat_result DROP CONSTRAINT IF EXISTS cat_result_result_name_project_type_key
$gwstmt18$;
	EXECUTE $gwstmt19$
ALTER TABLE am.cat_result
	ADD CONSTRAINT cat_result_result_name_project_type_key UNIQUE (result_name, project_type)
$gwstmt19$;
	EXECUTE $gwstmt20$
ALTER TABLE am.cat_result
	ADD COLUMN IF NOT EXISTS nodecat_id character varying(30),
	ADD COLUMN IF NOT EXISTS node_type character varying(30)
$gwstmt20$;
	EXECUTE $gwstmt21$
-- Multiple node types selected in Features tab (comma-separated)
ALTER TABLE am.cat_result
	ALTER COLUMN node_type TYPE text
$gwstmt21$;
	EXECUTE $gwstmt22$
-- NODE result → optional linked ARC result (combined IVI / shared horizon)
ALTER TABLE am.cat_result
	ADD COLUMN IF NOT EXISTS linked_arc_result_id integer
$gwstmt22$;
	EXECUTE $gwstmt23$
ALTER TABLE am.cat_result DROP CONSTRAINT IF EXISTS cat_result_linked_arc_result_id_fkey
$gwstmt23$;
	EXECUTE $gwstmt24$
ALTER TABLE am.cat_result
	ADD CONSTRAINT cat_result_linked_arc_result_id_fkey
	FOREIGN KEY (linked_arc_result_id) REFERENCES am.cat_result (result_id) ON DELETE SET NULL
$gwstmt24$;
	EXECUTE $gwstmt25$
-- config_engine_def: asset_type becomes part of the primary key so ARC and NODE
-- parameters can share the same (parameter, method) name without clashing.
-- Older AM schemas do not have the NODE catalog yet; create it before scoping
-- shared catalog rows by parent project type.
CREATE TABLE IF NOT EXISTS am.config_nodecatalog_def (
	id serial PRIMARY KEY,
	nodecat_id varchar(30) NOT NULL,
	dnom numeric(12,2),
	cost_constr numeric(12,2),
	cost_repmain numeric(12,2),
	compliance integer,
	CONSTRAINT config_nodecatalog_def_nodecat_id UNIQUE (nodecat_id)
)
$gwstmt25$;
	EXECUTE $gwstmt26$
ALTER TABLE am.config_catalog_def ADD COLUMN IF NOT EXISTS project_type varchar(2) NOT NULL DEFAULT 'WS'
$gwstmt26$;
	EXECUTE $gwstmt27$
ALTER TABLE am.config_nodecatalog_def ADD COLUMN IF NOT EXISTS project_type varchar(2) NOT NULL DEFAULT 'WS'
$gwstmt27$;
	EXECUTE $gwstmt28$
ALTER TABLE am.config_material_def ADD COLUMN IF NOT EXISTS project_type varchar(2) NOT NULL DEFAULT 'WS'
$gwstmt28$;
	EXECUTE $gwstmt29$
ALTER TABLE am.config_catalog_def DROP CONSTRAINT IF EXISTS config_catalog_def_fk
$gwstmt29$;
	EXECUTE $gwstmt30$
ALTER TABLE am.config_catalog_def DROP CONSTRAINT IF EXISTS config_catalog_def_arccat_id
$gwstmt30$;
	EXECUTE $gwstmt31$
ALTER TABLE am.config_catalog_def
	ADD CONSTRAINT config_catalog_def_arccat_id UNIQUE (arccat_id, project_type)
$gwstmt31$;
	EXECUTE $gwstmt32$
ALTER TABLE am.config_nodecatalog_def DROP CONSTRAINT IF EXISTS config_nodecatalog_def_fk
$gwstmt32$;
	EXECUTE $gwstmt33$
ALTER TABLE am.config_nodecatalog_def DROP CONSTRAINT IF EXISTS config_nodecatalog_def_nodecat_id
$gwstmt33$;
	EXECUTE $gwstmt34$
ALTER TABLE am.config_nodecatalog_def
	ADD CONSTRAINT config_nodecatalog_def_nodecat_id UNIQUE (nodecat_id, project_type)
$gwstmt34$;
	EXECUTE $gwstmt35$
ALTER TABLE am.config_material_def DROP CONSTRAINT IF EXISTS config_material_def_fk
$gwstmt35$;
	EXECUTE $gwstmt36$
ALTER TABLE am.config_material_def DROP CONSTRAINT IF EXISTS config_material_def_pkey
$gwstmt36$;
	EXECUTE $gwstmt37$
ALTER TABLE am.config_material_def
	ADD CONSTRAINT config_material_def_pkey PRIMARY KEY (material, project_type)
$gwstmt37$;
	EXECUTE $gwstmt38$
DO $$
BEGIN
	IF EXISTS (
		SELECT 1 FROM information_schema.columns
		WHERE table_schema = 'am' AND table_name = 'config_engine_def' AND column_name = 'feature_type'
	) AND NOT EXISTS (
		SELECT 1 FROM information_schema.columns
		WHERE table_schema = 'am' AND table_name = 'config_engine_def' AND column_name = 'asset_type'
	) THEN
		ALTER TABLE am.config_engine_def DROP CONSTRAINT IF EXISTS config_engine_def_pkey;
		ALTER TABLE am.config_engine_def DROP CONSTRAINT IF EXISTS config_engine_def_feature_type_check;
		ALTER TABLE am.config_engine_def RENAME COLUMN feature_type TO asset_type;
	END IF;
END $$
$gwstmt38$;
	EXECUTE $gwstmt39$
ALTER TABLE am.config_engine_def
	ADD COLUMN IF NOT EXISTS asset_type varchar(10)
$gwstmt39$;
	EXECUTE $gwstmt40$
UPDATE am.config_engine_def SET asset_type = 'ARC' WHERE asset_type IS NULL
$gwstmt40$;
	EXECUTE $gwstmt41$
ALTER TABLE am.config_engine_def
	ALTER COLUMN asset_type SET DEFAULT 'ARC',
	ALTER COLUMN asset_type SET NOT NULL
$gwstmt41$;
	EXECUTE $gwstmt42$
ALTER TABLE am.config_engine_def DROP CONSTRAINT IF EXISTS config_engine_def_feature_type_check
$gwstmt42$;
	EXECUTE $gwstmt43$
ALTER TABLE am.config_engine_def DROP CONSTRAINT IF EXISTS config_engine_def_asset_type_check
$gwstmt43$;
	EXECUTE $gwstmt44$
ALTER TABLE am.config_engine_def
	ADD CONSTRAINT config_engine_def_asset_type_check CHECK (asset_type = ANY (ARRAY['ARC', 'NODE', 'LINK']))
$gwstmt44$;
	EXECUTE $gwstmt45$
ALTER TABLE am.config_engine_def
	ADD COLUMN IF NOT EXISTS project_type varchar(2)
$gwstmt45$;
	EXECUTE $gwstmt46$
UPDATE am.config_engine_def SET project_type = 'WS' WHERE project_type IS NULL
$gwstmt46$;
	EXECUTE $gwstmt47$
ALTER TABLE am.config_engine_def
	ALTER COLUMN project_type SET DEFAULT 'WS',
	ALTER COLUMN project_type SET NOT NULL
$gwstmt47$;
	EXECUTE $gwstmt48$
ALTER TABLE am.config_engine_def DROP CONSTRAINT IF EXISTS config_engine_def_project_type_check
$gwstmt48$;
	EXECUTE $gwstmt49$
ALTER TABLE am.config_engine_def
	ADD CONSTRAINT config_engine_def_project_type_check CHECK (project_type = ANY (ARRAY['WS', 'UD']))
$gwstmt49$;
	EXECUTE $gwstmt50$
ALTER TABLE am.config_engine_def DROP CONSTRAINT IF EXISTS config_engine_def_link_ws_check
$gwstmt50$;
	EXECUTE $gwstmt51$
ALTER TABLE am.config_engine_def
	ADD CONSTRAINT config_engine_def_link_ws_check CHECK (asset_type <> 'LINK' OR project_type = 'WS')
$gwstmt51$;
	EXECUTE $gwstmt52$
ALTER TABLE am.config_engine_def DROP CONSTRAINT IF EXISTS config_engine_def_pkey
$gwstmt52$;
	EXECUTE $gwstmt53$
ALTER TABLE am.config_engine_def
	ADD CONSTRAINT config_engine_def_pkey PRIMARY KEY (parameter, method, asset_type, project_type)
$gwstmt53$;
	EXECUTE $gwstmt54$
-- config_engine: mirrors config_engine_def structure for saved results, keep asset_type in sync
DO $$
BEGIN
	IF EXISTS (
		SELECT 1 FROM information_schema.columns
		WHERE table_schema = 'am' AND table_name = 'config_engine' AND column_name = 'feature_type'
	) AND NOT EXISTS (
		SELECT 1 FROM information_schema.columns
		WHERE table_schema = 'am' AND table_name = 'config_engine' AND column_name = 'asset_type'
	) THEN
		ALTER TABLE am.config_engine DROP CONSTRAINT IF EXISTS config_engine_feature_type_check;
		ALTER TABLE am.config_engine RENAME COLUMN feature_type TO asset_type;
	END IF;
END $$
$gwstmt54$;
	EXECUTE $gwstmt55$
ALTER TABLE am.config_engine
	ADD COLUMN IF NOT EXISTS asset_type varchar(10)
$gwstmt55$;
	EXECUTE $gwstmt56$
UPDATE am.config_engine SET asset_type = 'ARC' WHERE asset_type IS NULL
$gwstmt56$;
	EXECUTE $gwstmt57$
ALTER TABLE am.config_engine
	ALTER COLUMN asset_type SET DEFAULT 'ARC',
	ALTER COLUMN asset_type SET NOT NULL
$gwstmt57$;
	EXECUTE $gwstmt58$
ALTER TABLE am.config_engine DROP CONSTRAINT IF EXISTS config_engine_feature_type_check
$gwstmt58$;
	EXECUTE $gwstmt59$
ALTER TABLE am.config_engine DROP CONSTRAINT IF EXISTS config_engine_asset_type_check
$gwstmt59$;
	EXECUTE $gwstmt60$
ALTER TABLE am.config_engine
	ADD CONSTRAINT config_engine_asset_type_check CHECK (asset_type = ANY (ARRAY['ARC', 'NODE', 'LINK']))
$gwstmt60$;
	EXECUTE $gwstmt61$
ALTER TABLE am.config_engine
	ADD COLUMN IF NOT EXISTS project_type varchar(2)
$gwstmt61$;
	EXECUTE $gwstmt62$
UPDATE am.config_engine SET project_type = 'WS' WHERE project_type IS NULL
$gwstmt62$;
	EXECUTE $gwstmt63$
ALTER TABLE am.config_engine
	ALTER COLUMN project_type SET DEFAULT 'WS',
	ALTER COLUMN project_type SET NOT NULL
$gwstmt63$;
	EXECUTE $gwstmt64$
ALTER TABLE am.config_engine DROP CONSTRAINT IF EXISTS config_engine_project_type_check
$gwstmt64$;
	EXECUTE $gwstmt65$
ALTER TABLE am.config_engine
	ADD CONSTRAINT config_engine_project_type_check CHECK (project_type = ANY (ARRAY['WS', 'UD']))
$gwstmt65$;
	EXECUTE $gwstmt66$
ALTER TABLE am.config_engine DROP CONSTRAINT IF EXISTS config_engine_link_ws_check
$gwstmt66$;
	EXECUTE $gwstmt67$
ALTER TABLE am.config_engine
	ADD CONSTRAINT config_engine_link_ws_check CHECK (asset_type <> 'LINK' OR project_type = 'WS')
$gwstmt67$;
	EXECUTE $gwstmt68$
--
-- Stage 2: NODE Weighted Method tables
--

DROP VIEW IF EXISTS am.v_asset_ws_node_input CASCADE
$gwstmt68$;
	EXECUTE $gwstmt69$
DROP VIEW IF EXISTS am.v_asset_ws_node_output CASCADE
$gwstmt69$;
	EXECUTE $gwstmt70$
DROP VIEW IF EXISTS am.v_asset_ws_node_output_compare CASCADE
$gwstmt70$;
	EXECUTE $gwstmt71$
DROP VIEW IF EXISTS am.v_asset_ws_node_corporate CASCADE
$gwstmt71$;
	EXECUTE $gwstmt72$
CREATE TABLE IF NOT EXISTS am.ws_node_input (
	node_id int4 NOT NULL,
	age numeric(12,3),
	incident_count numeric(12,3),
	structural_raw numeric(12,3),
	operational_raw numeric(12,3),
	nrw_raw numeric(12,3),
	affected_users_raw numeric(12,3),
	strategic boolean,
	compliance boolean,
	mandatory boolean DEFAULT false,
	data_quality integer,
	data_quality_obs varchar[],
	estimated_cost numeric(12,2),
	CONSTRAINT ws_node_input_pkey PRIMARY KEY (node_id)
)
$gwstmt72$;
	EXECUTE $gwstmt73$
-- Upgrade path if an older Stage-2 draft table already exists
ALTER TABLE am.ws_node_input ADD COLUMN IF NOT EXISTS age numeric(12,3)
$gwstmt73$;
	EXECUTE $gwstmt74$
ALTER TABLE am.ws_node_input ADD COLUMN IF NOT EXISTS structural_raw numeric(12,3)
$gwstmt74$;
	EXECUTE $gwstmt75$
ALTER TABLE am.ws_node_input ADD COLUMN IF NOT EXISTS operational_raw numeric(12,3)
$gwstmt75$;
	EXECUTE $gwstmt76$
ALTER TABLE am.ws_node_input ADD COLUMN IF NOT EXISTS nrw_raw numeric(12,3)
$gwstmt76$;
	EXECUTE $gwstmt77$
ALTER TABLE am.ws_node_input ADD COLUMN IF NOT EXISTS affected_users_raw numeric(12,3)
$gwstmt77$;
	EXECUTE $gwstmt78$
ALTER TABLE am.ws_node_input ADD COLUMN IF NOT EXISTS data_quality integer
$gwstmt78$;
	EXECUTE $gwstmt79$
ALTER TABLE am.ws_node_input ADD COLUMN IF NOT EXISTS data_quality_obs varchar[]
$gwstmt79$;
	EXECUTE $gwstmt80$
ALTER TABLE am.ws_node_input DROP COLUMN IF EXISTS affected_flow_raw
$gwstmt80$;
	EXECUTE $gwstmt81$
CREATE TABLE IF NOT EXISTS am.ws_node_engine_wm (
	node_id int4 NOT NULL,
	result_id integer NOT NULL,
	longevity numeric(5,2),
	incident_history numeric(5,2),
	structural_condition numeric(5,2),
	operational_condition numeric(5,2),
	nrw numeric(5,2),
	affected_users numeric(5,2),
	strategic numeric(5,2),
	compliance numeric(5,2),
	val_first double precision,
	val double precision,
	orderby integer,
	CONSTRAINT ws_node_engine_wm_pkey PRIMARY KEY (node_id, result_id)
)
$gwstmt81$;
	EXECUTE $gwstmt82$
ALTER TABLE am.ws_node_engine_wm ADD COLUMN IF NOT EXISTS orderby integer
$gwstmt82$;
	EXECUTE $gwstmt83$
ALTER TABLE am.ws_node_engine_wm DROP COLUMN IF EXISTS affected_flow
$gwstmt83$;
	EXECUTE $gwstmt84$
CREATE TABLE IF NOT EXISTS am.ws_node_output (
	node_id int4 NOT NULL,
	result_id integer NOT NULL,
	sector_id integer,
	macrosector_id integer,
	presszone_id character varying(30),
	builtdate date,
	nodecat_id character varying(30),
	node_type character varying(30),
	the_geom public.geometry(point,SCHEMA_SRID),
	code character varying(50),
	expl_id integer,
	dma_id integer,
	longevity numeric(12,3),
	incident_history numeric(12,3),
	structural_condition numeric(12,3),
	operational_condition numeric(12,3),
	nrw numeric(12,3),
	affected_users numeric(12,3),
	strategic boolean,
	mandatory boolean,
	compliance boolean,
	val double precision,
	orderby integer,
	selected boolean DEFAULT false,
	expected_year integer,
	replacement_year integer,
	budget numeric(12,2),
	total numeric(12,2),
	estimated_cost numeric(12,2),
	comments text,
	data_quality_class varchar(20),
	CONSTRAINT ws_node_output_pkey PRIMARY KEY (node_id, result_id)
)
$gwstmt84$;
	EXECUTE $gwstmt85$
ALTER TABLE am.ws_node_output DROP COLUMN IF EXISTS affected_flow
$gwstmt85$;
	EXECUTE $gwstmt86$
ALTER TABLE am.ws_node_output ADD COLUMN IF NOT EXISTS longevity numeric(12,3)
$gwstmt86$;
	EXECUTE $gwstmt87$
ALTER TABLE am.ws_node_output ADD COLUMN IF NOT EXISTS incident_history numeric(12,3)
$gwstmt87$;
	EXECUTE $gwstmt88$
ALTER TABLE am.ws_node_output ADD COLUMN IF NOT EXISTS selected boolean DEFAULT false
$gwstmt88$;
	EXECUTE $gwstmt89$
ALTER TABLE am.ws_node_output ADD COLUMN IF NOT EXISTS estimated_cost numeric(12,2)
$gwstmt89$;
	EXECUTE $gwstmt90$
ALTER TABLE am.ws_node_output ADD COLUMN IF NOT EXISTS comments text
$gwstmt90$;
	EXECUTE $gwstmt91$
ALTER TABLE am.ws_node_output ADD COLUMN IF NOT EXISTS data_quality_class varchar(20)
$gwstmt91$;
	EXECUTE $gwstmt92$
--
-- NODE Weighted Method default weights
--
INSERT INTO am.config_engine_def (
	parameter, value, method, round, descript, active, layoutname, layoutorder,
	label, datatype, widgettype, dv_querytext, dv_controls, ismandatory, iseditable,
	stylesheet, widgetcontrols, placeholder, standardvalue, asset_type
) VALUES
	('longevity_1', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_1', 1, 'Longevity', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE'),
	('incident_history_1', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_1', 2, 'Incident history', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE'),
	('structural_condition_1', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_1', 3, 'Structural condition', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE'),
	('operational_condition_1', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_1', 4, 'Operational condition', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE'),
	('nrw_1', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_1', 5, 'NRW', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE'),
	('affected_users_1', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_1', 6, 'Affected users', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE'),
	('strategic_1', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_1', 7, 'Strategic', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE'),
	('compliance_1', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_1', 8, 'Compliance', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE'),
	('longevity_2', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_2', 1, 'Longevity', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE'),
	('incident_history_2', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_2', 2, 'Incident history', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE'),
	('structural_condition_2', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_2', 3, 'Structural condition', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE'),
	('operational_condition_2', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_2', 4, 'Operational condition', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE'),
	('nrw_2', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_2', 5, 'NRW', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE'),
	('affected_users_2', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_2', 6, 'Affected users', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE'),
	('strategic_2', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_2', 7, 'Strategic', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE'),
	('compliance_2', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_2', 8, 'Compliance', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE'),
	('affected_arcs_1', '0.0', 'WM', NULL,
	 'Weight for nodes between arcs planned in the linked ARC result (share of adjacent arcs in that plan). Locked to 0 when no ARC result is linked.',
	 true, 'lyt_engine_1', 9, 'Affected arcs', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE'),
	('affected_arcs_2', '0.0', 'WM', NULL,
	 'Weight for nodes between arcs planned in the linked ARC result (share of adjacent arcs in that plan). Locked to 0 when no ARC result is linked.',
	 true, 'lyt_engine_2', 9, 'Affected arcs', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE')
ON CONFLICT (parameter, method, asset_type, project_type) DO NOTHING
$gwstmt92$;
	EXECUTE $gwstmt93$
-- Drop retired NODE indicator affected_flow (redistribute param_2 defaults to sum 1)
DELETE FROM am.config_engine
WHERE parameter IN ('affected_flow_1', 'affected_flow_2') AND asset_type = 'NODE'
$gwstmt93$;
	EXECUTE $gwstmt94$
DELETE FROM am.config_engine_def
WHERE parameter IN ('affected_flow_1', 'affected_flow_2') AND asset_type = 'NODE'
$gwstmt94$;
	EXECUTE $gwstmt95$
UPDATE am.config_engine_def SET layoutorder = 6
WHERE parameter = 'affected_users_1' AND method = 'WM' AND asset_type = 'NODE'
$gwstmt95$;
	EXECUTE $gwstmt96$
UPDATE am.config_engine_def SET layoutorder = 7
WHERE parameter = 'strategic_1' AND method = 'WM' AND asset_type = 'NODE'
$gwstmt96$;
	EXECUTE $gwstmt97$
UPDATE am.config_engine_def SET layoutorder = 8
WHERE parameter = 'compliance_1' AND method = 'WM' AND asset_type = 'NODE'
$gwstmt97$;
	EXECUTE $gwstmt98$
UPDATE am.config_engine_def SET layoutorder = 6, value = '0.25'
WHERE parameter = 'affected_users_2' AND method = 'WM' AND asset_type = 'NODE'
$gwstmt98$;
	EXECUTE $gwstmt99$
UPDATE am.config_engine_def SET layoutorder = 7, value = '0.25'
WHERE parameter = 'strategic_2' AND method = 'WM' AND asset_type = 'NODE'
$gwstmt99$;
	EXECUTE $gwstmt100$
UPDATE am.config_engine_def SET layoutorder = 8, value = '0.25'
WHERE parameter = 'compliance_2' AND method = 'WM' AND asset_type = 'NODE'
$gwstmt100$;
	EXECUTE $gwstmt101$
UPDATE am.config_engine_def SET value = '0.25'
WHERE parameter = 'nrw_2' AND method = 'WM' AND asset_type = 'NODE'
$gwstmt101$;
	EXECUTE $gwstmt102$
INSERT INTO am.config_engine_def (
	parameter, value, method, round, descript, active, layoutname, layoutorder,
	label, datatype, widgettype, dv_querytext, dv_controls, ismandatory, iseditable,
	stylesheet, widgetcontrols, placeholder, standardvalue, asset_type
) VALUES
	('mincut_criticity_1', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_1', 10,
	 'Mincut criticity', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'ARC'),
	('mincut_criticity_2', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_2', 11,
	 'Mincut criticity', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'ARC')
ON CONFLICT (parameter, method, asset_type, project_type) DO NOTHING
$gwstmt102$;
	EXECUTE $gwstmt103$
CREATE OR REPLACE VIEW am.v_asset_ws_arc_output AS
 SELECT arc_id,
    o.result_id,
    sector_id,
    macrosector_id,
    presszone_id,
    builtdate,
    arccat_id,
    dnom,
    matcat_id,
    pavcat_id,
    function_type,
    code,
    expl_id,
    dma_id,
    press1,
    press2,
    flow_avg,
    longevity,
    rleak,
    nrw,
    strategic,
    mandatory,
    compliance,
    mincut_customers,
    mincut_criticity,
    val,
    orderby,
    expected_year,
    replacement_year,
    budget,
    total,
    length,
    cum_length,
    the_geom
   FROM ws_arc_output o
     JOIN selector_result_main s ON (s.result_id = o.result_id)
  WHERE (s.cur_user = (CURRENT_USER)::text)
$gwstmt103$;
	EXECUTE $gwstmt104$
CREATE OR REPLACE VIEW am.v_asset_ws_arc_output_compare AS
 SELECT arc_id,
    o.result_id,
    sector_id,
    macrosector_id,
    presszone_id,
    builtdate,
    arccat_id,
    dnom,
    matcat_id,
    pavcat_id,
    function_type,
    code,
    expl_id,
    dma_id,
    press1,
    press2,
    flow_avg,
    longevity,
    rleak,
    nrw,
    strategic,
    mandatory,
    compliance,
    mincut_customers,
    mincut_criticity,
    val,
    orderby,
    expected_year,
    replacement_year,
    budget,
    total,
    length,
    cum_length,
    the_geom
   FROM ws_arc_output o
     JOIN selector_result_compare s ON (s.result_id = o.result_id)
  WHERE (s.cur_user = (CURRENT_USER)::text)
$gwstmt104$;
	EXECUTE $gwstmt105$
CREATE OR REPLACE VIEW am.v_asset_ws_arc_corporate AS
 SELECT o.arc_id,
    o.result_id,
    o.sector_id,
    o.macrosector_id,
    o.presszone_id,
    o.builtdate,
    o.arccat_id,
    o.dnom,
    o.matcat_id,
    o.pavcat_id,
    o.function_type,
    o.code,
    o.expl_id,
    o.dma_id,
    o.press1,
    o.press2,
    o.flow_avg,
    o.longevity,
    o.rleak,
    o.nrw,
    o.strategic,
    o.mandatory,
    o.compliance,
    o.mincut_customers,
    o.mincut_criticity,
    o.val,
    o.orderby,
    o.expected_year,
    o.replacement_year,
    o.budget,
    o.total,
    o.length,
    o.cum_length,
    o.the_geom
   FROM ws_arc_output o
     JOIN cat_result r ON r.result_id = o.result_id
  WHERE r.iscorporate = TRUE
$gwstmt105$;
	EXECUTE $gwstmt106$
-- v_asset_ws_arc_input depends on WS integration view ext_ws_arc_asset
DO $$
BEGIN
	IF to_regclass('am.ext_ws_arc_asset') IS NOT NULL THEN
		DROP VIEW IF EXISTS am.v_asset_ws_arc_input CASCADE;

		EXECUTE $view$
			CREATE VIEW am.v_asset_ws_arc_input AS
			 SELECT a.arc_id,
			    i.mandatory,
			    i.strategic,
			    i.rleak,
			    i.mincut_customers,
			    i.mincut_criticity,
			    a.arccat_id,
			    a.matcat_id,
			    a.dnom,
			    a.builtdate,
			    a.press1,
			    a.press2,
			    a.flow_avg,
			    a.pavcat_id,
			    a.function_type,
			    a.expl_id,
			    a.macrosector_id,
			    a.sector_id,
			    a.presszone_id,
			    a.dma_id,
			    a.code,
			    a.the_geom
			   FROM (ext_ws_arc_asset a
			     LEFT JOIN ws_arc_input i USING (arc_id))
		$view$;

		EXECUTE $rule$
			CREATE RULE v_asset_ws_arc_input_update AS ON UPDATE TO v_asset_ws_arc_input
			 DO INSTEAD
			 INSERT INTO ws_arc_input (arc_id, mandatory, strategic, rleak)
			 VALUES (NEW.arc_id, NEW.mandatory, NEW.strategic, NEW.rleak)
			 ON CONFLICT(arc_id) DO
			 UPDATE SET mandatory = EXCLUDED.mandatory,
			    strategic = EXCLUDED.strategic,
			    rleak = EXCLUDED.rleak
		$rule$;

		GRANT ALL ON TABLE am.v_asset_ws_arc_input TO role_basic;
	END IF;
END $$
$gwstmt106$;
	EXECUTE $gwstmt107$
GRANT ALL ON TABLE am.v_asset_ws_arc_output TO role_basic
$gwstmt107$;
	EXECUTE $gwstmt108$
GRANT ALL ON TABLE am.v_asset_ws_arc_output_compare TO role_basic
$gwstmt108$;
	EXECUTE $gwstmt109$
GRANT ALL ON TABLE am.v_asset_ws_arc_corporate TO role_basic
$gwstmt109$;
	EXECUTE $gwstmt110$
CREATE OR REPLACE FUNCTION am.gw_fct_am_update_mincut_criticity(p_data json DEFAULT '{}'::json)
RETURNS json AS
$BODY$
DECLARE
	v_parent_schema text;
	v_project_type text;
	v_has_mincut boolean := false;
	v_updated integer := 0;
	v_version text;
	v_result json;
	v_result_info json;
BEGIN
	SET search_path = am, public;

	SELECT NULLIF(btrim(addparam->>'parentSchema'), ''), project_type, giswater
	INTO v_parent_schema, v_project_type, v_version
	FROM am.sys_version
	ORDER BY id DESC
	LIMIT 1;

	IF v_parent_schema IS NULL OR to_regnamespace(v_parent_schema) IS NULL THEN
		RETURN jsonb_build_object(
			'status', 'Failed',
			'message', jsonb_build_object('level', 2, 'text', 'Parent schema not found in am.sys_version.addparam'),
			'version', v_version
		);
	END IF;

	SELECT EXISTS (
		SELECT 1
		FROM information_schema.tables
		WHERE table_schema = v_parent_schema
			AND table_name = 'minsector_mincut'
	) INTO v_has_mincut;

	IF NOT v_has_mincut THEN
		RETURN jsonb_build_object(
			'status', 'Accepted',
			'message', jsonb_build_object('level', 1, 'text', 'minsector_mincut not found; nothing updated'),
			'version', v_version,
			'body', jsonb_build_object('data', jsonb_build_object('updated', 0))
		);
	END IF;

	UPDATE am.ws_arc_input
	SET mincut_customers = NULL,
		mincut_criticity = NULL;

	EXECUTE format(
		$sql$
		WITH affected_customers AS (
			SELECT
				a.arc_id,
				COALESCE(SUM(m.num_connec), 0)::integer AS mincut_customers
			FROM %1$I.arc a
			JOIN %1$I.minsector_mincut mm ON mm.minsector_id = a.minsector_id
			JOIN %1$I.minsector m ON m.minsector_id = mm.mincut_minsector_id
			WHERE a.state = 1
				AND a.minsector_id IS NOT NULL
			GROUP BY a.arc_id
		),
		limits AS (
			SELECT
				MIN(mincut_customers) AS min_customers,
				MAX(mincut_customers) AS max_customers
			FROM affected_customers
		),
		classified AS (
			SELECT
				ac.arc_id,
				ac.mincut_customers,
				CASE
					WHEN l.max_customers IS NULL THEN NULL
					WHEN l.max_customers = l.min_customers THEN 5.5
					ELSE round(
						(
							1 + 9.0 * (ac.mincut_customers - l.min_customers)
								/ (l.max_customers - l.min_customers)
						)::numeric,
						2
					)
				END AS mincut_criticity
			FROM affected_customers ac
			CROSS JOIN limits l
		)
		INSERT INTO am.ws_arc_input (arc_id, mincut_customers, mincut_criticity)
		SELECT arc_id, mincut_customers, mincut_criticity
		FROM classified
		ON CONFLICT (arc_id) DO UPDATE
		SET mincut_customers = EXCLUDED.mincut_customers,
			mincut_criticity = EXCLUDED.mincut_criticity
		$sql$,
		v_parent_schema
	);

	GET DIAGNOSTICS v_updated = ROW_COUNT;

	v_result_info := jsonb_build_object('updated', v_updated);
	v_result := jsonb_build_object(
		'status', 'Accepted',
		'message', jsonb_build_object('level', 1, 'text', 'Mincut criticity updated'),
		'version', v_version,
		'body', jsonb_build_object('data', v_result_info)
	);

	RETURN v_result;
END;
$BODY$
LANGUAGE plpgsql VOLATILE
COST 100
$gwstmt110$;
	EXECUTE $gwstmt111$
GRANT EXECUTE ON FUNCTION am.gw_fct_am_update_mincut_criticity(json) TO role_basic
$gwstmt111$;
	EXECUTE $gwstmt112$
--
-- NODE result views
--
CREATE OR REPLACE VIEW am.v_asset_ws_node_output AS
 SELECT node_id,
    o.result_id,
    sector_id,
    macrosector_id,
    presszone_id,
    builtdate,
    nodecat_id,
    node_type,
    code,
    expl_id,
    dma_id,
    longevity,
    incident_history,
    structural_condition,
    operational_condition,
    nrw,
    affected_users,
    strategic,
    mandatory,
    compliance,
    val,
    orderby,
    selected,
    expected_year,
    replacement_year,
    budget,
    total,
    estimated_cost,
    comments,
    data_quality_class,
    the_geom
   FROM am.ws_node_output o
     JOIN am.selector_result_main s ON (s.result_id = o.result_id)
  WHERE (s.cur_user = (CURRENT_USER)::text)
$gwstmt112$;
	EXECUTE $gwstmt113$
CREATE OR REPLACE VIEW am.v_asset_ws_node_output_compare AS
 SELECT node_id,
    o.result_id,
    sector_id,
    macrosector_id,
    presszone_id,
    builtdate,
    nodecat_id,
    node_type,
    code,
    expl_id,
    dma_id,
    longevity,
    incident_history,
    structural_condition,
    operational_condition,
    nrw,
    affected_users,
    strategic,
    mandatory,
    compliance,
    val,
    orderby,
    selected,
    expected_year,
    replacement_year,
    budget,
    total,
    estimated_cost,
    comments,
    data_quality_class,
    the_geom
   FROM am.ws_node_output o
     JOIN am.selector_result_compare s ON (s.result_id = o.result_id)
  WHERE (s.cur_user = (CURRENT_USER)::text)
$gwstmt113$;
	EXECUTE $gwstmt114$
CREATE OR REPLACE VIEW am.v_asset_ws_node_corporate AS
 SELECT o.node_id,
    o.result_id,
    o.sector_id,
    o.macrosector_id,
    o.presszone_id,
    o.builtdate,
    o.nodecat_id,
    o.node_type,
    o.code,
    o.expl_id,
    o.dma_id,
    o.longevity,
    o.incident_history,
    o.structural_condition,
    o.operational_condition,
    o.nrw,
    o.affected_users,
    o.strategic,
    o.mandatory,
    o.compliance,
    o.val,
    o.orderby,
    o.selected,
    o.expected_year,
    o.replacement_year,
    o.budget,
    o.total,
    o.estimated_cost,
    o.comments,
    o.data_quality_class,
    o.the_geom
   FROM am.ws_node_output o
     JOIN am.cat_result r ON r.result_id = o.result_id
  WHERE r.iscorporate = TRUE
$gwstmt114$;
	EXECUTE $gwstmt115$
GRANT ALL ON TABLE am.ws_node_input TO role_basic
$gwstmt115$;
	EXECUTE $gwstmt116$
GRANT ALL ON TABLE am.ws_node_engine_wm TO role_basic
$gwstmt116$;
	EXECUTE $gwstmt117$
GRANT ALL ON TABLE am.ws_node_output TO role_basic
$gwstmt117$;
	EXECUTE $gwstmt118$
GRANT ALL ON TABLE am.v_asset_ws_node_output TO role_basic
$gwstmt118$;
	EXECUTE $gwstmt119$
GRANT ALL ON TABLE am.v_asset_ws_node_output_compare TO role_basic
$gwstmt119$;
	EXECUTE $gwstmt120$
GRANT ALL ON TABLE am.v_asset_ws_node_corporate TO role_basic
$gwstmt120$;
	EXECUTE $gwstmt121$
-- NODE catalog config (mirrors config_catalog_def / config_catalog for cat_node)
CREATE TABLE IF NOT EXISTS am.config_nodecatalog_def (
	id serial PRIMARY KEY,
	nodecat_id varchar(30) NOT NULL,
	dnom numeric(12,2),
	cost_constr numeric(12,2),
	cost_repmain numeric(12,2),
	compliance integer,
	CONSTRAINT config_nodecatalog_def_nodecat_id UNIQUE (nodecat_id)
)
$gwstmt121$;
	EXECUTE $gwstmt122$
CREATE TABLE IF NOT EXISTS am.config_nodecatalog (
	nodecat_id varchar(30) NOT NULL,
	dnom numeric(12,2),
	cost_constr numeric(12,2),
	cost_repmain numeric(12,2),
	compliance integer,
	result_id integer NOT NULL,
	CONSTRAINT config_nodecatalog_pkey PRIMARY KEY (nodecat_id, result_id)
)
$gwstmt122$;
	EXECUTE $gwstmt123$
GRANT ALL ON TABLE am.config_nodecatalog TO role_basic
$gwstmt123$;
	EXECUTE $gwstmt124$
GRANT ALL ON TABLE am.config_nodecatalog_def TO role_basic
$gwstmt124$;
	EXECUTE $gwstmt125$
INSERT INTO am.config_form_tableview VALUES ('priority_config', 'utils', 'config_nodecatalog_def', 'dnom', 0, true, NULL, NULL, '{"stretch": true}')
ON CONFLICT (objectname, columnname) DO NOTHING
$gwstmt125$;
	EXECUTE $gwstmt126$
INSERT INTO am.config_form_tableview VALUES ('priority_config', 'utils', 'config_nodecatalog_def', 'cost_constr', 1, true, NULL, NULL, '{"stretch": true}')
ON CONFLICT (objectname, columnname) DO NOTHING
$gwstmt126$;
	EXECUTE $gwstmt127$
INSERT INTO am.config_form_tableview VALUES ('priority_config', 'utils', 'config_nodecatalog_def', 'cost_repmain', 2, true, NULL, NULL, '{"stretch": true}')
ON CONFLICT (objectname, columnname) DO NOTHING
$gwstmt127$;
	EXECUTE $gwstmt128$
INSERT INTO am.config_form_tableview VALUES ('priority_config', 'utils', 'config_nodecatalog_def', 'compliance', 3, true, NULL, NULL, '{"stretch": true}')
ON CONFLICT (objectname, columnname) DO NOTHING
$gwstmt128$;
	EXECUTE $gwstmt129$
-- ext_ws_node_asset + v_asset_ws_node_input when parent WS is known
DO $$
DECLARE
	v_parent text;
BEGIN
	SELECT NULLIF(btrim(addparam->>'parentSchema'), '')
	INTO v_parent
	FROM am.sys_version
	ORDER BY id DESC
	LIMIT 1;

	IF v_parent IS NULL OR to_regnamespace(v_parent) IS NULL THEN
		RETURN;
	END IF;
	-- Last registered parent may be the UD schema. This block is WS-only.
	IF NOT EXISTS (
		SELECT 1 FROM information_schema.columns
		WHERE table_schema = v_parent AND table_name = 'node' AND column_name = 'presszone_id'
	) THEN
		RETURN;
	END IF;

	EXECUTE format($view$
		CREATE OR REPLACE VIEW am.ext_ws_node_asset AS
		SELECT
			n.node_id,
			n.sector_id,
			s.macrosector_id,
			n.presszone_id,
			n.builtdate,
			n.nodecat_id,
			cn.matcat_id,
			COALESCE(cn.node_type, n.epa_type) AS node_type,
			n.code,
			n.expl_id,
			n.dma_id,
			CASE
				WHEN n.builtdate IS NULL THEN NULL
				ELSE EXTRACT(YEAR FROM age(CURRENT_DATE, n.builtdate))::numeric
			END AS age,
			0::numeric AS estimated_cost,
			-- AM polarity: higher raw = higher priority; grade 1=Critical → invert as (6 - grade)
			CASE
				WHEN n.conserv_state ~ '^[1-5]$' THEN (6 - n.conserv_state::integer)::numeric
				ELSE NULL
			END AS structural_raw_src,
			CASE
				WHEN n.om_state ~ '^[1-5]$' THEN (6 - n.om_state::integer)::numeric
				ELSE NULL
			END AS operational_raw_src,
			n.the_geom
		FROM %1$I.node n
		JOIN %1$I.vf_node vf ON vf.node_id = n.node_id
		JOIN %1$I.sector s ON s.sector_id = n.sector_id
		LEFT JOIN %1$I.cat_node cn ON cn.id::text = n.nodecat_id::text
		WHERE n.state = 1
	$view$, v_parent);

	EXECUTE $view$
		CREATE OR REPLACE VIEW am.v_asset_ws_node_input AS
		SELECT
			a.node_id,
			COALESCE(i.age, a.age) AS age,
			i.incident_count,
			COALESCE(i.structural_raw, a.structural_raw_src) AS structural_raw,
			COALESCE(i.operational_raw, a.operational_raw_src) AS operational_raw,
			i.nrw_raw,
			i.affected_users_raw,
			i.strategic,
			i.compliance,
			COALESCE(i.mandatory, false) AS mandatory,
			i.data_quality,
			i.data_quality_obs,
			COALESCE(i.estimated_cost, a.estimated_cost) AS estimated_cost,
			a.nodecat_id,
			a.node_type,
			a.builtdate,
			a.expl_id,
			a.macrosector_id,
			a.sector_id,
			a.presszone_id,
			a.dma_id,
			a.code,
			a.the_geom
		FROM am.ext_ws_node_asset a
		LEFT JOIN am.ws_node_input i USING (node_id)
	$view$;

	EXECUTE $rule$
		CREATE OR REPLACE RULE v_asset_ws_node_input_update AS ON UPDATE TO am.v_asset_ws_node_input
		DO INSTEAD
		INSERT INTO am.ws_node_input (
			node_id, strategic, compliance, mandatory,
			incident_count, structural_raw, operational_raw,
			nrw_raw, affected_users_raw, estimated_cost
		) VALUES (
			NEW.node_id, NEW.strategic, NEW.compliance, NEW.mandatory,
			NEW.incident_count, NEW.structural_raw, NEW.operational_raw,
			NEW.nrw_raw, NEW.affected_users_raw, NEW.estimated_cost
		)
		ON CONFLICT (node_id) DO UPDATE SET
			strategic = EXCLUDED.strategic,
			compliance = EXCLUDED.compliance,
			mandatory = EXCLUDED.mandatory,
			incident_count = EXCLUDED.incident_count,
			structural_raw = EXCLUDED.structural_raw,
			operational_raw = EXCLUDED.operational_raw,
			nrw_raw = EXCLUDED.nrw_raw,
			affected_users_raw = EXCLUDED.affected_users_raw,
			estimated_cost = EXCLUDED.estimated_cost
	$rule$;

	GRANT ALL ON TABLE am.ext_ws_node_asset TO role_basic;
	GRANT ALL ON TABLE am.v_asset_ws_node_input TO role_basic;

	-- Seed missing node catalogs. The table is shared by the WS and UD parents, so do not
	-- skip when the other parent already inserted rows.
	EXECUTE format($seed$
		INSERT INTO am.config_nodecatalog_def (
			nodecat_id, project_type, dnom, cost_constr, cost_repmain, compliance
		)
		SELECT id, 'WS',
			NULLIF(regexp_replace(COALESCE(dnom, ''), '[^0-9\.]', '', 'g'), '')::NUMERIC,
			100,
			0,
			10
		FROM %1$I.cat_node
		WHERE active IS DISTINCT FROM FALSE
		ON CONFLICT (nodecat_id, project_type) DO NOTHING
	$seed$, v_parent);

	EXECUTE format($trg$
		CREATE OR REPLACE FUNCTION %1$I.gw_trg_asset_cat_node() RETURNS trigger AS $BODY$
		BEGIN
			EXECUTE 'SET search_path TO '||quote_literal(TG_TABLE_SCHEMA)||', public';
			IF TG_OP = 'INSERT' THEN
				INSERT INTO am.config_nodecatalog_def (nodecat_id, project_type, dnom)
				VALUES (
					NEW.id,
					'WS',
					NULLIF(regexp_replace(COALESCE(NEW.dnom, ''), '[^0-9\.]', '', 'g'), '')::numeric
				)
				ON CONFLICT (nodecat_id, project_type) DO NOTHING;
				RETURN NEW;
			ELSIF TG_OP = 'UPDATE' THEN
				UPDATE am.config_nodecatalog_def
				SET dnom = NULLIF(regexp_replace(COALESCE(NEW.dnom, ''), '[^0-9\.]', '', 'g'), '')::numeric
				WHERE nodecat_id = OLD.id AND project_type = 'WS';
				RETURN NEW;
			END IF;
			RETURN NEW;
		END;
		$BODY$ LANGUAGE plpgsql VOLATILE;

		DROP TRIGGER IF EXISTS gw_trg_asset_cat_node ON %1$I.cat_node;
		CREATE TRIGGER gw_trg_asset_cat_node AFTER INSERT OR UPDATE OF dnom ON %1$I.cat_node
		FOR EACH ROW EXECUTE PROCEDURE %1$I.gw_trg_asset_cat_node();
	$trg$, v_parent);

	-- No FK: config_nodecatalog_def holds catalogs from both parents (CHAMBER-01 and WS nodes).
	ALTER TABLE am.config_nodecatalog_def DROP CONSTRAINT IF EXISTS config_nodecatalog_def_fk;

	-- Register node layers in parent schema TOC (AM > NODE)
	EXECUTE format($sys$
		INSERT INTO %1$I.config_typevalue (typevalue, id, idval, addparam)
		VALUES ('sys_table_context', '36', '["AM", "NODE"]', '{"orderBy": 36}')
		ON CONFLICT (typevalue, id) DO NOTHING;

		INSERT INTO %1$I.sys_table (id, descript, sys_role, project_template, context, orderby, alias, notify_action, isaudit, keepauditdays, "source", addparam)
		VALUES('v_asset_ws_node_output_compare', 'id', 'role_om', NULL, '36', 5, 'Comparison Node Result', NULL, NULL, NULL, 'am', '{"refreshSymbology": true, "allOthers": false, "symbolField": "replacement_year"}')
		ON CONFLICT (id) DO UPDATE SET context = EXCLUDED.context, orderby = EXCLUDED.orderby, alias = EXCLUDED.alias, addparam = EXCLUDED.addparam, "source" = EXCLUDED.source;
		INSERT INTO %1$I.sys_table (id, descript, sys_role, project_template, context, orderby, alias, notify_action, isaudit, keepauditdays, "source", addparam)
		VALUES('v_asset_ws_node_output', 'id', 'role_om', NULL, '36', 4, 'Selected Node Result', NULL, NULL, NULL, 'am', '{"refreshSymbology": true, "allOthers": false, "symbolField": "replacement_year"}')
		ON CONFLICT (id) DO UPDATE SET context = EXCLUDED.context, orderby = EXCLUDED.orderby, alias = EXCLUDED.alias, addparam = EXCLUDED.addparam, "source" = EXCLUDED.source;
		INSERT INTO %1$I.sys_table (id, descript, sys_role, project_template, context, orderby, alias, notify_action, isaudit, keepauditdays, "source", addparam)
		VALUES('v_asset_ws_node_corporate', 'id', 'role_om', NULL, '36', 3, 'Corporate Node Plan', NULL, NULL, NULL, 'am', NULL)
		ON CONFLICT (id) DO UPDATE SET context = EXCLUDED.context, orderby = EXCLUDED.orderby, alias = EXCLUDED.alias, "source" = EXCLUDED.source;
		INSERT INTO %1$I.sys_table (id, descript, sys_role, project_template, context, orderby, alias, notify_action, isaudit, keepauditdays, "source", addparam)
		VALUES('v_asset_ws_node_input', 'id', 'role_om', NULL, '36', 2, 'Node Planning Inputs', NULL, NULL, NULL, 'am', NULL)
		ON CONFLICT (id) DO UPDATE SET context = EXCLUDED.context, orderby = EXCLUDED.orderby, alias = EXCLUDED.alias, "source" = EXCLUDED.source;
		INSERT INTO %1$I.sys_table (id, descript, sys_role, project_template, context, orderby, alias, notify_action, isaudit, keepauditdays, "source", addparam)
		VALUES('ext_ws_node_asset', 'id', 'role_om', NULL, '36', 1, 'Existing Node Inventory', NULL, NULL, NULL, 'am', NULL)
		ON CONFLICT (id) DO UPDATE SET context = EXCLUDED.context, orderby = EXCLUDED.orderby, alias = EXCLUDED.alias, "source" = EXCLUDED.source;
	$sys$, v_parent);
END $$
$gwstmt129$;
	EXECUTE $gwstmt130$
-- Regroup AM TOC: AM > ARC | NODE | LINK | CONFIG (idempotent for existing DBs)
DO $$
DECLARE
	v_parent text;
BEGIN
	SELECT NULLIF(btrim(addparam->>'parentSchema'), '')
	INTO v_parent
	FROM am.sys_version
	ORDER BY id DESC
	LIMIT 1;

	IF v_parent IS NULL OR to_regnamespace(v_parent) IS NULL THEN
		RAISE NOTICE 'AM TOC regroup skipped: parent schema not found';
		RETURN;
	END IF;

	EXECUTE format($sys$
		INSERT INTO %1$I.config_typevalue (typevalue, id, idval, addparam) VALUES
			('sys_table_context', '35', '["AM", "ARC"]', '{"orderBy": 35}'),
			('sys_table_context', '36', '["AM", "NODE"]', '{"orderBy": 36}'),
			('sys_table_context', '38', '["AM", "LINK"]', '{"orderBy": 37}'),
			('sys_table_context', '37', '["AM", "CONFIG"]', '{"orderBy": 38}')
		ON CONFLICT (typevalue, id) DO UPDATE SET idval = EXCLUDED.idval, addparam = EXCLUDED.addparam;

		-- ARC layers
		UPDATE %1$I.sys_table SET context = '35', orderby = 7, alias = 'Comparison Arc Result', "source" = 'am'
		WHERE id = 'v_asset_ws_arc_output_compare';
		UPDATE %1$I.sys_table SET context = '35', orderby = 6, alias = 'Selected Arc Result', "source" = 'am'
		WHERE id = 'v_asset_ws_arc_output';
		UPDATE %1$I.sys_table SET context = '35', orderby = 5, alias = 'Corporate Arc Plan', "source" = 'am'
		WHERE id = 'v_asset_ws_arc_corporate';
		UPDATE %1$I.sys_table SET context = '35', orderby = 4, alias = 'All Arc Calculation Results', "source" = 'am'
		WHERE id = 'ws_arc_output';
		UPDATE %1$I.sys_table SET context = '35', orderby = 3, alias = 'Arc Failure Rates and Inputs', "source" = 'am'
		WHERE id = 'v_asset_ws_arc_input';
		UPDATE %1$I.sys_table SET context = '35', orderby = 2, alias = 'Leak History Points', "source" = 'am'
		WHERE id = 'leaks';
		UPDATE %1$I.sys_table SET context = '35', orderby = 1, alias = 'Existing Arc Inventory', "source" = 'am'
		WHERE id = 'ext_ws_arc_asset';

		-- NODE layers
		UPDATE %1$I.sys_table SET context = '36', orderby = 5, alias = 'Comparison Node Result', "source" = 'am'
		WHERE id = 'v_asset_ws_node_output_compare';
		UPDATE %1$I.sys_table SET context = '36', orderby = 4, alias = 'Selected Node Result', "source" = 'am'
		WHERE id = 'v_asset_ws_node_output';
		UPDATE %1$I.sys_table SET context = '36', orderby = 3, alias = 'Corporate Node Plan', "source" = 'am'
		WHERE id = 'v_asset_ws_node_corporate';
		UPDATE %1$I.sys_table SET context = '36', orderby = 2, alias = 'Node Planning Inputs', "source" = 'am'
		WHERE id = 'v_asset_ws_node_input';
		UPDATE %1$I.sys_table SET context = '36', orderby = 1, alias = 'Existing Node Inventory', "source" = 'am'
		WHERE id = 'ext_ws_node_asset';

		-- LINK layers
		UPDATE %1$I.sys_table SET context = '38', orderby = 5, alias = 'Comparison Link Result', "source" = 'am'
		WHERE id = 'v_asset_ws_link_output_compare';
		UPDATE %1$I.sys_table SET context = '38', orderby = 4, alias = 'Selected Link Result', "source" = 'am'
		WHERE id = 'v_asset_ws_link_output';
		UPDATE %1$I.sys_table SET context = '38', orderby = 3, alias = 'Corporate Link Plan', "source" = 'am'
		WHERE id = 'v_asset_ws_link_corporate';
		UPDATE %1$I.sys_table SET context = '38', orderby = 2, alias = 'Link Planning Inputs', "source" = 'am'
		WHERE id = 'v_asset_ws_link_input';
		UPDATE %1$I.sys_table SET context = '38', orderby = 1, alias = 'Existing Link Inventory', "source" = 'am'
		WHERE id = 'ext_ws_link_asset';

		-- CONFIG tables
		INSERT INTO %1$I.sys_table (id, descript, sys_role, project_template, context, orderby, alias, notify_action, isaudit, keepauditdays, "source", addparam) VALUES
			('config_catalog_def', 'Table to define the catalogs', 'role_om', NULL, '37', 4, 'Config catalog', NULL, NULL, NULL, 'am', NULL),
			('config_nodecatalog_def', 'Table to define the node catalogs', 'role_om', NULL, '37', 3, 'Config node catalog', NULL, NULL, NULL, 'am', NULL),
			('config_material_def', 'Table to define the materials', 'role_om', NULL, '37', 2, 'Config material', NULL, NULL, NULL, 'am', NULL),
			('config_engine_def', 'Table to define engines configuration', 'role_om', NULL, '37', 1, 'Config engine', NULL, NULL, NULL, 'am', NULL)
		ON CONFLICT (id) DO UPDATE SET context = EXCLUDED.context, orderby = EXCLUDED.orderby, alias = EXCLUDED.alias, "source" = EXCLUDED.source;
	$sys$, v_parent);
END $$
$gwstmt130$;
	EXECUTE $gwstmt131$
-- NODE Engine: Affected Arcs — weights in both iterations (tied to linked ARC result)
DELETE FROM am.config_engine
WHERE parameter = 'affected_arcs' AND asset_type = 'NODE'
$gwstmt131$;
	EXECUTE $gwstmt132$
DELETE FROM am.config_engine_def
WHERE parameter = 'affected_arcs' AND method = 'WM' AND asset_type = 'NODE'
$gwstmt132$;
	EXECUTE $gwstmt133$
INSERT INTO am.config_engine_def (
	parameter, value, method, round, descript, active, layoutname, layoutorder,
	label, datatype, widgettype, dv_querytext, dv_controls, ismandatory, iseditable,
	stylesheet, widgetcontrols, placeholder, standardvalue, asset_type
) VALUES
	('affected_arcs_1', '0.0', 'WM', NULL,
	 'Weight for nodes between arcs planned in the linked ARC result (share of adjacent arcs in that plan). Locked to 0 when no ARC result is linked.',
	 true, 'lyt_engine_1', 9, 'Affected arcs', 'float', 'text',
	 NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE'),
	('affected_arcs_2', '0.0', 'WM', NULL,
	 'Weight for nodes between arcs planned in the linked ARC result (share of adjacent arcs in that plan). Locked to 0 when no ARC result is linked.',
	 true, 'lyt_engine_2', 9, 'Affected arcs', 'float', 'text',
	 NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE')
ON CONFLICT (parameter, method, asset_type, project_type) DO UPDATE SET
	value = EXCLUDED.value,
	label = EXCLUDED.label,
	descript = EXCLUDED.descript,
	layoutname = EXCLUDED.layoutname,
	layoutorder = EXCLUDED.layoutorder
$gwstmt133$;
	EXECUTE $gwstmt134$
-- ext_ws_arc_asset: do not drop pipes missing node_add / arc_add (LEFT JOIN)
DO $$
DECLARE
	v_parent text;
BEGIN
	SELECT NULLIF(btrim(addparam->>'parentSchema'), '')
	INTO v_parent
	FROM am.sys_version
	ORDER BY id DESC
	LIMIT 1;

	IF v_parent IS NULL OR to_regnamespace(v_parent) IS NULL THEN
		RETURN;
	END IF;
	IF NOT EXISTS (
		SELECT 1 FROM information_schema.columns
		WHERE table_schema = v_parent AND table_name = 'arc' AND column_name = 'presszone_id'
	) THEN
		RETURN;
	END IF;

	EXECUTE format($view$
		CREATE OR REPLACE VIEW am.ext_ws_arc_asset AS
		WITH nodes AS MATERIALIZED (
			SELECT node.node_id,
				node_add.press_avg
			FROM %1$I.node
				LEFT JOIN %1$I.node_add ON node.node_id = node_add.node_id
				JOIN %1$I.vf_node ON vf_node.node_id = node.node_id
		), arcs AS MATERIALIZED (
			SELECT a_1.arc_id,
				a_1.node_2,
				a_1.sector_id,
				a_1.presszone_id,
				a_1.builtdate,
				a_1.arccat_id,
				a_1.pavcat_id,
				a_1.function_type,
				a_1.the_geom,
				a_1.code,
				a_1.expl_id,
				a_1.dma_id,
				n1.press_avg AS press1,
				a_1.state
			FROM %1$I.arc a_1
				LEFT JOIN nodes n1 ON n1.node_id = a_1.node_1
		)
		SELECT a.arc_id,
			a.sector_id,
			s.macrosector_id,
			a.presszone_id,
			a.builtdate,
			a.arccat_id,
			cat.dnom,
			cat.matcat_id,
			a.pavcat_id,
			a.function_type,
			a.code,
			a.expl_id,
			a.dma_id,
			a.press1,
			n2.press_avg AS press2,
			arc_add.flow_avg,
			a.the_geom
		FROM arcs a
			LEFT JOIN nodes n2 ON n2.node_id = a.node_2
			JOIN %1$I.vf_arc vf ON vf.arc_id = a.arc_id
			JOIN %1$I.sector s ON s.sector_id = a.sector_id
			JOIN %1$I.cat_arc cat ON cat.id::text = a.arccat_id::text
			LEFT JOIN %1$I.arc_add ON arc_add.arc_id = a.arc_id
		WHERE a.state = 1
	$view$, v_parent);
END $$
$gwstmt134$;
	EXECUTE $gwstmt135$
-- Force English Engine labels (ARC + NODE) so both asset types stay consistent
UPDATE am.config_engine_def AS t
SET label = v.label
FROM (
	VALUES
	('rleak_1', 'WM', 'Real breaks'),
	('rleak_2', 'WM', 'Real breaks'),
	('mleak_1', 'WM', 'Probability of failure'),
	('mleak_2', 'WM', 'Probability of failure'),
	('longevity_1', 'WM', 'Longevity'),
	('longevity_2', 'WM', 'Longevity'),
	('flow_1', 'WM', 'Circulating flow'),
	('flow_2', 'WM', 'Circulating flow'),
	('nrw_1', 'WM', 'NRW'),
	('nrw_2', 'WM', 'NRW'),
	('strategic_1', 'WM', 'Strategic'),
	('strategic_2', 'WM', 'Strategic'),
	('compliance_1', 'WM', 'Compliance'),
	('compliance_2', 'WM', 'Compliance'),
	('mincut_criticity_1', 'WM', 'Mincut criticity'),
	('mincut_criticity_2', 'WM', 'Mincut criticity'),
	('incident_history_1', 'WM', 'Incident history'),
	('incident_history_2', 'WM', 'Incident history'),
	('structural_condition_1', 'WM', 'Structural condition'),
	('structural_condition_2', 'WM', 'Structural condition'),
	('operational_condition_1', 'WM', 'Operational condition'),
	('operational_condition_2', 'WM', 'Operational condition'),
	('affected_users_1', 'WM', 'Affected users'),
	('affected_users_2', 'WM', 'Affected users'),
	('affected_arcs_1', 'WM', 'Affected arcs'),
	('affected_arcs_2', 'WM', 'Affected arcs')
) AS v(parameter, method, label)
WHERE t.parameter = v.parameter AND t.method = v.method
$gwstmt135$;
	EXECUTE $gwstmt136$
-- =============================================================================
-- Stage 3: WS LINK Weighted Method (ODT STAGE_3_ws_links — live AM names)
-- =============================================================================

ALTER TABLE am.config_engine_def DROP CONSTRAINT IF EXISTS config_engine_def_asset_type_check
$gwstmt136$;
	EXECUTE $gwstmt137$
ALTER TABLE am.config_engine_def
	ADD CONSTRAINT config_engine_def_asset_type_check CHECK (asset_type = ANY (ARRAY['ARC', 'NODE', 'LINK']))
$gwstmt137$;
	EXECUTE $gwstmt138$
ALTER TABLE am.config_engine DROP CONSTRAINT IF EXISTS config_engine_asset_type_check
$gwstmt138$;
	EXECUTE $gwstmt139$
ALTER TABLE am.config_engine
	ADD CONSTRAINT config_engine_asset_type_check CHECK (asset_type = ANY (ARRAY['ARC', 'NODE', 'LINK']))
$gwstmt139$;
	EXECUTE $gwstmt140$
CREATE TABLE IF NOT EXISTS am.config_linkcatalog_def (
	id serial PRIMARY KEY,
	linkcat_id varchar(30) NOT NULL,
	dnom numeric(12,2),
	cost_constr numeric(12,2),
	cost_repmain numeric(12,2),
	compliance integer,
	CONSTRAINT config_linkcatalog_def_linkcat_id UNIQUE (linkcat_id)
)
$gwstmt140$;
	EXECUTE $gwstmt141$
CREATE TABLE IF NOT EXISTS am.config_linkcatalog (
	linkcat_id varchar(30) NOT NULL,
	dnom numeric(12,2),
	cost_constr numeric(12,2),
	cost_repmain numeric(12,2),
	compliance integer,
	result_id integer NOT NULL,
	CONSTRAINT config_linkcatalog_pkey PRIMARY KEY (linkcat_id, result_id)
)
$gwstmt141$;
	EXECUTE $gwstmt142$
ALTER TABLE am.config_linkcatalog_def ADD COLUMN IF NOT EXISTS surface_type varchar(30)
$gwstmt142$;
	EXECUTE $gwstmt143$
ALTER TABLE am.config_linkcatalog_def ADD COLUMN IF NOT EXISTS default_length numeric(12,3)
$gwstmt143$;
	EXECUTE $gwstmt144$
ALTER TABLE am.config_linkcatalog ADD COLUMN IF NOT EXISTS surface_type varchar(30)
$gwstmt144$;
	EXECUTE $gwstmt145$
ALTER TABLE am.config_linkcatalog ADD COLUMN IF NOT EXISTS default_length numeric(12,3)
$gwstmt145$;
	EXECUTE $gwstmt146$
UPDATE am.config_linkcatalog_def SET default_length = 6 WHERE default_length IS NULL
$gwstmt146$;
	EXECUTE $gwstmt147$
CREATE TABLE IF NOT EXISTS am.config_linkmaterial_def (
	material character varying(50) NOT NULL,
	score numeric(12,3) NOT NULL,
	descript text,
	CONSTRAINT config_linkmaterial_def_pkey PRIMARY KEY (material)
)
$gwstmt147$;
	EXECUTE $gwstmt148$
CREATE TABLE IF NOT EXISTS am.ws_link_input (
	link_id int4 NOT NULL,
	connec_id int4,
	arc_id int4,
	age numeric(12,3),
	incident_count numeric(12,3),
	material_raw numeric(12,3),
	affected_users_raw numeric(12,3),
	parent_arc_selected_raw boolean,
	strategic boolean,
	compliance boolean,
	mandatory boolean DEFAULT false,
	data_quality integer,
	data_quality_obs varchar[],
	estimated_cost numeric(12,2),
	CONSTRAINT ws_link_input_pkey PRIMARY KEY (link_id)
)
$gwstmt148$;
	EXECUTE $gwstmt149$
CREATE INDEX IF NOT EXISTS ws_link_input_connec_idx ON am.ws_link_input (connec_id)
$gwstmt149$;
	EXECUTE $gwstmt150$
CREATE INDEX IF NOT EXISTS ws_link_input_arc_idx ON am.ws_link_input (arc_id)
$gwstmt150$;
	EXECUTE $gwstmt151$
CREATE TABLE IF NOT EXISTS am.ws_link_engine_wm (
	link_id int4 NOT NULL,
	result_id integer NOT NULL,
	longevity numeric(5,2),
	incident_history numeric(5,2),
	material_condition numeric(5,2),
	affected_users numeric(5,2),
	parent_arc_selected numeric(5,2),
	strategic numeric(5,2),
	compliance numeric(5,2),
	val_first double precision,
	val double precision,
	orderby integer,
	CONSTRAINT ws_link_engine_wm_pkey PRIMARY KEY (link_id, result_id)
)
$gwstmt151$;
	EXECUTE $gwstmt152$
CREATE INDEX IF NOT EXISTS ws_link_engine_wm_result_idx ON am.ws_link_engine_wm (result_id)
$gwstmt152$;
	EXECUTE $gwstmt153$
CREATE INDEX IF NOT EXISTS ws_link_engine_wm_orderby_idx ON am.ws_link_engine_wm (result_id, orderby)
$gwstmt153$;
	EXECUTE $gwstmt154$
CREATE TABLE IF NOT EXISTS am.ws_link_output (
	link_id int4 NOT NULL,
	result_id integer NOT NULL,
	connec_id int4,
	arc_id int4,
	sector_id integer,
	macrosector_id integer,
	presszone_id character varying(30),
	builtdate date,
	linkcat_id character varying(30),
	matcat_id character varying(30),
	the_geom public.geometry(LineString,SCHEMA_SRID),
	expl_id integer,
	dma_id integer,
	length numeric(12,3),
	longevity numeric(12,3),
	incident_history numeric(12,3),
	material_condition numeric(12,3),
	affected_users numeric(12,3),
	parent_arc_selected numeric(12,3),
	strategic boolean,
	mandatory boolean,
	compliance boolean,
	val_first double precision,
	val double precision,
	orderby integer,
	selected boolean DEFAULT false,
	expected_year integer,
	replacement_year integer,
	budget numeric(12,2),
	total numeric(12,2),
	estimated_cost numeric(12,2),
	comments text,
	data_quality_class varchar(20),
	CONSTRAINT ws_link_output_pkey PRIMARY KEY (link_id, result_id)
)
$gwstmt154$;
	EXECUTE $gwstmt155$
CREATE INDEX IF NOT EXISTS ws_link_output_result_idx ON am.ws_link_output (result_id)
$gwstmt155$;
	EXECUTE $gwstmt156$
CREATE INDEX IF NOT EXISTS ws_link_output_arc_idx ON am.ws_link_output (result_id, arc_id)
$gwstmt156$;
	EXECUTE $gwstmt157$
CREATE INDEX IF NOT EXISTS ws_link_output_connec_idx ON am.ws_link_output (result_id, connec_id)
$gwstmt157$;
	EXECUTE $gwstmt158$
GRANT ALL ON TABLE am.config_linkcatalog TO role_basic
$gwstmt158$;
	EXECUTE $gwstmt159$
GRANT ALL ON TABLE am.config_linkcatalog_def TO role_basic
$gwstmt159$;
	EXECUTE $gwstmt160$
GRANT ALL ON TABLE am.config_linkmaterial_def TO role_basic
$gwstmt160$;
	EXECUTE $gwstmt161$
GRANT ALL ON TABLE am.ws_link_input TO role_basic
$gwstmt161$;
	EXECUTE $gwstmt162$
GRANT ALL ON TABLE am.ws_link_engine_wm TO role_basic
$gwstmt162$;
	EXECUTE $gwstmt163$
GRANT ALL ON TABLE am.ws_link_output TO role_basic
$gwstmt163$;
	EXECUTE $gwstmt164$
INSERT INTO am.config_linkmaterial_def (material, score, descript) VALUES
	('PE', 2, 'Modern polyethylene'),
	('PVC', 3, 'PVC connection'),
	('GALVANIZED_STEEL', 7, 'Old galvanized steel'),
	('LEAD', 10, 'Lead connection'),
	('UNKNOWN', 5, 'Unknown material')
ON CONFLICT (material) DO NOTHING
$gwstmt164$;
	EXECUTE $gwstmt165$
INSERT INTO am.config_form_tableview VALUES ('priority_config', 'utils', 'config_linkcatalog_def', 'dnom', 0, true, NULL, NULL, '{"stretch": true}')
ON CONFLICT (objectname, columnname) DO NOTHING
$gwstmt165$;
	EXECUTE $gwstmt166$
INSERT INTO am.config_form_tableview VALUES ('priority_config', 'utils', 'config_linkcatalog_def', 'cost_constr', 1, true, NULL, 'Fixed cost', '{"stretch": true}')
ON CONFLICT (objectname, columnname) DO NOTHING
$gwstmt166$;
	EXECUTE $gwstmt167$
INSERT INTO am.config_form_tableview VALUES ('priority_config', 'utils', 'config_linkcatalog_def', 'cost_repmain', 2, true, NULL, 'Pipe cost (€/m)', '{"stretch": true}')
ON CONFLICT (objectname, columnname) DO NOTHING
$gwstmt167$;
	EXECUTE $gwstmt168$
INSERT INTO am.config_form_tableview VALUES ('priority_config', 'utils', 'config_linkcatalog_def', 'compliance', 3, true, NULL, NULL, '{"stretch": true}')
ON CONFLICT (objectname, columnname) DO NOTHING
$gwstmt168$;
	EXECUTE $gwstmt169$
INSERT INTO am.config_form_tableview VALUES ('priority_config', 'utils', 'config_linkcatalog_def', 'surface_type', 4, true, NULL, 'Surface', '{"stretch": true}')
ON CONFLICT (objectname, columnname) DO NOTHING
$gwstmt169$;
	EXECUTE $gwstmt170$
INSERT INTO am.config_form_tableview VALUES ('priority_config', 'utils', 'config_linkcatalog_def', 'default_length', 5, true, NULL, 'Default length (m)', '{"stretch": true}')
ON CONFLICT (objectname, columnname) DO NOTHING
$gwstmt170$;
	EXECUTE $gwstmt171$
DROP VIEW IF EXISTS am.v_asset_ws_link_output CASCADE
$gwstmt171$;
	EXECUTE $gwstmt172$
DROP VIEW IF EXISTS am.v_asset_ws_link_output_compare CASCADE
$gwstmt172$;
	EXECUTE $gwstmt173$
DROP VIEW IF EXISTS am.v_asset_ws_link_corporate CASCADE
$gwstmt173$;
	EXECUTE $gwstmt174$
CREATE OR REPLACE VIEW am.v_asset_ws_link_output AS
 SELECT o.link_id,
    o.result_id,
    o.connec_id,
    o.arc_id,
    o.sector_id,
    o.macrosector_id,
    o.presszone_id,
    o.builtdate,
    o.linkcat_id,
    o.matcat_id,
    o.expl_id,
    o.dma_id,
    o.length,
    o.longevity,
    o.incident_history,
    o.material_condition,
    o.affected_users,
    o.parent_arc_selected,
    o.strategic,
    o.mandatory,
    o.compliance,
    o.val_first,
    o.val,
    o.orderby,
    o.selected,
    o.expected_year,
    o.replacement_year,
    o.budget,
    o.total,
    o.estimated_cost,
    o.comments,
    o.data_quality_class,
    ao.val AS parent_arc_val,
    ao.orderby AS parent_arc_orderby,
    (ao.arc_id IS NOT NULL) AS parent_arc_selected_result,
    o.the_geom
   FROM am.ws_link_output o
     JOIN am.selector_result_main s ON (s.result_id = o.result_id)
     JOIN am.cat_result r ON r.result_id = o.result_id
     LEFT JOIN am.ws_arc_output ao ON ao.result_id = r.linked_arc_result_id AND ao.arc_id = o.arc_id
  WHERE (s.cur_user = (CURRENT_USER)::text)
$gwstmt174$;
	EXECUTE $gwstmt175$
CREATE OR REPLACE VIEW am.v_asset_ws_link_output_compare AS
 SELECT o.link_id,
    o.result_id,
    o.connec_id,
    o.arc_id,
    o.sector_id,
    o.macrosector_id,
    o.presszone_id,
    o.builtdate,
    o.linkcat_id,
    o.matcat_id,
    o.expl_id,
    o.dma_id,
    o.length,
    o.longevity,
    o.incident_history,
    o.material_condition,
    o.affected_users,
    o.parent_arc_selected,
    o.strategic,
    o.mandatory,
    o.compliance,
    o.val_first,
    o.val,
    o.orderby,
    o.selected,
    o.expected_year,
    o.replacement_year,
    o.budget,
    o.total,
    o.estimated_cost,
    o.comments,
    o.data_quality_class,
    ao.val AS parent_arc_val,
    ao.orderby AS parent_arc_orderby,
    (ao.arc_id IS NOT NULL) AS parent_arc_selected_result,
    o.the_geom
   FROM am.ws_link_output o
     JOIN am.selector_result_compare s ON (s.result_id = o.result_id)
     JOIN am.cat_result r ON r.result_id = o.result_id
     LEFT JOIN am.ws_arc_output ao ON ao.result_id = r.linked_arc_result_id AND ao.arc_id = o.arc_id
  WHERE (s.cur_user = (CURRENT_USER)::text)
$gwstmt175$;
	EXECUTE $gwstmt176$
CREATE OR REPLACE VIEW am.v_asset_ws_link_corporate AS
 SELECT o.link_id,
    o.result_id,
    o.connec_id,
    o.arc_id,
    o.sector_id,
    o.macrosector_id,
    o.presszone_id,
    o.builtdate,
    o.linkcat_id,
    o.matcat_id,
    o.expl_id,
    o.dma_id,
    o.length,
    o.longevity,
    o.incident_history,
    o.material_condition,
    o.affected_users,
    o.parent_arc_selected,
    o.strategic,
    o.mandatory,
    o.compliance,
    o.val_first,
    o.val,
    o.orderby,
    o.selected,
    o.expected_year,
    o.replacement_year,
    o.budget,
    o.total,
    o.estimated_cost,
    o.comments,
    o.data_quality_class,
    o.the_geom
   FROM am.ws_link_output o
     JOIN am.cat_result r ON r.result_id = o.result_id
  WHERE r.iscorporate = TRUE
$gwstmt176$;
	EXECUTE $gwstmt177$
GRANT ALL ON TABLE am.v_asset_ws_link_output TO role_basic
$gwstmt177$;
	EXECUTE $gwstmt178$
GRANT ALL ON TABLE am.v_asset_ws_link_output_compare TO role_basic
$gwstmt178$;
	EXECUTE $gwstmt179$
GRANT ALL ON TABLE am.v_asset_ws_link_corporate TO role_basic
$gwstmt179$;
	EXECUTE $gwstmt180$
INSERT INTO am.config_engine_def (
	parameter, value, method, round, descript, active, layoutname, layoutorder,
	label, datatype, widgettype, dv_querytext, dv_controls, ismandatory, iseditable,
	stylesheet, widgetcontrols, placeholder, standardvalue, asset_type
) VALUES
	('longevity_1', '0.34', 'WM', NULL, NULL, true, 'lyt_engine_1', 1, 'Longevity', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'LINK'),
	('incident_history_1', '0.33', 'WM', NULL, NULL, true, 'lyt_engine_1', 2, 'Incident history', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'LINK'),
	('material_condition_1', '0.33', 'WM', NULL, NULL, true, 'lyt_engine_1', 3, 'Material condition', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'LINK'),
	('affected_users_1', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_1', 4, 'Affected users', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'LINK'),
	('parent_arc_selected_1', '0.0', 'WM', NULL,
	 'Weight for links whose parent arc is selected in the linked ARC result. Locked to 0 when no ARC result is linked.',
	 true, 'lyt_engine_1', 5, 'Parent arc selected', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'LINK'),
	('strategic_1', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_1', 6, 'Strategic', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'LINK'),
	('compliance_1', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_1', 7, 'Compliance', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'LINK'),
	('longevity_2', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_2', 1, 'Longevity', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'LINK'),
	('incident_history_2', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_2', 2, 'Incident history', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'LINK'),
	('material_condition_2', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_2', 3, 'Material condition', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'LINK'),
	('affected_users_2', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_2', 4, 'Affected users', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'LINK'),
	('parent_arc_selected_2', '0.35', 'WM', NULL,
	 'Weight for links whose parent arc is selected in the linked ARC result. Locked to 0 when no ARC result is linked.',
	 true, 'lyt_engine_2', 5, 'Parent arc selected', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'LINK'),
	('strategic_2', '0.20', 'WM', NULL, NULL, true, 'lyt_engine_2', 6, 'Strategic', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'LINK'),
	('compliance_2', '0.20', 'WM', NULL, NULL, true, 'lyt_engine_2', 7, 'Compliance', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'LINK')
ON CONFLICT (parameter, method, asset_type, project_type) DO UPDATE SET
	value = EXCLUDED.value,
	label = EXCLUDED.label,
	descript = EXCLUDED.descript,
	layoutname = EXCLUDED.layoutname,
	layoutorder = EXCLUDED.layoutorder
$gwstmt180$;
	EXECUTE $gwstmt181$
-- ext_ws_link_asset + v_asset_ws_link_input when parent WS is known
DO $$
DECLARE
	v_parent text;
	v_has_builtdate boolean;
	v_has_linkcat boolean;
	v_visit text;
BEGIN
	SELECT NULLIF(btrim(addparam->>'parentSchema'), '')
	INTO v_parent
	FROM am.sys_version
	ORDER BY id DESC
	LIMIT 1;

	IF v_parent IS NULL OR to_regnamespace(v_parent) IS NULL THEN
		RETURN;
	END IF;
	IF NOT EXISTS (
		SELECT 1 FROM information_schema.columns
		WHERE table_schema = v_parent AND table_name = 'node' AND column_name = 'presszone_id'
	) THEN
		RETURN;
	END IF;

	SELECT EXISTS (
		SELECT 1 FROM information_schema.columns
		WHERE table_schema = v_parent AND table_name = 'link' AND column_name = 'builtdate'
	) INTO v_has_builtdate;
	SELECT EXISTS (
		SELECT 1 FROM information_schema.columns
		WHERE table_schema = v_parent AND table_name = 'link' AND column_name = 'linkcat_id'
	) INTO v_has_linkcat;

	v_visit := CASE WHEN to_regclass(format('%I.om_visit_x_link', v_parent)) IS NOT NULL
		THEN format(
			'(SELECT count(*)::numeric FROM %I.om_visit_x_link v WHERE v.link_id = l.link_id)',
			v_parent)
		ELSE 'NULL::numeric'
	END;

	EXECUTE format($view$
		CREATE OR REPLACE VIEW am.ext_ws_link_asset AS
		SELECT
			l.link_id,
			CASE WHEN upper(trim(l.feature_type)) = 'CONNEC' AND l.feature_id::text ~ '^[0-9]+$'
				THEN l.feature_id::text::integer END AS connec_id,
			CASE WHEN upper(trim(l.exit_type)) = 'ARC' AND l.exit_id::text ~ '^[0-9]+$'
				THEN l.exit_id::text::integer END AS arc_id,
			%s AS linkcat_id,
			cat.matcat_id,
			cat.dnom,
			l.state,
			l.expl_id,
			l.sector_id,
			s.macrosector_id,
			l.dma_id,
			l.presszone_id,
			%s AS builtdate,
			ST_Length(l.the_geom)::numeric AS length,
			CASE WHEN %s IS NULL THEN NULL
				ELSE EXTRACT(YEAR FROM age(CURRENT_DATE, %s))::numeric
			END AS age,
			mat.score AS material_raw_src,
			COALESCE(NULLIF(c.n_hydrometer, 0), NULLIF(c.n_inhabitants, 0), 1)::numeric AS affected_users_raw_src,
			%s AS incident_count_src,
			c.conneccat_id AS connecat_id,
			c.dataquality AS data_quality_src,
			c.dataquality_obs AS data_quality_obs_src,
			l.the_geom
		FROM %I.link l
			JOIN %I.sector s ON s.sector_id = l.sector_id
			LEFT JOIN %I.cat_link cat ON cat.id::text = %s::text
			LEFT JOIN am.config_linkmaterial_def mat ON mat.material = cat.matcat_id
			LEFT JOIN %I.connec c ON upper(trim(l.feature_type)) = 'CONNEC'
				AND l.feature_id::text = c.connec_id::text
		WHERE l.state = 1
	$view$,
		CASE WHEN v_has_linkcat THEN 'l.linkcat_id' ELSE 'NULL::varchar' END,
		CASE WHEN v_has_builtdate THEN 'l.builtdate' ELSE 'NULL::date' END,
		CASE WHEN v_has_builtdate THEN 'l.builtdate' ELSE 'NULL::date' END,
		CASE WHEN v_has_builtdate THEN 'l.builtdate' ELSE 'NULL::date' END,
		v_visit,
		v_parent, v_parent, v_parent,
		CASE WHEN v_has_linkcat THEN 'l.linkcat_id' ELSE 'NULL::varchar' END,
		v_parent
	);

	EXECUTE $view$
		DROP VIEW IF EXISTS am.v_asset_ws_link_input CASCADE;
		CREATE VIEW am.v_asset_ws_link_input AS
		 SELECT a.link_id,
		    a.connec_id,
		    a.arc_id,
		    COALESCE(i.age, a.age) AS age,
		    COALESCE(i.incident_count, a.incident_count_src) AS incident_count,
		    COALESCE(i.material_raw, a.material_raw_src) AS material_raw,
		    COALESCE(i.affected_users_raw, a.affected_users_raw_src) AS affected_users_raw,
		    i.parent_arc_selected_raw,
		    i.strategic,
		    i.compliance,
		    COALESCE(i.mandatory, false) AS mandatory,
		    COALESCE(i.data_quality, a.data_quality_src) AS data_quality,
		    COALESCE(i.data_quality_obs, a.data_quality_obs_src) AS data_quality_obs,
		    i.estimated_cost,
		    a.linkcat_id,
		    a.matcat_id,
		    a.dnom,
		    a.connecat_id,
		    a.state,
		    a.builtdate,
		    a.length,
		    a.expl_id,
		    a.macrosector_id,
		    a.sector_id,
		    a.presszone_id,
		    a.dma_id,
		    a.the_geom
		   FROM (am.ext_ws_link_asset a
		     LEFT JOIN am.ws_link_input i USING (link_id));

		CREATE RULE v_asset_ws_link_input_update AS ON UPDATE TO am.v_asset_ws_link_input
		 DO INSTEAD
		 INSERT INTO am.ws_link_input (link_id, connec_id, arc_id, mandatory, strategic,
		    incident_count, material_raw, affected_users_raw, compliance, estimated_cost)
		 VALUES (NEW.link_id, NEW.connec_id, NEW.arc_id, NEW.mandatory, NEW.strategic,
		    NEW.incident_count, NEW.material_raw, NEW.affected_users_raw,
		    NEW.compliance, NEW.estimated_cost)
		 ON CONFLICT(link_id) DO
		 UPDATE SET mandatory = EXCLUDED.mandatory,
		    strategic = EXCLUDED.strategic,
		    incident_count = EXCLUDED.incident_count,
		    material_raw = EXCLUDED.material_raw,
		    affected_users_raw = EXCLUDED.affected_users_raw,
		    compliance = EXCLUDED.compliance,
		    estimated_cost = EXCLUDED.estimated_cost;
	$view$;

	IF NOT EXISTS (SELECT 1 FROM am.config_linkcatalog_def LIMIT 1) THEN
		EXECUTE format($seed$
			INSERT INTO am.config_linkcatalog_def (linkcat_id, dnom, cost_constr, cost_repmain, compliance)
			SELECT id,
				NULLIF(regexp_replace(COALESCE(dnom, ''), '[^0-9\.]', '', 'g'), '')::NUMERIC,
				0,
				0,
				10
			FROM %1$I.cat_link
			WHERE active IS DISTINCT FROM FALSE
			ON CONFLICT (linkcat_id) DO NOTHING
		$seed$, v_parent);
	END IF;

	EXECUTE format($trg$
		CREATE OR REPLACE FUNCTION %1$I.gw_trg_asset_cat_link() RETURNS trigger AS $BODY$
		BEGIN
			EXECUTE 'SET search_path TO '||quote_literal(TG_TABLE_SCHEMA)||', public';
			IF TG_OP = 'INSERT' THEN
				INSERT INTO am.config_linkcatalog_def (linkcat_id, dnom)
				VALUES (
					NEW.id,
					NULLIF(regexp_replace(COALESCE(NEW.dnom, ''), '[^0-9\.]', '', 'g'), '')::numeric
				)
				ON CONFLICT (linkcat_id) DO NOTHING;
				RETURN NEW;
			ELSIF TG_OP = 'UPDATE' THEN
				UPDATE am.config_linkcatalog_def
				SET dnom = NULLIF(regexp_replace(COALESCE(NEW.dnom, ''), '[^0-9\.]', '', 'g'), '')::numeric
				WHERE linkcat_id = OLD.id;
				RETURN NEW;
			END IF;
		END;
		$BODY$ LANGUAGE plpgsql VOLATILE COST 100;
		DROP TRIGGER IF EXISTS gw_trg_asset_cat_link ON %1$I.cat_link;
		CREATE TRIGGER gw_trg_asset_cat_link AFTER INSERT OR UPDATE OF dnom ON %1$I.cat_link
		FOR EACH ROW EXECUTE PROCEDURE %1$I.gw_trg_asset_cat_link();
	$trg$, v_parent);

	GRANT ALL ON TABLE am.ext_ws_link_asset TO role_basic;
	GRANT ALL ON TABLE am.v_asset_ws_link_input TO role_basic;

	EXECUTE format($sys$
		INSERT INTO %1$I.config_typevalue (typevalue, id, idval, addparam)
		VALUES ('sys_table_context', '38', '["AM", "LINK"]', '{"orderBy": 37}')
		ON CONFLICT (typevalue, id) DO UPDATE SET idval = EXCLUDED.idval, addparam = EXCLUDED.addparam;
		UPDATE %1$I.config_typevalue SET addparam = '{"orderBy": 38}'
		WHERE typevalue = 'sys_table_context' AND id = '37';

		INSERT INTO %1$I.sys_table (id, descript, sys_role, project_template, context, orderby, alias, notify_action, isaudit, keepauditdays, "source", addparam)
		VALUES('v_asset_ws_link_output_compare', 'id', 'role_om', NULL, '38', 5, 'Comparison Link Result', NULL, NULL, NULL, 'am', '{"refreshSymbology": true, "allOthers": false, "symbolField": "replacement_year"}')
		ON CONFLICT (id) DO UPDATE SET context = EXCLUDED.context, orderby = EXCLUDED.orderby, alias = EXCLUDED.alias, addparam = EXCLUDED.addparam, "source" = EXCLUDED.source;
		INSERT INTO %1$I.sys_table (id, descript, sys_role, project_template, context, orderby, alias, notify_action, isaudit, keepauditdays, "source", addparam)
		VALUES('v_asset_ws_link_output', 'id', 'role_om', NULL, '38', 4, 'Selected Link Result', NULL, NULL, NULL, 'am', '{"refreshSymbology": true, "allOthers": false, "symbolField": "replacement_year"}')
		ON CONFLICT (id) DO UPDATE SET context = EXCLUDED.context, orderby = EXCLUDED.orderby, alias = EXCLUDED.alias, addparam = EXCLUDED.addparam, "source" = EXCLUDED.source;
		INSERT INTO %1$I.sys_table (id, descript, sys_role, project_template, context, orderby, alias, notify_action, isaudit, keepauditdays, "source", addparam)
		VALUES('v_asset_ws_link_corporate', 'id', 'role_om', NULL, '38', 3, 'Corporate Link Plan', NULL, NULL, NULL, 'am', NULL)
		ON CONFLICT (id) DO UPDATE SET context = EXCLUDED.context, orderby = EXCLUDED.orderby, alias = EXCLUDED.alias, "source" = EXCLUDED.source;
		INSERT INTO %1$I.sys_table (id, descript, sys_role, project_template, context, orderby, alias, notify_action, isaudit, keepauditdays, "source", addparam)
		VALUES('v_asset_ws_link_input', 'id', 'role_om', NULL, '38', 2, 'Link Planning Inputs', NULL, NULL, NULL, 'am', NULL)
		ON CONFLICT (id) DO UPDATE SET context = EXCLUDED.context, orderby = EXCLUDED.orderby, alias = EXCLUDED.alias, "source" = EXCLUDED.source;
		INSERT INTO %1$I.sys_table (id, descript, sys_role, project_template, context, orderby, alias, notify_action, isaudit, keepauditdays, "source", addparam)
		VALUES('ext_ws_link_asset', 'id', 'role_om', NULL, '38', 1, 'Existing Link Inventory', NULL, NULL, NULL, 'am', NULL)
		ON CONFLICT (id) DO UPDATE SET context = EXCLUDED.context, orderby = EXCLUDED.orderby, alias = EXCLUDED.alias, "source" = EXCLUDED.source;

		INSERT INTO %1$I.sys_style (layername, styleconfig_id, styletype, stylevalue, active)
		SELECT 'v_asset_ws_link_output', styleconfig_id, styletype, stylevalue, active
		FROM %1$I.sys_style
		WHERE layername = 'v_asset_ws_arc_output' AND styleconfig_id = 101
		ON CONFLICT (layername, styleconfig_id) DO NOTHING;
		INSERT INTO %1$I.sys_style (layername, styleconfig_id, styletype, stylevalue, active)
		SELECT 'v_asset_ws_link_output_compare', styleconfig_id, styletype, stylevalue, active
		FROM %1$I.sys_style
		WHERE layername = 'v_asset_ws_arc_output_compare' AND styleconfig_id = 101
		ON CONFLICT (layername, styleconfig_id) DO NOTHING;
	$sys$, v_parent);
END $$
$gwstmt181$;
	EXECUTE $gwstmt182$
-- Stage 4 prep: WS|UD discriminator column in result manager
INSERT INTO am.config_form_tableview VALUES (
	'priority_manager', 'utils', 'cat_result', 'project_type', 16, true, NULL, 'Project', '{"stretch": true}'
) ON CONFLICT (objectname, columnname) DO UPDATE
	SET alias = EXCLUDED.alias, visible = EXCLUDED.visible, columnindex = EXCLUDED.columnindex
$gwstmt182$;
	EXECUTE $gwstmt183$
-- Stage 4: UD work tables (idempotent; fresh base.sql already has them)
CREATE TABLE IF NOT EXISTS am.ud_arc_input (
    arc_id varchar(16) NOT NULL,
    age numeric(12,3),
    incident_count numeric(12,3),
    structural_raw numeric(12,3),
    operational_raw numeric(12,3),
    dwf_raw numeric(12,3),
    storm_raw numeric(12,3),
    strategic boolean,
    compliance boolean,
    mandatory boolean DEFAULT false,
    data_quality integer,
    data_quality_obs varchar[],
    estimated_cost numeric(12,2),
    CONSTRAINT ud_arc_input_pkey PRIMARY KEY (arc_id)
)
$gwstmt183$;
	EXECUTE $gwstmt184$
CREATE TABLE IF NOT EXISTS am.ud_arc_engine_wm (
    arc_id varchar(16) NOT NULL,
    result_id integer NOT NULL,
    longevity numeric(5,2),
    incident_history numeric(5,2),
    structural_condition numeric(5,2),
    operational_condition numeric(5,2),
    dwf_impact numeric(5,2),
    storm_impact numeric(5,2),
    strategic numeric(5,2),
    compliance numeric(5,2),
    val_first double precision,
    val double precision,
    orderby integer,
    CONSTRAINT ud_arc_engine_wm_pkey PRIMARY KEY (arc_id, result_id)
)
$gwstmt184$;
	EXECUTE $gwstmt185$
CREATE TABLE IF NOT EXISTS am.ud_arc_output (
    arc_id varchar(16) NOT NULL,
    result_id integer NOT NULL,
    sector_id integer,
    macrosector_id integer,
    drainzone_id character varying(30),
    presszone_id character varying(30),
    builtdate date,
    arccat_id character varying(30),
    dnom character varying(16),
    matcat_id character varying(30),
    function_type character varying(50),
    the_geom public.geometry(multilinestring,SCHEMA_SRID),
    code character varying(50),
    expl_id integer,
    dma_id integer,
    longevity numeric(12,3),
    incident_history numeric(12,3),
    structural_condition numeric(12,3),
    operational_condition numeric(12,3),
    dwf numeric(12,3),
    storm numeric(12,3),
    strategic boolean,
    mandatory boolean,
    compliance boolean,
    val double precision,
    orderby integer,
    selected boolean DEFAULT false,
    expected_year integer,
    replacement_year integer,
    budget numeric(12,2),
    total numeric(12,2),
    estimated_cost numeric(12,2),
    length numeric(12,3),
    comments text,
    data_quality_class varchar(20),
    CONSTRAINT ud_arc_output_pkey PRIMARY KEY (arc_id, result_id)
)
$gwstmt185$;
	EXECUTE $gwstmt186$
CREATE TABLE IF NOT EXISTS am.ud_node_input (
    node_id varchar(16) NOT NULL,
    age numeric(12,3),
    incident_count numeric(12,3),
    structural_raw numeric(12,3),
    operational_raw numeric(12,3),
    dwf_raw numeric(12,3),
    storm_raw numeric(12,3),
    strategic boolean,
    compliance boolean,
    mandatory boolean DEFAULT false,
    data_quality integer,
    data_quality_obs varchar[],
    estimated_cost numeric(12,2),
    CONSTRAINT ud_node_input_pkey PRIMARY KEY (node_id)
)
$gwstmt186$;
	EXECUTE $gwstmt187$
CREATE TABLE IF NOT EXISTS am.ud_node_engine_wm (
    node_id varchar(16) NOT NULL,
    result_id integer NOT NULL,
    longevity numeric(5,2),
    incident_history numeric(5,2),
    structural_condition numeric(5,2),
    operational_condition numeric(5,2),
    dwf_impact numeric(5,2),
    storm_impact numeric(5,2),
    strategic numeric(5,2),
    compliance numeric(5,2),
    val_first double precision,
    val double precision,
    orderby integer,
    CONSTRAINT ud_node_engine_wm_pkey PRIMARY KEY (node_id, result_id)
)
$gwstmt187$;
	EXECUTE $gwstmt188$
CREATE TABLE IF NOT EXISTS am.ud_node_output (
    node_id varchar(16) NOT NULL,
    result_id integer NOT NULL,
    sector_id integer,
    macrosector_id integer,
    drainzone_id character varying(30),
    presszone_id character varying(30),
    builtdate date,
    nodecat_id character varying(30),
    node_type character varying(30),
    the_geom public.geometry(point,SCHEMA_SRID),
    code character varying(50),
    expl_id integer,
    dma_id integer,
    longevity numeric(12,3),
    incident_history numeric(12,3),
    structural_condition numeric(12,3),
    operational_condition numeric(12,3),
    dwf numeric(12,3),
    storm numeric(12,3),
    strategic boolean,
    mandatory boolean,
    compliance boolean,
    val double precision,
    orderby integer,
    selected boolean DEFAULT false,
    expected_year integer,
    replacement_year integer,
    budget numeric(12,2),
    total numeric(12,2),
    estimated_cost numeric(12,2),
    comments text,
    data_quality_class varchar(20),
    CONSTRAINT ud_node_output_pkey PRIMARY KEY (node_id, result_id)
)
$gwstmt188$;
	EXECUTE $gwstmt189$
-- Current base already creates these views with the plan columns (recommended_action, ...).
-- CREATE OR REPLACE cannot drop columns, so skip when that newer shape is already there.
DO $ud_output_views$
BEGIN
	IF EXISTS (
		SELECT 1 FROM information_schema.columns
		WHERE table_schema = 'am' AND table_name = 'v_asset_ud_arc_output' AND column_name = 'recommended_action'
	) THEN
		RETURN;
	END IF;

	EXECUTE $v$
		CREATE OR REPLACE VIEW am.v_asset_ud_arc_output AS
		 SELECT o.arc_id, o.result_id, o.sector_id, o.macrosector_id, o.drainzone_id, o.presszone_id,
		    o.builtdate, o.arccat_id, o.dnom, o.matcat_id, o.function_type, o.code, o.expl_id, o.dma_id,
		    o.longevity, o.incident_history, o.structural_condition, o.operational_condition,
		    o.dwf, o.storm, o.strategic, o.mandatory, o.compliance, o.val, o.orderby, o.selected,
		    o.expected_year, o.replacement_year, o.budget, o.total, o.estimated_cost, o.length,
		    o.comments, o.data_quality_class, o.the_geom
		   FROM am.ud_arc_output o
		     JOIN am.selector_result_main s ON (s.result_id = o.result_id)
		  WHERE (s.cur_user = (CURRENT_USER)::text)
	$v$;
	EXECUTE $v$
		CREATE OR REPLACE VIEW am.v_asset_ud_arc_output_compare AS
		 SELECT o.arc_id, o.result_id, o.sector_id, o.macrosector_id, o.drainzone_id, o.presszone_id,
		    o.builtdate, o.arccat_id, o.dnom, o.matcat_id, o.function_type, o.code, o.expl_id, o.dma_id,
		    o.longevity, o.incident_history, o.structural_condition, o.operational_condition,
		    o.dwf, o.storm, o.strategic, o.mandatory, o.compliance, o.val, o.orderby, o.selected,
		    o.expected_year, o.replacement_year, o.budget, o.total, o.estimated_cost, o.length,
		    o.comments, o.data_quality_class, o.the_geom
		   FROM am.ud_arc_output o
		     JOIN am.selector_result_compare s ON (s.result_id = o.result_id)
		  WHERE (s.cur_user = (CURRENT_USER)::text)
	$v$;
	EXECUTE $v$
		CREATE OR REPLACE VIEW am.v_asset_ud_arc_corporate AS
		 SELECT o.arc_id, o.result_id, o.sector_id, o.macrosector_id, o.drainzone_id, o.presszone_id,
		    o.builtdate, o.arccat_id, o.dnom, o.matcat_id, o.function_type, o.code, o.expl_id, o.dma_id,
		    o.longevity, o.incident_history, o.structural_condition, o.operational_condition,
		    o.dwf, o.storm, o.strategic, o.mandatory, o.compliance, o.val, o.orderby, o.selected,
		    o.expected_year, o.replacement_year, o.budget, o.total, o.estimated_cost, o.length,
		    o.comments, o.data_quality_class, o.the_geom
		   FROM am.ud_arc_output o
		     JOIN am.cat_result r ON r.result_id = o.result_id
		  WHERE r.iscorporate = TRUE
	$v$;
	EXECUTE $v$
		CREATE OR REPLACE VIEW am.v_asset_ud_node_output AS
		 SELECT o.node_id, o.result_id, o.sector_id, o.macrosector_id, o.drainzone_id, o.presszone_id,
		    o.builtdate, o.nodecat_id, o.node_type, o.code, o.expl_id, o.dma_id,
		    o.longevity, o.incident_history, o.structural_condition, o.operational_condition,
		    o.dwf, o.storm, o.strategic, o.mandatory, o.compliance, o.val, o.orderby, o.selected,
		    o.expected_year, o.replacement_year, o.budget, o.total, o.estimated_cost,
		    o.comments, o.data_quality_class, o.the_geom
		   FROM am.ud_node_output o
		     JOIN am.selector_result_main s ON (s.result_id = o.result_id)
		  WHERE (s.cur_user = (CURRENT_USER)::text)
	$v$;
	EXECUTE $v$
		CREATE OR REPLACE VIEW am.v_asset_ud_node_output_compare AS
		 SELECT o.node_id, o.result_id, o.sector_id, o.macrosector_id, o.drainzone_id, o.presszone_id,
		    o.builtdate, o.nodecat_id, o.node_type, o.code, o.expl_id, o.dma_id,
		    o.longevity, o.incident_history, o.structural_condition, o.operational_condition,
		    o.dwf, o.storm, o.strategic, o.mandatory, o.compliance, o.val, o.orderby, o.selected,
		    o.expected_year, o.replacement_year, o.budget, o.total, o.estimated_cost,
		    o.comments, o.data_quality_class, o.the_geom
		   FROM am.ud_node_output o
		     JOIN am.selector_result_compare s ON (s.result_id = o.result_id)
		  WHERE (s.cur_user = (CURRENT_USER)::text)
	$v$;
	EXECUTE $v$
		CREATE OR REPLACE VIEW am.v_asset_ud_node_corporate AS
		 SELECT o.node_id, o.result_id, o.sector_id, o.macrosector_id, o.drainzone_id, o.presszone_id,
		    o.builtdate, o.nodecat_id, o.node_type, o.code, o.expl_id, o.dma_id,
		    o.longevity, o.incident_history, o.structural_condition, o.operational_condition,
		    o.dwf, o.storm, o.strategic, o.mandatory, o.compliance, o.val, o.orderby, o.selected,
		    o.expected_year, o.replacement_year, o.budget, o.total, o.estimated_cost,
		    o.comments, o.data_quality_class, o.the_geom
		   FROM am.ud_node_output o
		     JOIN am.cat_result r ON r.result_id = o.result_id
		  WHERE r.iscorporate = TRUE
	$v$;
END
$ud_output_views$
$gwstmt189$;
	EXECUTE $gwstmt190$
GRANT ALL ON TABLE am.ud_arc_input TO role_basic
$gwstmt190$;
	EXECUTE $gwstmt191$
GRANT ALL ON TABLE am.ud_arc_engine_wm TO role_basic
$gwstmt191$;
	EXECUTE $gwstmt192$
GRANT ALL ON TABLE am.ud_arc_output TO role_basic
$gwstmt192$;
	EXECUTE $gwstmt193$
GRANT ALL ON TABLE am.ud_node_input TO role_basic
$gwstmt193$;
	EXECUTE $gwstmt194$
GRANT ALL ON TABLE am.ud_node_engine_wm TO role_basic
$gwstmt194$;
	EXECUTE $gwstmt195$
GRANT ALL ON TABLE am.ud_node_output TO role_basic
$gwstmt195$;
	EXECUTE $gwstmt196$
GRANT ALL ON TABLE am.v_asset_ud_arc_output TO role_basic
$gwstmt196$;
	EXECUTE $gwstmt197$
GRANT ALL ON TABLE am.v_asset_ud_arc_output_compare TO role_basic
$gwstmt197$;
	EXECUTE $gwstmt198$
GRANT ALL ON TABLE am.v_asset_ud_arc_corporate TO role_basic
$gwstmt198$;
	EXECUTE $gwstmt199$
GRANT ALL ON TABLE am.v_asset_ud_node_output TO role_basic
$gwstmt199$;
	EXECUTE $gwstmt200$
GRANT ALL ON TABLE am.v_asset_ud_node_output_compare TO role_basic
$gwstmt200$;
	EXECUTE $gwstmt201$
GRANT ALL ON TABLE am.v_asset_ud_node_corporate TO role_basic
$gwstmt201$;
	EXECUTE $gwstmt202$
INSERT INTO am.config_engine_def (
    parameter, value, method, round, descript, active, layoutname, layoutorder,
    label, datatype, widgettype, dv_querytext, dv_controls, ismandatory, iseditable,
    stylesheet, widgetcontrols, placeholder, standardvalue, asset_type, project_type
) VALUES
    ('longevity_1', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_1', 1, 'Longevity', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'ARC', 'UD'),
    ('incident_history_1', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_1', 2, 'Incident history', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'ARC', 'UD'),
    ('structural_condition_1', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_1', 3, 'Structural condition', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'ARC', 'UD'),
    ('operational_condition_1', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_1', 4, 'Operational condition', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'ARC', 'UD'),
    ('dwf_impact_1', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_1', 5, 'DWF impact', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'ARC', 'UD'),
    ('storm_impact_1', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_1', 6, 'Storm impact', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'ARC', 'UD'),
    ('strategic_1', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_1', 7, 'Strategic', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'ARC', 'UD'),
    ('compliance_1', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_1', 8, 'Compliance', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'ARC', 'UD'),
    ('longevity_2', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_2', 1, 'Longevity', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'ARC', 'UD'),
    ('incident_history_2', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_2', 2, 'Incident history', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'ARC', 'UD'),
    ('structural_condition_2', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_2', 3, 'Structural condition', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'ARC', 'UD'),
    ('operational_condition_2', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_2', 4, 'Operational condition', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'ARC', 'UD'),
    ('dwf_impact_2', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_2', 5, 'DWF impact', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'ARC', 'UD'),
    ('storm_impact_2', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_2', 6, 'Storm impact', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'ARC', 'UD'),
    ('strategic_2', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_2', 7, 'Strategic', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'ARC', 'UD'),
    ('compliance_2', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_2', 8, 'Compliance', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'ARC', 'UD'),
    ('longevity_1', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_1', 1, 'Longevity', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE', 'UD'),
    ('incident_history_1', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_1', 2, 'Incident history', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE', 'UD'),
    ('structural_condition_1', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_1', 3, 'Structural condition', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE', 'UD'),
    ('operational_condition_1', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_1', 4, 'Operational condition', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE', 'UD'),
    ('dwf_impact_1', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_1', 5, 'DWF impact', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE', 'UD'),
    ('storm_impact_1', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_1', 6, 'Storm impact', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE', 'UD'),
    ('strategic_1', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_1', 7, 'Strategic', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE', 'UD'),
    ('compliance_1', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_1', 8, 'Compliance', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE', 'UD'),
    ('longevity_2', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_2', 1, 'Longevity', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE', 'UD'),
    ('incident_history_2', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_2', 2, 'Incident history', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE', 'UD'),
    ('structural_condition_2', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_2', 3, 'Structural condition', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE', 'UD'),
    ('operational_condition_2', '0.0', 'WM', NULL, NULL, true, 'lyt_engine_2', 4, 'Operational condition', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE', 'UD'),
    ('dwf_impact_2', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_2', 5, 'DWF impact', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE', 'UD'),
    ('storm_impact_2', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_2', 6, 'Storm impact', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE', 'UD'),
    ('strategic_2', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_2', 7, 'Strategic', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE', 'UD'),
    ('compliance_2', '0.25', 'WM', NULL, NULL, true, 'lyt_engine_2', 8, 'Compliance', 'float', 'text', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'NODE', 'UD')
ON CONFLICT (parameter, method, asset_type, project_type) DO NOTHING
$gwstmt202$;
	EXECUTE $gwstmt203$
-- Stage 4: EN 13508-2 pathologies → cond/om + intervention cost
-- Metres of pipe covered by one observation. A single pk, with no start and end, is 0.
CREATE OR REPLACE FUNCTION am.gw_fct_am_ud_extent_m(p_pk_start numeric, p_pk_end numeric, p_pk numeric)
RETURNS numeric LANGUAGE sql IMMUTABLE AS $function$
	SELECT CASE
		WHEN p_pk_start IS NOT NULL AND p_pk_end IS NOT NULL THEN GREATEST(p_pk_end - p_pk_start, 0)
		ELSE 0
	END;
$function$
$gwstmt203$;
	EXECUTE $gwstmt204$
-- 1.0 under 10% of the arc, 1.1 up to 50%, 1.2 above that. No length or no extent stays 1.0.
CREATE OR REPLACE FUNCTION am.gw_fct_am_ud_extent_factor(p_extent_m numeric, p_arc_length numeric)
RETURNS numeric LANGUAGE sql IMMUTABLE AS $function$
	SELECT CASE
		WHEN p_arc_length IS NULL OR p_arc_length <= 0 OR COALESCE(p_extent_m, 0) <= 0 THEN 1.0
		WHEN (p_extent_m / p_arc_length) < 0.10 THEN 1.0
		WHEN (p_extent_m / p_arc_length) <= 0.50 THEN 1.1
		ELSE 1.2
	END;
$function$
$gwstmt204$;
	EXECUTE $gwstmt205$
-- AWARE score: severity times the extent factor, capped at 5. MAINTENANCE never calls this.
CREATE OR REPLACE FUNCTION am.gw_fct_am_ud_observation_score(p_severity integer, p_extent_m numeric, p_arc_length numeric)
RETURNS numeric LANGUAGE sql IMMUTABLE AS $function$
	SELECT LEAST(5::numeric, COALESCE(p_severity, 1)::numeric * am.gw_fct_am_ud_extent_factor(p_extent_m, p_arc_length));
$function$
$gwstmt205$;
	EXECUTE $gwstmt206$
-- Catalog intervention for this severity: s1..s5 are intervention_s1..intervention_s5.
CREATE OR REPLACE FUNCTION am.gw_fct_am_ud_intervention(p_severity integer, p_s1 varchar, p_s2 varchar, p_s3 varchar, p_s4 varchar, p_s5 varchar)
RETURNS varchar LANGUAGE sql IMMUTABLE AS $function$
	SELECT CASE COALESCE(p_severity, 1)
		WHEN 1 THEN p_s1 WHEN 2 THEN p_s2 WHEN 3 THEN p_s3 WHEN 4 THEN p_s4 ELSE p_s5
	END;
$function$
$gwstmt206$;
	EXECUTE $gwstmt207$
-- Unit price times metres. MAINTENANCE is 0. A point defect (extent 0) is billed as 1 m.
CREATE OR REPLACE FUNCTION am.gw_fct_am_ud_defect_cost(
	p_intervention varchar, p_extent_m numeric, p_cost_repmain numeric, p_cost_rehab numeric, p_cost_constr numeric
)
RETURNS numeric LANGUAGE sql IMMUTABLE AS $function$
	SELECT CASE COALESCE(p_intervention, '')
		WHEN 'MAINTENANCE' THEN 0::numeric
		WHEN 'SPOT_REPAIR' THEN COALESCE(p_cost_repmain, 0) * GREATEST(COALESCE(p_extent_m, 0), 1)
		WHEN 'REHABILITATION' THEN COALESCE(p_cost_rehab, p_cost_repmain, 0) * GREATEST(COALESCE(p_extent_m, 0), 1)
		WHEN 'FULL_REPLACEMENT' THEN COALESCE(p_cost_constr, 0) * GREATEST(COALESCE(p_extent_m, 0), 1)
		ELSE 0::numeric
	END;
$function$
$gwstmt207$;
	EXECUTE $gwstmt208$
ALTER TABLE am.config_catalog_def ADD COLUMN IF NOT EXISTS cost_rehab numeric(12,2)
$gwstmt208$;
	EXECUTE $gwstmt209$
ALTER TABLE am.config_catalog ADD COLUMN IF NOT EXISTS cost_rehab numeric(12,2)
$gwstmt209$;
	EXECUTE $gwstmt210$
ALTER TABLE am.config_nodecatalog_def ADD COLUMN IF NOT EXISTS cost_rehab numeric(12,2)
$gwstmt210$;
	EXECUTE $gwstmt211$
ALTER TABLE am.config_nodecatalog ADD COLUMN IF NOT EXISTS cost_rehab numeric(12,2)
$gwstmt211$;
	EXECUTE $gwstmt212$
ALTER TABLE am.ud_arc_input ADD COLUMN IF NOT EXISTS inspection_id bigint
$gwstmt212$;
	EXECUTE $gwstmt213$
ALTER TABLE am.ud_arc_input ADD COLUMN IF NOT EXISTS inspection_date date
$gwstmt213$;
	EXECUTE $gwstmt214$
INSERT INTO am.config_form_tableview VALUES ('priority_config', 'utils', 'config_catalog_def', 'cost_rehab', 2, true, NULL, 'Rehabilitation', '{"stretch": true}')
ON CONFLICT (objectname, columnname) DO UPDATE SET alias = EXCLUDED.alias, visible = EXCLUDED.visible
$gwstmt214$;
	EXECUTE $gwstmt215$
INSERT INTO am.config_form_tableview VALUES ('priority_config', 'utils', 'config_nodecatalog_def', 'cost_rehab', 2, true, NULL, 'Rehabilitation', '{"stretch": true}')
ON CONFLICT (objectname, columnname) DO UPDATE SET alias = EXCLUDED.alias, visible = EXCLUDED.visible
$gwstmt215$;
	EXECUTE $gwstmt216$
CREATE TABLE IF NOT EXISTS am.ud_cat_pathology (
    pathology_id serial PRIMARY KEY,
    code varchar(20) UNIQUE NOT NULL,
    name varchar(100) NOT NULL,
    name_es varchar(100),
    pathology_group varchar(2) NOT NULL,
    intervention_s1 varchar(30) NOT NULL,
    intervention_s2 varchar(30) NOT NULL,
    intervention_s3 varchar(30) NOT NULL,
    intervention_s4 varchar(30) NOT NULL,
    intervention_s5 varchar(30) NOT NULL,
    active boolean DEFAULT true,
    CONSTRAINT ud_cat_pathology_group_check CHECK (pathology_group IN ('BA', 'BB'))
)
$gwstmt216$;
	EXECUTE $gwstmt217$
CREATE TABLE IF NOT EXISTS am.ud_arc_pathology (
    rid bigserial PRIMARY KEY,
    arc_id varchar(16) NOT NULL,
    pathology_id integer NOT NULL REFERENCES am.ud_cat_pathology (pathology_id),
    inspection_id bigint,
    pk_start numeric(10,2),
    pk_end numeric(10,2),
    pk numeric(10,2),
    clock_start numeric(4,1),
    clock_end numeric(4,1),
    quantification_value numeric(12,3),
    quantification_unit varchar(20),
    severity integer NOT NULL CHECK (severity BETWEEN 1 AND 5),
    observation text,
    inspection_date date,
    active boolean DEFAULT true
)
$gwstmt217$;
	EXECUTE $gwstmt218$
CREATE INDEX IF NOT EXISTS idx_ud_cat_pathology_group ON am.ud_cat_pathology (pathology_group)
$gwstmt218$;
	EXECUTE $gwstmt219$
CREATE INDEX IF NOT EXISTS idx_ud_arc_pathology_arc ON am.ud_arc_pathology (arc_id)
$gwstmt219$;
	EXECUTE $gwstmt220$
INSERT INTO am.ud_cat_pathology (
    code, name, name_es, pathology_group,
    intervention_s1, intervention_s2, intervention_s3, intervention_s4, intervention_s5, active
) VALUES
    ('BAA', 'Deformation', 'Deformación', 'BA', 'SPOT_REPAIR', 'REHABILITATION', 'REHABILITATION', 'FULL_REPLACEMENT', 'FULL_REPLACEMENT', true),
    ('BAB', 'Fissure / Crack', 'Fisura / Grieta', 'BA', 'SPOT_REPAIR', 'SPOT_REPAIR', 'REHABILITATION', 'REHABILITATION', 'FULL_REPLACEMENT', true),
    ('BAC', 'Break / Collapse', 'Rotura / Colapso', 'BA', 'SPOT_REPAIR', 'REHABILITATION', 'FULL_REPLACEMENT', 'FULL_REPLACEMENT', 'FULL_REPLACEMENT', true),
    ('BAD', 'Defective Masonry', 'Fábrica defectuosa', 'BA', 'SPOT_REPAIR', 'SPOT_REPAIR', 'REHABILITATION', 'REHABILITATION', 'FULL_REPLACEMENT', true),
    ('BAE', 'Defective Mortar', 'Mortero defectuoso', 'BA', 'SPOT_REPAIR', 'SPOT_REPAIR', 'REHABILITATION', 'REHABILITATION', 'FULL_REPLACEMENT', true),
    ('BAF', 'Surface Damage', 'Daño superficial', 'BA', 'SPOT_REPAIR', 'SPOT_REPAIR', 'REHABILITATION', 'REHABILITATION', 'FULL_REPLACEMENT', true),
    ('BAG', 'Intrusion / Protruding Connection', 'Intrusión / Acometida saliente', 'BA', 'SPOT_REPAIR', 'SPOT_REPAIR', 'SPOT_REPAIR', 'REHABILITATION', 'FULL_REPLACEMENT', true),
    ('BAH', 'Lining Defect', 'Defecto de revestimiento', 'BA', 'SPOT_REPAIR', 'SPOT_REPAIR', 'REHABILITATION', 'REHABILITATION', 'FULL_REPLACEMENT', true),
    ('BAI', 'Repair Defect', 'Defecto de reparación', 'BA', 'SPOT_REPAIR', 'SPOT_REPAIR', 'SPOT_REPAIR', 'REHABILITATION', 'REHABILITATION', true),
    ('BAJ', 'Weld Failure', 'Fallo de soldadura', 'BA', 'SPOT_REPAIR', 'SPOT_REPAIR', 'REHABILITATION', 'REHABILITATION', 'FULL_REPLACEMENT', true),
    ('BAK', 'Porous Pipe', 'Tubería porosa', 'BA', 'SPOT_REPAIR', 'REHABILITATION', 'REHABILITATION', 'REHABILITATION', 'FULL_REPLACEMENT', true),
    ('BAL', 'Soil Visible', 'Terreno visible', 'BA', 'REHABILITATION', 'REHABILITATION', 'FULL_REPLACEMENT', 'FULL_REPLACEMENT', 'FULL_REPLACEMENT', true),
    ('BAM', 'Void Visible', 'Hueco visible', 'BA', 'REHABILITATION', 'FULL_REPLACEMENT', 'FULL_REPLACEMENT', 'FULL_REPLACEMENT', 'FULL_REPLACEMENT', true),
    ('BBA', 'Roots', 'Raíces', 'BB', 'MAINTENANCE', 'MAINTENANCE', 'SPOT_REPAIR', 'REHABILITATION', 'REHABILITATION', true),
    ('BBB', 'Attached Deposits', 'Depósitos adheridos', 'BB', 'MAINTENANCE', 'MAINTENANCE', 'MAINTENANCE', 'SPOT_REPAIR', 'REHABILITATION', true),
    ('BBC', 'Settled Deposits', 'Sedimentos', 'BB', 'MAINTENANCE', 'MAINTENANCE', 'MAINTENANCE', 'SPOT_REPAIR', 'REHABILITATION', true),
    ('BBD', 'Ingress / Infiltration', 'Infiltración', 'BB', 'MAINTENANCE', 'SPOT_REPAIR', 'REHABILITATION', 'REHABILITATION', 'FULL_REPLACEMENT', true),
    ('BBE', 'Obstacle / Obstruction', 'Obstáculo', 'BB', 'MAINTENANCE', 'MAINTENANCE', 'SPOT_REPAIR', 'REHABILITATION', 'FULL_REPLACEMENT', true),
    ('BBF', 'Vermin', 'Fauna', 'BB', 'MAINTENANCE', 'MAINTENANCE', 'MAINTENANCE', 'MAINTENANCE', 'MAINTENANCE', true)
ON CONFLICT (code) DO UPDATE SET
    name = EXCLUDED.name, name_es = EXCLUDED.name_es, pathology_group = EXCLUDED.pathology_group,
    intervention_s1 = EXCLUDED.intervention_s1, intervention_s2 = EXCLUDED.intervention_s2,
    intervention_s3 = EXCLUDED.intervention_s3, intervention_s4 = EXCLUDED.intervention_s4,
    intervention_s5 = EXCLUDED.intervention_s5, active = EXCLUDED.active
$gwstmt220$;
	EXECUTE $gwstmt221$
GRANT ALL ON TABLE am.ud_cat_pathology TO role_basic
$gwstmt221$;
	EXECUTE $gwstmt222$
GRANT ALL ON TABLE am.ud_arc_pathology TO role_basic
$gwstmt222$;
	EXECUTE $gwstmt223$
-- Recreate UD overlay/pathology views when already integrated with a UD parent
DO $$
DECLARE
	v_parent text;
BEGIN
	SELECT NULLIF(btrim(addparam->>'parentSchema'), '') INTO v_parent
	FROM am.sys_version ORDER BY id DESC LIMIT 1;
	IF v_parent IS NULL OR to_regclass(format('%I.drainzone', v_parent)) IS NULL THEN
		RETURN;
	END IF;

	EXECUTE format($sql$
		CREATE OR REPLACE VIEW am.v_ud_arc_pathology AS
		SELECT p.rid, p.arc_id, p.pathology_id, c.code, c.name, c.name_es, c.pathology_group,
			p.severity, p.pk_start, p.pk_end, p.pk, p.clock_start, p.clock_end,
			p.inspection_id, p.inspection_date, p.observation, p.active,
			am.gw_fct_am_ud_extent_m(p.pk_start, p.pk_end, p.pk) AS extent_m,
			ST_Length(a.the_geom)::numeric AS arc_length,
			am.gw_fct_am_ud_intervention(p.severity, c.intervention_s1, c.intervention_s2, c.intervention_s3, c.intervention_s4, c.intervention_s5) AS intervention,
			CASE WHEN am.gw_fct_am_ud_intervention(p.severity, c.intervention_s1, c.intervention_s2, c.intervention_s3, c.intervention_s4, c.intervention_s5) = 'MAINTENANCE' THEN NULL
			ELSE am.gw_fct_am_ud_observation_score(p.severity, am.gw_fct_am_ud_extent_m(p.pk_start, p.pk_end, p.pk), ST_Length(a.the_geom)::numeric) END AS aware_score,
			am.gw_fct_am_ud_defect_cost(
				am.gw_fct_am_ud_intervention(p.severity, c.intervention_s1, c.intervention_s2, c.intervention_s3, c.intervention_s4, c.intervention_s5),
				am.gw_fct_am_ud_extent_m(p.pk_start, p.pk_end, p.pk), cat.cost_repmain, cat.cost_rehab, cat.cost_constr
			) AS calculated_cost
		FROM am.ud_arc_pathology p
		JOIN am.ud_cat_pathology c ON c.pathology_id = p.pathology_id
		JOIN %1$I.arc a ON a.arc_id::text = p.arc_id::text
		LEFT JOIN am.config_catalog_def cat
			ON cat.arccat_id = a.arccat_id::text AND cat.project_type = 'UD'
		WHERE COALESCE(p.active, true) IS TRUE AND COALESCE(c.active, true) IS TRUE
	$sql$, v_parent);

	CREATE OR REPLACE VIEW am.v_ud_inspection_score AS
	SELECT 'ARC'::text AS asset_type, v.arc_id::text AS asset_id,
		COALESCE(max(v.aware_score) FILTER (WHERE v.pathology_group = 'BA'), 1)::numeric AS max_structural_score,
		COALESCE(max(v.aware_score) FILTER (WHERE v.pathology_group = 'BB'), 1)::numeric AS max_operational_score,
		count(*)::integer AS observation_count,
		count(*) FILTER (WHERE v.severity >= 4)::integer AS severe_observation_count,
		COALESCE(sum(v.calculated_cost), 0)::numeric AS total_cost
	FROM am.v_ud_arc_pathology v
	GROUP BY v.arc_id;

	GRANT ALL ON TABLE am.v_ud_arc_pathology TO role_basic;
	GRANT ALL ON TABLE am.v_ud_inspection_score TO role_basic;
END $$
$gwstmt223$;
	EXECUTE $gwstmt224$
-- Use task-oriented AM layer names in the parent project TOC.
DO $$
DECLARE
	v_parent text;
BEGIN
	SELECT NULLIF(btrim(addparam->>'parentSchema'), '')
	INTO v_parent
	FROM am.sys_version
	ORDER BY id DESC
	LIMIT 1;

	IF v_parent IS NULL OR to_regnamespace(v_parent) IS NULL THEN
		RAISE NOTICE 'AM layer alias update skipped: parent schema not found';
		RETURN;
	END IF;

	EXECUTE format($sql$
		UPDATE %1$I.sys_table AS t
		SET alias = v.alias
		FROM (VALUES
			('leaks', 'Leak History Points'),
			('v_asset_ws_arc_output_compare', 'Comparison Arc Result'),
			('v_asset_ws_arc_output', 'Selected Arc Result'),
			('v_asset_ws_arc_corporate', 'Corporate Arc Plan'),
			('ws_arc_output', 'All Arc Calculation Results'),
			('v_asset_ws_arc_input', 'Arc Failure Rates and Inputs'),
			('ext_ws_arc_asset', 'Existing Arc Inventory'),
			('v_asset_ws_node_output_compare', 'Comparison Node Result'),
			('v_asset_ws_node_output', 'Selected Node Result'),
			('v_asset_ws_node_corporate', 'Corporate Node Plan'),
			('v_asset_ws_node_input', 'Node Planning Inputs'),
			('ext_ws_node_asset', 'Existing Node Inventory'),
			('v_asset_ws_link_output_compare', 'Comparison Link Result'),
			('v_asset_ws_link_output', 'Selected Link Result'),
			('v_asset_ws_link_corporate', 'Corporate Link Plan'),
			('v_asset_ws_link_input', 'Link Planning Inputs'),
			('ext_ws_link_asset', 'Existing Link Inventory'),
			('v_asset_ud_arc_output_compare', 'Comparison Arc Result'),
			('v_asset_ud_arc_output', 'Selected Arc Result'),
			('v_asset_ud_arc_corporate', 'Corporate Arc Plan'),
			('ud_arc_output', 'All Arc Calculation Results'),
			('v_asset_ud_arc_input', 'Arc Planning Inputs'),
			('ext_ud_arc_asset', 'Existing Arc Inventory'),
			('v_asset_ud_node_output_compare', 'Comparison Node Result'),
			('v_asset_ud_node_output', 'Selected Node Result'),
			('v_asset_ud_node_corporate', 'Corporate Node Plan'),
			('v_asset_ud_node_input', 'Node Planning Inputs'),
			('ext_ud_node_asset', 'Existing Node Inventory')
		) AS v(id, alias)
		WHERE t.id = v.id
	$sql$, v_parent);
END $$
$gwstmt224$;
	EXECUTE $gwstmt225$
-- >>> replay 4.17.1
/*
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
*/

SET search_path = am, public
$gwstmt225$;
	EXECUTE $gwstmt226$
-- Early Stage 4 builds used integer UD identifiers. Preserve dependent views,
-- rules, triggers and grants while converting those work tables in place.
DO $$
DECLARE
	rec record;
BEGIN
	IF NOT EXISTS (
		SELECT 1
		FROM information_schema.columns
		WHERE table_schema = 'am'
			AND table_name IN (
				'ud_arc_input', 'ud_arc_engine_wm', 'ud_arc_output', 'ud_arc_pathology',
				'ud_node_input', 'ud_node_engine_wm', 'ud_node_output', 'ud_node_pathology',
				'ud_breakdown'
			)
			AND column_name IN ('arc_id', 'node_id', 'feature_id')
			AND data_type IN ('smallint', 'integer', 'bigint')
	) THEN
		RETURN;
	END IF;

	CREATE TEMP TABLE am_ud_migration_views (
		view_oid oid PRIMARY KEY,
		depth integer NOT NULL,
		schema_name text NOT NULL,
		view_name text NOT NULL,
		view_definition text NOT NULL,
		owner_name text NOT NULL,
		view_comment text
	) ON COMMIT DROP;
	CREATE TEMP TABLE am_ud_migration_rules (
		view_oid oid NOT NULL,
		rule_definition text NOT NULL
	) ON COMMIT DROP;
	CREATE TEMP TABLE am_ud_migration_triggers (
		view_oid oid NOT NULL,
		trigger_definition text NOT NULL
	) ON COMMIT DROP;
	CREATE TEMP TABLE am_ud_migration_grants (
		view_oid oid NOT NULL,
		grant_definition text NOT NULL
	) ON COMMIT DROP;

	WITH RECURSIVE target_relations AS (
		SELECT c.oid
		FROM pg_class c
		JOIN pg_namespace n ON n.oid = c.relnamespace
		WHERE n.nspname = 'am'
			AND c.relname IN (
				'ud_arc_input', 'ud_arc_engine_wm', 'ud_arc_output', 'ud_arc_pathology',
				'ud_node_input', 'ud_node_engine_wm', 'ud_node_output', 'ud_node_pathology',
				'ud_breakdown'
			)
	), dependent_views AS (
		SELECT view_class.oid AS view_oid, 1 AS depth
		FROM target_relations target
		JOIN pg_depend dependency ON dependency.refobjid = target.oid
		JOIN pg_rewrite rewrite ON rewrite.oid = dependency.objid
		JOIN pg_class view_class ON view_class.oid = rewrite.ev_class
		WHERE view_class.relkind = 'v'
		UNION ALL
		SELECT view_class.oid, dependent.depth + 1
		FROM dependent_views dependent
		JOIN pg_depend dependency ON dependency.refobjid = dependent.view_oid
		JOIN pg_rewrite rewrite ON rewrite.oid = dependency.objid
		JOIN pg_class view_class ON view_class.oid = rewrite.ev_class
		WHERE view_class.relkind = 'v'
			AND view_class.oid <> dependent.view_oid
	)
	INSERT INTO am_ud_migration_views (
		view_oid, depth, schema_name, view_name, view_definition,
		owner_name, view_comment
	)
	SELECT
		view_class.oid,
		max(dependent.depth),
		namespace.nspname,
		view_class.relname,
		pg_get_viewdef(view_class.oid, true),
		pg_get_userbyid(view_class.relowner),
		obj_description(view_class.oid, 'pg_class')
	FROM dependent_views dependent
	JOIN pg_class view_class ON view_class.oid = dependent.view_oid
	JOIN pg_namespace namespace ON namespace.oid = view_class.relnamespace
	GROUP BY view_class.oid, namespace.nspname, view_class.relname;

	INSERT INTO am_ud_migration_rules (view_oid, rule_definition)
	SELECT saved.view_oid, pg_get_ruledef(rewrite.oid, true)
	FROM am_ud_migration_views saved
	JOIN pg_rewrite rewrite ON rewrite.ev_class = saved.view_oid
	WHERE rewrite.rulename <> '_RETURN';

	INSERT INTO am_ud_migration_triggers (view_oid, trigger_definition)
	SELECT saved.view_oid, pg_get_triggerdef(trigger.oid, true)
	FROM am_ud_migration_views saved
	JOIN pg_trigger trigger ON trigger.tgrelid = saved.view_oid
	WHERE trigger.tgisinternal IS FALSE;

	INSERT INTO am_ud_migration_grants (view_oid, grant_definition)
	SELECT
		saved.view_oid,
		format(
			'GRANT %s ON TABLE %I.%I TO %s%s',
			acl.privilege_type,
			saved.schema_name,
			saved.view_name,
			CASE
				WHEN acl.grantee = 0 THEN 'PUBLIC'
				ELSE quote_ident(pg_get_userbyid(acl.grantee))
			END,
			CASE WHEN acl.is_grantable THEN ' WITH GRANT OPTION' ELSE '' END
		)
	FROM am_ud_migration_views saved
	JOIN pg_class view_class ON view_class.oid = saved.view_oid
	CROSS JOIN LATERAL aclexplode(view_class.relacl) acl;

	FOR rec IN
		SELECT * FROM am_ud_migration_views ORDER BY depth DESC, schema_name, view_name
	LOOP
		EXECUTE format('DROP VIEW %I.%I', rec.schema_name, rec.view_name);
	END LOOP;

	FOR rec IN
		SELECT *
		FROM (VALUES
			('ud_arc_input', 'arc_id'),
			('ud_arc_engine_wm', 'arc_id'),
			('ud_arc_output', 'arc_id'),
			('ud_arc_pathology', 'arc_id'),
			('ud_node_input', 'node_id'),
			('ud_node_engine_wm', 'node_id'),
			('ud_node_output', 'node_id'),
			('ud_node_pathology', 'node_id'),
			('ud_breakdown', 'feature_id')
		) AS columns_to_migrate(table_name, column_name)
	LOOP
		IF EXISTS (
			SELECT 1
			FROM information_schema.columns column_def
			WHERE column_def.table_schema = 'am'
				AND column_def.table_name = rec.table_name
				AND column_def.column_name = rec.column_name
				AND column_def.data_type IN ('smallint', 'integer', 'bigint')
		) THEN
			EXECUTE format(
				'ALTER TABLE am.%I ALTER COLUMN %I TYPE varchar(16) USING %I::text',
				rec.table_name, rec.column_name, rec.column_name
			);
		END IF;
	END LOOP;

	-- A saved view that compared integer parent ids to these columns cannot be
	-- created again after the varchar cast. Skip it; the block below rebuilds
	-- the UD inventory and pathology views with explicit ::text comparisons.
	FOR rec IN
		SELECT * FROM am_ud_migration_views ORDER BY depth, schema_name, view_name
	LOOP
		BEGIN
			EXECUTE format('CREATE VIEW %I.%I AS ', rec.schema_name, rec.view_name) || rec.view_definition;
			IF rec.view_comment IS NOT NULL THEN
				EXECUTE format(
					'COMMENT ON VIEW %I.%I IS %L',
					rec.schema_name, rec.view_name, rec.view_comment
				);
			END IF;
		EXCEPTION WHEN OTHERS THEN
			RAISE WARNING 'am 4.17.1 left view %.% dropped: %', rec.schema_name, rec.view_name, SQLERRM;
		END;
	END LOOP;

	FOR rec IN SELECT * FROM am_ud_migration_rules ORDER BY view_oid LOOP
		BEGIN
			EXECUTE rec.rule_definition;
		EXCEPTION WHEN OTHERS THEN
			RAISE WARNING 'am 4.17.1 skipped a view rule: %', SQLERRM;
		END;
	END LOOP;
	FOR rec IN SELECT * FROM am_ud_migration_triggers ORDER BY view_oid LOOP
		BEGIN
			EXECUTE rec.trigger_definition;
		EXCEPTION WHEN OTHERS THEN
			RAISE WARNING 'am 4.17.1 skipped a view trigger: %', SQLERRM;
		END;
	END LOOP;
	FOR rec IN SELECT * FROM am_ud_migration_grants ORDER BY view_oid LOOP
		BEGIN
			EXECUTE rec.grant_definition;
		EXCEPTION WHEN OTHERS THEN
			RAISE WARNING 'am 4.17.1 skipped a view grant: %', SQLERRM;
		END;
	END LOOP;
	FOR rec IN SELECT * FROM am_ud_migration_views ORDER BY depth, schema_name, view_name LOOP
		BEGIN
			EXECUTE format(
				'ALTER VIEW %I.%I OWNER TO %I',
				rec.schema_name, rec.view_name, rec.owner_name
			);
		EXCEPTION WHEN OTHERS THEN
			RAISE WARNING 'am 4.17.1 skipped owner of %.%: %', rec.schema_name, rec.view_name, SQLERRM;
		END;
	END LOOP;
END $$
$gwstmt226$;
	EXECUTE $gwstmt227$
ALTER TABLE am.ud_node_input ADD COLUMN IF NOT EXISTS inspection_id bigint
$gwstmt227$;
	EXECUTE $gwstmt228$
ALTER TABLE am.ud_node_input ADD COLUMN IF NOT EXISTS inspection_date date
$gwstmt228$;
	EXECUTE $gwstmt229$
ALTER TABLE am.ud_arc_output ADD COLUMN IF NOT EXISTS recommended_action varchar(30)
$gwstmt229$;
	EXECUTE $gwstmt230$
ALTER TABLE am.ud_arc_output ADD COLUMN IF NOT EXISTS intervention_type varchar(30)
$gwstmt230$;
	EXECUTE $gwstmt231$
ALTER TABLE am.ud_arc_output ADD COLUMN IF NOT EXISTS recommended_inspection_year integer
$gwstmt231$;
	EXECUTE $gwstmt232$
ALTER TABLE am.ud_arc_output ADD COLUMN IF NOT EXISTS inspection_priority integer
$gwstmt232$;
	EXECUTE $gwstmt233$
ALTER TABLE am.ud_arc_output ADD COLUMN IF NOT EXISTS inspection_reason varchar[]
$gwstmt233$;
	EXECUTE $gwstmt234$
ALTER TABLE am.ud_arc_output ADD COLUMN IF NOT EXISTS calculation_completeness numeric(5,2)
$gwstmt234$;
	EXECUTE $gwstmt235$
ALTER TABLE am.ud_arc_output ADD COLUMN IF NOT EXISTS missing_criteria varchar[]
$gwstmt235$;
	EXECUTE $gwstmt236$
ALTER TABLE am.ud_arc_output ADD COLUMN IF NOT EXISTS inspection_id bigint
$gwstmt236$;
	EXECUTE $gwstmt237$
ALTER TABLE am.ud_arc_output ADD COLUMN IF NOT EXISTS inspection_date date
$gwstmt237$;
	EXECUTE $gwstmt238$
ALTER TABLE am.ud_arc_output ADD COLUMN IF NOT EXISTS observation_count integer
$gwstmt238$;
	EXECUTE $gwstmt239$
ALTER TABLE am.ud_arc_output ADD COLUMN IF NOT EXISTS severe_observation_count integer
$gwstmt239$;
	EXECUTE $gwstmt240$
ALTER TABLE am.ud_arc_output ADD COLUMN IF NOT EXISTS data_quality integer
$gwstmt240$;
	EXECUTE $gwstmt241$
ALTER TABLE am.ud_arc_output ADD COLUMN IF NOT EXISTS data_quality_obs varchar[]
$gwstmt241$;
	EXECUTE $gwstmt242$
ALTER TABLE am.ud_arc_output ADD COLUMN IF NOT EXISTS calculation_date timestamp DEFAULT now()
$gwstmt242$;
	EXECUTE $gwstmt243$
ALTER TABLE am.ud_node_output ADD COLUMN IF NOT EXISTS recommended_action varchar(30)
$gwstmt243$;
	EXECUTE $gwstmt244$
ALTER TABLE am.ud_node_output ADD COLUMN IF NOT EXISTS intervention_type varchar(30)
$gwstmt244$;
	EXECUTE $gwstmt245$
ALTER TABLE am.ud_node_output ADD COLUMN IF NOT EXISTS recommended_inspection_year integer
$gwstmt245$;
	EXECUTE $gwstmt246$
ALTER TABLE am.ud_node_output ADD COLUMN IF NOT EXISTS inspection_priority integer
$gwstmt246$;
	EXECUTE $gwstmt247$
ALTER TABLE am.ud_node_output ADD COLUMN IF NOT EXISTS inspection_reason varchar[]
$gwstmt247$;
	EXECUTE $gwstmt248$
ALTER TABLE am.ud_node_output ADD COLUMN IF NOT EXISTS calculation_completeness numeric(5,2)
$gwstmt248$;
	EXECUTE $gwstmt249$
ALTER TABLE am.ud_node_output ADD COLUMN IF NOT EXISTS missing_criteria varchar[]
$gwstmt249$;
	EXECUTE $gwstmt250$
ALTER TABLE am.ud_node_output ADD COLUMN IF NOT EXISTS inspection_id bigint
$gwstmt250$;
	EXECUTE $gwstmt251$
ALTER TABLE am.ud_node_output ADD COLUMN IF NOT EXISTS inspection_date date
$gwstmt251$;
	EXECUTE $gwstmt252$
ALTER TABLE am.ud_node_output ADD COLUMN IF NOT EXISTS observation_count integer
$gwstmt252$;
	EXECUTE $gwstmt253$
ALTER TABLE am.ud_node_output ADD COLUMN IF NOT EXISTS severe_observation_count integer
$gwstmt253$;
	EXECUTE $gwstmt254$
ALTER TABLE am.ud_node_output ADD COLUMN IF NOT EXISTS data_quality integer
$gwstmt254$;
	EXECUTE $gwstmt255$
ALTER TABLE am.ud_node_output ADD COLUMN IF NOT EXISTS data_quality_obs varchar[]
$gwstmt255$;
	EXECUTE $gwstmt256$
ALTER TABLE am.ud_node_output ADD COLUMN IF NOT EXISTS calculation_date timestamp DEFAULT now()
$gwstmt256$;
	EXECUTE $gwstmt257$
CREATE TABLE IF NOT EXISTS am.ud_node_pathology (
    rid bigserial PRIMARY KEY,
    node_id varchar(16) NOT NULL,
    pathology_id integer NOT NULL REFERENCES am.ud_cat_pathology (pathology_id),
    inspection_id bigint,
    pk_start numeric(10,2),
    pk_end numeric(10,2),
    pk numeric(10,2),
    clock_start numeric(4,1),
    clock_end numeric(4,1),
    quantification_value numeric(12,3),
    quantification_unit varchar(20),
    severity integer NOT NULL CHECK (severity BETWEEN 1 AND 5),
    observation text,
    inspection_date date,
    active boolean DEFAULT true
)
$gwstmt257$;
	EXECUTE $gwstmt258$
CREATE INDEX IF NOT EXISTS idx_ud_node_pathology_node ON am.ud_node_pathology (node_id)
$gwstmt258$;
	EXECUTE $gwstmt259$
CREATE TABLE IF NOT EXISTS am.ud_breakdown (
    id serial PRIMARY KEY,
    feature_id varchar(16),
    feature_type varchar(16),
    "date" date,
    breakdown_type varchar(50),
    the_geom public.geometry(Point, SRID_VALUE)
)
$gwstmt259$;
	EXECUTE $gwstmt260$
CREATE INDEX IF NOT EXISTS idx_ud_breakdown_feature ON am.ud_breakdown (feature_type, feature_id)
$gwstmt260$;
	EXECUTE $gwstmt261$
GRANT ALL ON TABLE am.ud_node_pathology TO role_basic
$gwstmt261$;
	EXECUTE $gwstmt262$
GRANT ALL ON TABLE am.ud_breakdown TO role_basic
$gwstmt262$;
	EXECUTE $gwstmt263$
CREATE OR REPLACE VIEW am.v_asset_ud_arc_output AS
 SELECT o.arc_id, o.result_id, o.sector_id, o.macrosector_id, o.drainzone_id, o.presszone_id,
    o.builtdate, o.arccat_id, o.dnom, o.matcat_id, o.function_type, o.code, o.expl_id, o.dma_id,
    o.longevity, o.incident_history, o.structural_condition, o.operational_condition,
    o.dwf, o.storm, o.strategic, o.mandatory, o.compliance, o.val, o.orderby, o.selected,
    o.expected_year, o.replacement_year, o.budget, o.total, o.estimated_cost, o.length,
    o.comments, o.data_quality_class, o.the_geom,
    o.recommended_action, o.intervention_type, o.recommended_inspection_year,
    o.inspection_priority, o.inspection_reason, o.calculation_completeness,
    o.missing_criteria, o.inspection_id, o.calculation_date, o.inspection_date,
    o.observation_count, o.severe_observation_count, o.data_quality, o.data_quality_obs
   FROM am.ud_arc_output o
     JOIN am.selector_result_main s ON (s.result_id = o.result_id)
  WHERE (s.cur_user = (CURRENT_USER)::text)
$gwstmt263$;
	EXECUTE $gwstmt264$
CREATE OR REPLACE VIEW am.v_asset_ud_arc_output_compare AS
 SELECT o.arc_id, o.result_id, o.sector_id, o.macrosector_id, o.drainzone_id, o.presszone_id,
    o.builtdate, o.arccat_id, o.dnom, o.matcat_id, o.function_type, o.code, o.expl_id, o.dma_id,
    o.longevity, o.incident_history, o.structural_condition, o.operational_condition,
    o.dwf, o.storm, o.strategic, o.mandatory, o.compliance, o.val, o.orderby, o.selected,
    o.expected_year, o.replacement_year, o.budget, o.total, o.estimated_cost, o.length,
    o.comments, o.data_quality_class, o.the_geom,
    o.recommended_action, o.intervention_type, o.recommended_inspection_year,
    o.inspection_priority, o.inspection_reason, o.calculation_completeness,
    o.missing_criteria, o.inspection_id, o.calculation_date, o.inspection_date,
    o.observation_count, o.severe_observation_count, o.data_quality, o.data_quality_obs
   FROM am.ud_arc_output o
     JOIN am.selector_result_compare s ON (s.result_id = o.result_id)
  WHERE (s.cur_user = (CURRENT_USER)::text)
$gwstmt264$;
	EXECUTE $gwstmt265$
CREATE OR REPLACE VIEW am.v_asset_ud_arc_corporate AS
 SELECT o.arc_id, o.result_id, o.sector_id, o.macrosector_id, o.drainzone_id, o.presszone_id,
    o.builtdate, o.arccat_id, o.dnom, o.matcat_id, o.function_type, o.code, o.expl_id, o.dma_id,
    o.longevity, o.incident_history, o.structural_condition, o.operational_condition,
    o.dwf, o.storm, o.strategic, o.mandatory, o.compliance, o.val, o.orderby, o.selected,
    o.expected_year, o.replacement_year, o.budget, o.total, o.estimated_cost, o.length,
    o.comments, o.data_quality_class, o.the_geom,
    o.recommended_action, o.intervention_type, o.recommended_inspection_year,
    o.inspection_priority, o.inspection_reason, o.calculation_completeness,
    o.missing_criteria, o.inspection_id, o.calculation_date, o.inspection_date,
    o.observation_count, o.severe_observation_count, o.data_quality, o.data_quality_obs
   FROM am.ud_arc_output o
     JOIN am.cat_result r ON r.result_id = o.result_id
  WHERE r.iscorporate = TRUE
$gwstmt265$;
	EXECUTE $gwstmt266$
CREATE OR REPLACE VIEW am.v_asset_ud_node_output AS
 SELECT o.node_id, o.result_id, o.sector_id, o.macrosector_id, o.drainzone_id, o.presszone_id,
    o.builtdate, o.nodecat_id, o.node_type, o.code, o.expl_id, o.dma_id,
    o.longevity, o.incident_history, o.structural_condition, o.operational_condition,
    o.dwf, o.storm, o.strategic, o.mandatory, o.compliance, o.val, o.orderby, o.selected,
    o.expected_year, o.replacement_year, o.budget, o.total, o.estimated_cost,
    o.comments, o.data_quality_class, o.the_geom,
    o.recommended_action, o.intervention_type, o.recommended_inspection_year,
    o.inspection_priority, o.inspection_reason, o.calculation_completeness,
    o.missing_criteria, o.inspection_id, o.calculation_date, o.inspection_date,
    o.observation_count, o.severe_observation_count, o.data_quality, o.data_quality_obs
   FROM am.ud_node_output o
     JOIN am.selector_result_main s ON (s.result_id = o.result_id)
  WHERE (s.cur_user = (CURRENT_USER)::text)
$gwstmt266$;
	EXECUTE $gwstmt267$
CREATE OR REPLACE VIEW am.v_asset_ud_node_output_compare AS
 SELECT o.node_id, o.result_id, o.sector_id, o.macrosector_id, o.drainzone_id, o.presszone_id,
    o.builtdate, o.nodecat_id, o.node_type, o.code, o.expl_id, o.dma_id,
    o.longevity, o.incident_history, o.structural_condition, o.operational_condition,
    o.dwf, o.storm, o.strategic, o.mandatory, o.compliance, o.val, o.orderby, o.selected,
    o.expected_year, o.replacement_year, o.budget, o.total, o.estimated_cost,
    o.comments, o.data_quality_class, o.the_geom,
    o.recommended_action, o.intervention_type, o.recommended_inspection_year,
    o.inspection_priority, o.inspection_reason, o.calculation_completeness,
    o.missing_criteria, o.inspection_id, o.calculation_date, o.inspection_date,
    o.observation_count, o.severe_observation_count, o.data_quality, o.data_quality_obs
   FROM am.ud_node_output o
     JOIN am.selector_result_compare s ON (s.result_id = o.result_id)
  WHERE (s.cur_user = (CURRENT_USER)::text)
$gwstmt267$;
	EXECUTE $gwstmt268$
CREATE OR REPLACE VIEW am.v_asset_ud_node_corporate AS
 SELECT o.node_id, o.result_id, o.sector_id, o.macrosector_id, o.drainzone_id, o.presszone_id,
    o.builtdate, o.nodecat_id, o.node_type, o.code, o.expl_id, o.dma_id,
    o.longevity, o.incident_history, o.structural_condition, o.operational_condition,
    o.dwf, o.storm, o.strategic, o.mandatory, o.compliance, o.val, o.orderby, o.selected,
    o.expected_year, o.replacement_year, o.budget, o.total, o.estimated_cost,
    o.comments, o.data_quality_class, o.the_geom,
    o.recommended_action, o.intervention_type, o.recommended_inspection_year,
    o.inspection_priority, o.inspection_reason, o.calculation_completeness,
    o.missing_criteria, o.inspection_id, o.calculation_date, o.inspection_date,
    o.observation_count, o.severe_observation_count, o.data_quality, o.data_quality_obs
   FROM am.ud_node_output o
     JOIN am.cat_result r ON r.result_id = o.result_id
  WHERE r.iscorporate = TRUE
$gwstmt268$;
	EXECUTE $gwstmt269$
-- Node CCTV view, score union, breakdown counts and triggers when a UD parent is already linked.
DO $$
DECLARE
	v_parent text;
	v_srid integer;
BEGIN
	SELECT NULLIF(btrim(v.addparam->>'parentSchema'), '') INTO v_parent
	FROM am.sys_version v
	WHERE EXISTS (
		SELECT 1
		FROM information_schema.columns c
		WHERE c.table_schema = v.addparam->>'parentSchema'
			AND c.table_name = 'cat_arc'
			AND c.column_name = 'geom1'
	)
	ORDER BY v.id DESC LIMIT 1;
	IF v_parent IS NULL OR to_regclass(format('%I.node', v_parent)) IS NULL THEN
		RETURN;
	END IF;

	-- 4.17.0 created this view with integer = varchar joins. Replace it in place.
	EXECUTE format($sql$
		CREATE OR REPLACE VIEW am.v_ud_arc_pathology AS
		SELECT p.rid, p.arc_id, p.pathology_id, c.code, c.name, c.name_es, c.pathology_group,
			p.severity, p.pk_start, p.pk_end, p.pk, p.clock_start, p.clock_end,
			p.inspection_id, p.inspection_date, p.observation, p.active,
			am.gw_fct_am_ud_extent_m(p.pk_start, p.pk_end, p.pk) AS extent_m,
			ST_Length(a.the_geom)::numeric AS arc_length,
			am.gw_fct_am_ud_intervention(p.severity, c.intervention_s1, c.intervention_s2, c.intervention_s3, c.intervention_s4, c.intervention_s5) AS intervention,
			CASE WHEN am.gw_fct_am_ud_intervention(p.severity, c.intervention_s1, c.intervention_s2, c.intervention_s3, c.intervention_s4, c.intervention_s5) = 'MAINTENANCE' THEN NULL
			ELSE am.gw_fct_am_ud_observation_score(p.severity, am.gw_fct_am_ud_extent_m(p.pk_start, p.pk_end, p.pk), ST_Length(a.the_geom)::numeric) END AS aware_score,
			am.gw_fct_am_ud_defect_cost(
				am.gw_fct_am_ud_intervention(p.severity, c.intervention_s1, c.intervention_s2, c.intervention_s3, c.intervention_s4, c.intervention_s5),
				am.gw_fct_am_ud_extent_m(p.pk_start, p.pk_end, p.pk), cat.cost_repmain, cat.cost_rehab, cat.cost_constr
			) AS calculated_cost
		FROM am.ud_arc_pathology p
		JOIN am.ud_cat_pathology c ON c.pathology_id = p.pathology_id
		JOIN %1$I.arc a ON a.arc_id::text = p.arc_id::text
		LEFT JOIN am.config_catalog_def cat ON cat.arccat_id = a.arccat_id::text AND cat.project_type = 'UD'
		WHERE COALESCE(p.active, true) IS TRUE AND COALESCE(c.active, true) IS TRUE
	$sql$, v_parent);

	EXECUTE format($sql$
		CREATE OR REPLACE VIEW am.v_ud_node_pathology AS
		SELECT p.rid, p.node_id, p.pathology_id, c.code, c.name, c.name_es, c.pathology_group,
			p.severity, p.inspection_id, p.inspection_date, p.observation, p.active,
			am.gw_fct_am_ud_intervention(p.severity, c.intervention_s1, c.intervention_s2, c.intervention_s3, c.intervention_s4, c.intervention_s5) AS intervention,
			CASE WHEN am.gw_fct_am_ud_intervention(p.severity, c.intervention_s1, c.intervention_s2, c.intervention_s3, c.intervention_s4, c.intervention_s5) = 'MAINTENANCE' THEN NULL
			ELSE p.severity::numeric END AS aware_score,
			am.gw_fct_am_ud_defect_cost(
				am.gw_fct_am_ud_intervention(p.severity, c.intervention_s1, c.intervention_s2, c.intervention_s3, c.intervention_s4, c.intervention_s5),
				0, cat.cost_repmain, cat.cost_rehab, cat.cost_constr
			) AS calculated_cost
		FROM am.ud_node_pathology p
		JOIN am.ud_cat_pathology c ON c.pathology_id = p.pathology_id
		JOIN %1$I.node n ON n.node_id::text = p.node_id::text
		LEFT JOIN am.config_nodecatalog_def cat
			ON cat.nodecat_id = n.nodecat_id::text AND cat.project_type = 'UD'
		WHERE COALESCE(p.active, true) IS TRUE AND COALESCE(c.active, true) IS TRUE
	$sql$, v_parent);

	CREATE OR REPLACE VIEW am.v_ud_inspection_score AS
	SELECT 'ARC'::text AS asset_type, v.arc_id::text AS asset_id,
		COALESCE(max(v.aware_score) FILTER (WHERE v.pathology_group = 'BA'), 1)::numeric AS max_structural_score,
		COALESCE(max(v.aware_score) FILTER (WHERE v.pathology_group = 'BB'), 1)::numeric AS max_operational_score,
		count(*)::integer AS observation_count,
		count(*) FILTER (WHERE v.severity >= 4)::integer AS severe_observation_count,
		COALESCE(sum(v.calculated_cost), 0)::numeric AS total_cost
	FROM am.v_ud_arc_pathology v
	GROUP BY v.arc_id
	UNION ALL
	SELECT 'NODE'::text, v.node_id::text,
		COALESCE(max(v.aware_score) FILTER (WHERE v.pathology_group = 'BA'), 1)::numeric,
		COALESCE(max(v.aware_score) FILTER (WHERE v.pathology_group = 'BB'), 1)::numeric,
		count(*)::integer,
		count(*) FILTER (WHERE v.severity >= 4)::integer,
		COALESCE(sum(v.calculated_cost), 0)::numeric
	FROM am.v_ud_node_pathology v
	GROUP BY v.node_id;

	EXECUTE format($sql$
		CREATE OR REPLACE VIEW am.v_ud_arc_am AS
		SELECT a.arc_id,
			s.max_structural_score AS cond_state,
			s.max_operational_score AS om_state,
			s.total_cost,
			s.observation_count,
			s.severe_observation_count,
			a.the_geom
		FROM %1$I.arc a
		LEFT JOIN am.v_ud_inspection_score s ON s.asset_type = 'ARC' AND s.asset_id = a.arc_id::text
		WHERE a.state = 1
	$sql$, v_parent);

	EXECUTE format($sql$
		CREATE OR REPLACE VIEW am.v_ud_node_am AS
		SELECT n.node_id,
			s.max_structural_score AS cond_state,
			s.max_operational_score AS om_state,
			s.total_cost,
			s.observation_count,
			s.severe_observation_count,
			n.the_geom
		FROM %1$I.node n
		LEFT JOIN am.v_ud_inspection_score s
			ON s.asset_type = 'NODE' AND s.asset_id = n.node_id::text
		WHERE n.state = 1
	$sql$, v_parent);

	EXECUTE format($sql$
		INSERT INTO %1$I.sys_table (id, descript, sys_role, project_template, context, orderby, alias, notify_action, isaudit, keepauditdays, "source", addparam)
		VALUES
		('ud_node_pathology', 'CCTV pathologies per UD node', 'role_om', NULL, '36', 8, 'UD node pathologies', NULL, NULL, NULL, 'am', NULL),
		('v_ud_node_pathology', 'UD node pathologies with cost and AWARE score', 'role_om', NULL, '36', 9, 'UD node pathology calc', NULL, NULL, NULL, 'am', NULL),
		('v_ud_arc_am', 'UD arc condition, cost and observation summary', 'role_om', NULL, '35', 10, 'UD arc AM', NULL, NULL, NULL, 'am', NULL),
		('v_ud_node_am', 'UD node condition, cost and observation summary', 'role_om', NULL, '36', 10, 'UD node AM', NULL, NULL, NULL, 'am', NULL),
		('ud_breakdown', 'UD breakdowns by feature', 'role_om', NULL, '35', 11, 'UD breakdowns', NULL, NULL, NULL, 'am', NULL)
		ON CONFLICT (id) DO UPDATE SET context = EXCLUDED.context, orderby = EXCLUDED.orderby, alias = EXCLUDED.alias, "source" = EXCLUDED.source
	$sql$, v_parent);

	GRANT ALL ON TABLE am.v_ud_node_pathology TO role_basic;
	GRANT ALL ON TABLE am.v_ud_inspection_score TO role_basic;
	GRANT ALL ON TABLE am.v_ud_arc_am TO role_basic;
	GRANT ALL ON TABLE am.v_ud_node_am TO role_basic;

	EXECUTE format($sql$
		CREATE OR REPLACE FUNCTION %1$I.gw_trg_am_ud_node_pathology()
		RETURNS trigger AS $body$
		DECLARE
			v_node_id varchar(16);
			v_cond numeric;
			v_om numeric;
			v_total numeric;
			v_inspection_id bigint;
			v_inspection_date date;
		BEGIN
			v_node_id := COALESCE(NEW.node_id, OLD.node_id);
			SELECT COALESCE(max_structural_score, 1), COALESCE(max_operational_score, 1),
				COALESCE(total_cost, 0)
			INTO v_cond, v_om, v_total
			FROM am.v_ud_inspection_score
			WHERE asset_type = 'NODE' AND asset_id = v_node_id::text;
			IF v_cond IS NULL AND v_om IS NULL THEN
				v_cond := 1;
				v_om := 1;
				v_total := 0;
			END IF;
			SELECT inspection_id, inspection_date INTO v_inspection_id, v_inspection_date
			FROM am.ud_node_pathology
			WHERE node_id = v_node_id AND COALESCE(active, true)
			ORDER BY inspection_date DESC NULLS LAST, rid DESC LIMIT 1;
			UPDATE %1$I.node SET
				conserv_state = GREATEST(1, LEAST(5, ROUND(6 - COALESCE(v_cond, 1)))),
				om_state = GREATEST(1, LEAST(5, ROUND(6 - COALESCE(v_om, 1))))
			WHERE node_id::text = v_node_id;
			INSERT INTO am.ud_node_input (node_id, structural_raw, operational_raw, estimated_cost, inspection_id, inspection_date)
			VALUES (v_node_id, v_cond, v_om, v_total, v_inspection_id, v_inspection_date)
			ON CONFLICT (node_id) DO UPDATE SET
				structural_raw = EXCLUDED.structural_raw,
				operational_raw = EXCLUDED.operational_raw,
				estimated_cost = EXCLUDED.estimated_cost,
				inspection_id = EXCLUDED.inspection_id,
				inspection_date = EXCLUDED.inspection_date;
			RETURN COALESCE(NEW, OLD);
		END;
		$body$ LANGUAGE plpgsql VOLATILE;
		DROP TRIGGER IF EXISTS gw_trg_am_ud_node_pathology ON am.ud_node_pathology;
		CREATE TRIGGER gw_trg_am_ud_node_pathology
		AFTER INSERT OR UPDATE OR DELETE ON am.ud_node_pathology
		FOR EACH ROW EXECUTE PROCEDURE %1$I.gw_trg_am_ud_node_pathology();
	$sql$, v_parent);

	GRANT ALL ON TABLE am.v_ud_arc_pathology TO role_basic;

	EXECUTE format($sql$
		CREATE OR REPLACE FUNCTION %1$I.gw_trg_am_ud_arc_pathology()
		RETURNS trigger AS $body$
		DECLARE
			v_arc_id varchar(16);
			v_cond numeric;
			v_om numeric;
			v_total numeric;
			v_inspection_id bigint;
			v_inspection_date date;
		BEGIN
			v_arc_id := COALESCE(NEW.arc_id, OLD.arc_id);
			SELECT COALESCE(max_structural_score, 1), COALESCE(max_operational_score, 1),
				COALESCE(total_cost, 0)
			INTO v_cond, v_om, v_total
			FROM am.v_ud_inspection_score
			WHERE asset_type = 'ARC' AND asset_id = v_arc_id::text;
			IF v_cond IS NULL AND v_om IS NULL THEN
				v_cond := 1;
				v_om := 1;
				v_total := 0;
			END IF;
			SELECT inspection_id, inspection_date INTO v_inspection_id, v_inspection_date
			FROM am.ud_arc_pathology
			WHERE arc_id = v_arc_id AND COALESCE(active, true)
			ORDER BY inspection_date DESC NULLS LAST, rid DESC LIMIT 1;
			UPDATE %1$I.arc SET
				conserv_state = GREATEST(1, LEAST(5, ROUND(6 - COALESCE(v_cond, 1)))),
				om_state = GREATEST(1, LEAST(5, ROUND(6 - COALESCE(v_om, 1))))
			WHERE arc_id::text = v_arc_id;
			INSERT INTO am.ud_arc_input (
				arc_id, structural_raw, operational_raw, estimated_cost, inspection_id, inspection_date
			)
			VALUES (v_arc_id, v_cond, v_om, v_total, v_inspection_id, v_inspection_date)
			ON CONFLICT (arc_id) DO UPDATE SET
				structural_raw = EXCLUDED.structural_raw,
				operational_raw = EXCLUDED.operational_raw,
				estimated_cost = EXCLUDED.estimated_cost,
				inspection_id = EXCLUDED.inspection_id,
				inspection_date = EXCLUDED.inspection_date;
			RETURN COALESCE(NEW, OLD);
		END;
		$body$ LANGUAGE plpgsql VOLATILE;
		DROP TRIGGER IF EXISTS gw_trg_am_ud_arc_pathology ON am.ud_arc_pathology;
		CREATE TRIGGER gw_trg_am_ud_arc_pathology
		AFTER INSERT OR UPDATE OR DELETE ON am.ud_arc_pathology
		FOR EACH ROW EXECUTE PROCEDURE %1$I.gw_trg_am_ud_arc_pathology();
	$sql$, v_parent);

	-- Upgrade does not re-run integration.sql. Rebuild the overlays priority reads.
	IF NOT EXISTS (
		SELECT 1 FROM information_schema.columns
		WHERE table_schema = v_parent AND table_name = 'arc' AND column_name = 'omzone_id'
	) OR to_regclass(format('%I.vf_arc', v_parent)) IS NULL
	  OR to_regclass(format('%I.vf_node', v_parent)) IS NULL THEN
		RETURN;
	END IF;

	SELECT gc.srid INTO v_srid
	FROM public.geometry_columns gc
	WHERE gc.f_table_schema = v_parent
		AND gc.f_table_name = 'arc'
		AND gc.f_geometry_column = 'the_geom'
	LIMIT 1;
	IF v_srid IS NULL THEN
		RETURN;
	END IF;

	EXECUTE format($sql$
		DROP VIEW IF EXISTS am.v_asset_ud_arc_input;
		DROP VIEW IF EXISTS am.v_asset_ud_node_input;
		DROP VIEW IF EXISTS am.ext_ud_arc_asset;
		DROP VIEW IF EXISTS am.ext_ud_node_asset;

		CREATE VIEW am.ext_ud_arc_asset AS
		SELECT
			a.arc_id::varchar(16) AS arc_id,
			a.sector_id,
			s.macrosector_id,
			a.omzone_id::varchar AS drainzone_id,
			a.omzone_id::varchar AS presszone_id,
			a.builtdate,
			a.arccat_id,
			cat.geom1 AS dnom,
			cat.matcat_id,
			a.function_type,
			a.code,
			a.expl_id,
			a.dma_id,
			ST_Multi(a.the_geom)::geometry(MultiLineString, %2$s) AS the_geom,
			CASE WHEN a.builtdate IS NULL THEN NULL
				ELSE EXTRACT(YEAR FROM age(CURRENT_DATE, a.builtdate))::numeric END AS age,
			COALESCE(ps.total_cost, 0)::numeric AS estimated_cost,
			COALESCE(ps.observation_count, 0)::integer AS observation_count,
			COALESCE(ps.severe_observation_count, 0)::integer AS severe_observation_count,
			(
				SELECT v.intervention
				FROM am.v_ud_arc_pathology v
				WHERE v.arc_id::text = a.arc_id::text
				ORDER BY CASE v.intervention
					WHEN 'FULL_REPLACEMENT' THEN 4
					WHEN 'REHABILITATION' THEN 3
					WHEN 'SPOT_REPAIR' THEN 2
					ELSE 1
				END DESC
				LIMIT 1
			) AS recommended_action_src,
			COALESCE(
				ps.max_structural_score,
				CASE WHEN a.conserv_state::text ~ '^[1-5]$' THEN (6 - a.conserv_state::integer)::numeric ELSE NULL END
			) AS structural_raw_src,
			COALESCE(
				ps.max_operational_score,
				CASE WHEN a.om_state::text ~ '^[1-5]$' THEN (6 - a.om_state::integer)::numeric ELSE NULL END
			) AS operational_raw_src,
			(
				(SELECT count(*)::numeric FROM %1$I.om_visit_x_arc v WHERE v.arc_id = a.arc_id)
				+ (SELECT count(*)::numeric FROM am.ud_breakdown b
					WHERE b.feature_id::text = a.arc_id::text AND upper(trim(b.feature_type)) = 'ARC')
			) AS incident_count_src,
			(SELECT count(*)::numeric FROM %1$I.connec c WHERE c.arc_id = a.arc_id AND c.state = 1) AS dwf_raw_src,
			COALESCE(arc_add.max_flow, 0)::numeric AS storm_raw_src,
			a.dataquality AS data_quality_src,
			a.dataquality_obs::varchar[] AS data_quality_obs_src
		FROM %1$I.arc a
			JOIN %1$I.vf_arc vf ON vf.arc_id = a.arc_id
			JOIN %1$I.sector s ON s.sector_id = a.sector_id
			JOIN %1$I.cat_arc cat ON cat.id::text = a.arccat_id::text
			LEFT JOIN %1$I.arc_add ON arc_add.arc_id = a.arc_id
			LEFT JOIN am.v_ud_inspection_score ps ON ps.asset_type = 'ARC' AND ps.asset_id = a.arc_id::text
		WHERE a.state = 1;

		CREATE VIEW am.ext_ud_node_asset AS
		SELECT
			n.node_id::varchar(16) AS node_id,
			n.sector_id,
			s.macrosector_id,
			n.omzone_id::varchar AS drainzone_id,
			n.omzone_id::varchar AS presszone_id,
			n.builtdate,
			n.nodecat_id,
			cn.matcat_id,
			COALESCE(cn.node_type, n.epa_type) AS node_type,
			n.code,
			n.expl_id,
			n.dma_id,
			n.the_geom,
			CASE WHEN n.builtdate IS NULL THEN NULL
				ELSE EXTRACT(YEAR FROM age(CURRENT_DATE, n.builtdate))::numeric END AS age,
			COALESCE(ps.total_cost, 0)::numeric AS estimated_cost,
			COALESCE(ps.observation_count, 0)::integer AS observation_count,
			COALESCE(ps.severe_observation_count, 0)::integer AS severe_observation_count,
			(
				SELECT v.intervention
				FROM am.v_ud_node_pathology v
				WHERE v.node_id::text = n.node_id::text
				ORDER BY CASE v.intervention
					WHEN 'FULL_REPLACEMENT' THEN 4
					WHEN 'REHABILITATION' THEN 3
					WHEN 'SPOT_REPAIR' THEN 2
					ELSE 1
				END DESC
				LIMIT 1
			) AS recommended_action_src,
			COALESCE(
				ps.max_structural_score,
				CASE WHEN n.conserv_state::text ~ '^[1-5]$' THEN (6 - n.conserv_state::integer)::numeric ELSE NULL END
			) AS structural_raw_src,
			COALESCE(
				ps.max_operational_score,
				CASE WHEN n.om_state::text ~ '^[1-5]$' THEN (6 - n.om_state::integer)::numeric ELSE NULL END
			) AS operational_raw_src,
			(
				(SELECT count(*)::numeric FROM %1$I.om_visit_x_node v WHERE v.node_id = n.node_id)
				+ (SELECT count(*)::numeric FROM am.ud_breakdown b
					WHERE b.feature_id::text = n.node_id::text AND upper(trim(b.feature_type)) = 'NODE')
			) AS incident_count_src,
			NULL::numeric AS dwf_raw_src,
			NULL::numeric AS storm_raw_src,
			n.dataquality AS data_quality_src,
			n.dataquality_obs::varchar[] AS data_quality_obs_src
		FROM %1$I.node n
			JOIN %1$I.vf_node ON vf_node.node_id = n.node_id
			JOIN %1$I.sector s ON s.sector_id = n.sector_id
			LEFT JOIN %1$I.cat_node cn ON cn.id::text = n.nodecat_id::text
			LEFT JOIN am.v_ud_inspection_score ps ON ps.asset_type = 'NODE' AND ps.asset_id = n.node_id::text
		WHERE n.state = 1;

		CREATE VIEW am.v_asset_ud_arc_input AS
		SELECT
			a.arc_id,
			COALESCE(i.age, a.age) AS age,
			COALESCE(i.incident_count, a.incident_count_src) AS incident_count,
			COALESCE(i.structural_raw, a.structural_raw_src) AS structural_raw,
			COALESCE(i.operational_raw, a.operational_raw_src) AS operational_raw,
			COALESCE(i.dwf_raw, a.dwf_raw_src) AS dwf_raw,
			COALESCE(i.storm_raw, a.storm_raw_src) AS storm_raw,
			i.strategic,
			i.compliance,
			COALESCE(i.mandatory, false) AS mandatory,
			COALESCE(i.data_quality, a.data_quality_src) AS data_quality,
			COALESCE(i.data_quality_obs, a.data_quality_obs_src) AS data_quality_obs,
			i.inspection_id,
			i.inspection_date,
			COALESCE(i.estimated_cost, a.estimated_cost) AS estimated_cost,
			a.observation_count,
			a.severe_observation_count,
			a.recommended_action_src,
			a.arccat_id,
			a.matcat_id,
			a.dnom,
			a.builtdate,
			a.function_type,
			a.expl_id,
			a.macrosector_id,
			a.sector_id,
			a.drainzone_id,
			a.presszone_id,
			a.dma_id,
			a.code,
			a.the_geom::geometry(MultiLineString, %2$s) AS the_geom
		FROM am.ext_ud_arc_asset a
			LEFT JOIN am.ud_arc_input i USING (arc_id);

		CREATE RULE v_asset_ud_arc_input_update AS ON UPDATE TO am.v_asset_ud_arc_input
		DO INSTEAD
		INSERT INTO am.ud_arc_input (arc_id, mandatory, strategic, incident_count,
			structural_raw, operational_raw, dwf_raw, storm_raw, compliance, estimated_cost,
			data_quality, data_quality_obs)
		VALUES (NEW.arc_id, NEW.mandatory, NEW.strategic, NEW.incident_count,
			NEW.structural_raw, NEW.operational_raw, NEW.dwf_raw, NEW.storm_raw, NEW.compliance, NEW.estimated_cost,
			NEW.data_quality, NEW.data_quality_obs)
		ON CONFLICT(arc_id) DO
		UPDATE SET mandatory = EXCLUDED.mandatory,
			strategic = EXCLUDED.strategic,
			incident_count = EXCLUDED.incident_count,
			structural_raw = EXCLUDED.structural_raw,
			operational_raw = EXCLUDED.operational_raw,
			dwf_raw = EXCLUDED.dwf_raw,
			storm_raw = EXCLUDED.storm_raw,
			compliance = EXCLUDED.compliance,
			estimated_cost = EXCLUDED.estimated_cost,
			data_quality = EXCLUDED.data_quality,
			data_quality_obs = EXCLUDED.data_quality_obs;

		CREATE VIEW am.v_asset_ud_node_input AS
		SELECT
			a.node_id,
			COALESCE(i.age, a.age) AS age,
			COALESCE(i.incident_count, a.incident_count_src) AS incident_count,
			COALESCE(i.structural_raw, a.structural_raw_src) AS structural_raw,
			COALESCE(i.operational_raw, a.operational_raw_src) AS operational_raw,
			COALESCE(i.dwf_raw, a.dwf_raw_src) AS dwf_raw,
			COALESCE(i.storm_raw, a.storm_raw_src) AS storm_raw,
			i.strategic,
			i.compliance,
			COALESCE(i.mandatory, false) AS mandatory,
			COALESCE(i.data_quality, a.data_quality_src) AS data_quality,
			COALESCE(i.data_quality_obs, a.data_quality_obs_src) AS data_quality_obs,
			i.inspection_id,
			i.inspection_date,
			COALESCE(i.estimated_cost, a.estimated_cost) AS estimated_cost,
			a.observation_count,
			a.severe_observation_count,
			a.recommended_action_src,
			a.nodecat_id,
			a.node_type,
			a.builtdate,
			a.expl_id,
			a.macrosector_id,
			a.sector_id,
			a.drainzone_id,
			a.presszone_id,
			a.dma_id,
			a.code,
			a.the_geom
		FROM am.ext_ud_node_asset a
			LEFT JOIN am.ud_node_input i USING (node_id);

		CREATE RULE v_asset_ud_node_input_update AS ON UPDATE TO am.v_asset_ud_node_input
		DO INSTEAD
		INSERT INTO am.ud_node_input (node_id, mandatory, strategic, incident_count,
			structural_raw, operational_raw, dwf_raw, storm_raw, compliance, estimated_cost,
			data_quality, data_quality_obs)
		VALUES (NEW.node_id, NEW.mandatory, NEW.strategic, NEW.incident_count,
			NEW.structural_raw, NEW.operational_raw, NEW.dwf_raw, NEW.storm_raw, NEW.compliance, NEW.estimated_cost,
			NEW.data_quality, NEW.data_quality_obs)
		ON CONFLICT(node_id) DO
		UPDATE SET mandatory = EXCLUDED.mandatory,
			strategic = EXCLUDED.strategic,
			incident_count = EXCLUDED.incident_count,
			structural_raw = EXCLUDED.structural_raw,
			operational_raw = EXCLUDED.operational_raw,
			dwf_raw = EXCLUDED.dwf_raw,
			storm_raw = EXCLUDED.storm_raw,
			compliance = EXCLUDED.compliance,
			estimated_cost = EXCLUDED.estimated_cost,
			data_quality = EXCLUDED.data_quality,
			data_quality_obs = EXCLUDED.data_quality_obs;
	$sql$, v_parent, v_srid);

	GRANT ALL ON TABLE am.ext_ud_arc_asset TO role_basic;
	GRANT ALL ON TABLE am.ext_ud_node_asset TO role_basic;
	GRANT ALL ON TABLE am.v_asset_ud_arc_input TO role_basic;
	GRANT ALL ON TABLE am.v_asset_ud_node_input TO role_basic;
	GRANT ALL ON TABLE am.v_ud_arc_pathology TO role_basic;
END $$
$gwstmt269$;
	EXECUTE $gwstmt270$
COMMENT ON FUNCTION am.gw_fct_am_ud_extent_m(numeric, numeric, numeric) IS
	'Metres covered by one CCTV observation. Both pk_start and pk_end are required; a single pk is 0.'
$gwstmt270$;
	EXECUTE $gwstmt271$
COMMENT ON FUNCTION am.gw_fct_am_ud_extent_factor(numeric, numeric) IS
	'1.0 under 10% of the arc, 1.1 up to 50%, 1.2 above that. Missing length or extent stays 1.0.'
$gwstmt271$;
	EXECUTE $gwstmt272$
COMMENT ON FUNCTION am.gw_fct_am_ud_observation_score(integer, numeric, numeric) IS
	'AWARE score: severity times the extent factor, capped at 5.'
$gwstmt272$;
	EXECUTE $gwstmt273$
COMMENT ON FUNCTION am.gw_fct_am_ud_intervention(integer, varchar, varchar, varchar, varchar, varchar) IS
	'Catalog intervention for this severity. Arguments are intervention_s1 to intervention_s5.'
$gwstmt273$;
	EXECUTE $gwstmt274$
COMMENT ON FUNCTION am.gw_fct_am_ud_defect_cost(varchar, numeric, numeric, numeric, numeric) IS
	'Intervention unit price times metres. MAINTENANCE is 0. Extent 0 is billed as 1 m.'
$gwstmt274$;
	EXECUTE $gwstmt275$
-- >>> bridge 4.17 leftovers

-- 4.17.0 creates ext_ws_arc_asset after the v_asset_ws_arc_input block, and a
-- live 4.17 AM still has ext_arc_asset. Finish the input view here.
DO $$
BEGIN
	IF to_regclass('am.ext_ws_arc_asset') IS NOT NULL
		AND to_regclass('am.v_asset_ws_arc_input') IS NULL
		AND to_regclass('am.ve_asset_ws_arc_input') IS NULL THEN
		CREATE VIEW am.v_asset_ws_arc_input AS
		SELECT a.arc_id, i.mandatory, i.strategic, i.rleak,
			i.mincut_customers, i.mincut_criticity,
			a.arccat_id, a.matcat_id, a.dnom, a.builtdate,
			a.press1, a.press2, a.flow_avg, a.pavcat_id, a.function_type,
			a.expl_id, a.macrosector_id, a.sector_id, a.presszone_id, a.dma_id,
			a.code, a.the_geom
		FROM am.ext_ws_arc_asset a
		LEFT JOIN am.ws_arc_input i USING (arc_id);

		CREATE RULE v_asset_ws_arc_input_update AS ON UPDATE TO am.v_asset_ws_arc_input
		DO INSTEAD
		INSERT INTO am.ws_arc_input (arc_id, mandatory, strategic, rleak)
		VALUES (NEW.arc_id, NEW.mandatory, NEW.strategic, NEW.rleak)
		ON CONFLICT (arc_id) DO UPDATE SET
			mandatory = EXCLUDED.mandatory,
			strategic = EXCLUDED.strategic,
			rleak = EXCLUDED.rleak;

		GRANT ALL ON TABLE am.v_asset_ws_arc_input TO role_basic;
	END IF;
END $$
$gwstmt275$;
	EXECUTE $gwstmt276$
-- Parent TOC still has the 4.17 ids. 4.18.0 rename only looks at the ws_* names.
DO $$
DECLARE
	v_parent text;
BEGIN
	SELECT NULLIF(btrim(addparam->>'parentSchema'), '')
	INTO v_parent
	FROM am.sys_version
	ORDER BY id DESC
	LIMIT 1;

	IF v_parent IS NULL OR to_regclass(format('%I.sys_table', v_parent)) IS NULL THEN
		RETURN;
	END IF;

	EXECUTE format($sql$
		UPDATE %1$I.sys_table SET id = 'ws_arc_output'
		WHERE id = 'arc_output' AND source = 'am'
		  AND NOT EXISTS (SELECT 1 FROM %1$I.sys_table t WHERE t.id = 'ws_arc_output');
		UPDATE %1$I.sys_table SET id = 'ext_ws_arc_asset'
		WHERE id = 'ext_arc_asset' AND source = 'am'
		  AND NOT EXISTS (SELECT 1 FROM %1$I.sys_table t WHERE t.id = 'ext_ws_arc_asset');
		UPDATE %1$I.sys_table SET id = 'v_asset_ws_arc_input'
		WHERE id = 'v_asset_arc_input' AND source = 'am'
		  AND NOT EXISTS (SELECT 1 FROM %1$I.sys_table t WHERE t.id = 'v_asset_ws_arc_input');
		UPDATE %1$I.sys_table SET id = 'v_asset_ws_arc_output'
		WHERE id = 'v_asset_arc_output' AND source = 'am'
		  AND NOT EXISTS (SELECT 1 FROM %1$I.sys_table t WHERE t.id = 'v_asset_ws_arc_output');
		UPDATE %1$I.sys_table SET id = 'v_asset_ws_arc_output_compare'
		WHERE id = 'v_asset_arc_output_compare' AND source = 'am'
		  AND NOT EXISTS (SELECT 1 FROM %1$I.sys_table t WHERE t.id = 'v_asset_ws_arc_output_compare');
		UPDATE %1$I.sys_table SET id = 'v_asset_ws_arc_corporate'
		WHERE id = 'v_asset_arc_corporate' AND source = 'am'
		  AND NOT EXISTS (SELECT 1 FROM %1$I.sys_table t WHERE t.id = 'v_asset_ws_arc_corporate');

		UPDATE %1$I.sys_style SET layername = 'ws_arc_output' WHERE layername = 'arc_output';
		UPDATE %1$I.sys_style SET layername = 'ext_ws_arc_asset' WHERE layername = 'ext_arc_asset';
		UPDATE %1$I.sys_style SET layername = 'v_asset_ws_arc_input' WHERE layername = 'v_asset_arc_input';
		UPDATE %1$I.sys_style SET layername = 'v_asset_ws_arc_output' WHERE layername = 'v_asset_arc_output';
		UPDATE %1$I.sys_style SET layername = 'v_asset_ws_arc_output_compare' WHERE layername = 'v_asset_arc_output_compare';
		UPDATE %1$I.sys_style SET layername = 'v_asset_ws_arc_corporate' WHERE layername = 'v_asset_arc_corporate';
	$sql$, v_parent);
END $$
$gwstmt276$;
	EXECUTE $gwstmt277$
DROP VIEW IF EXISTS am.v_asset_arc_input
$gwstmt277$;
	EXECUTE $gwstmt278$
DROP VIEW IF EXISTS am.v_asset_arc_output
$gwstmt278$;
	EXECUTE $gwstmt279$
DROP VIEW IF EXISTS am.v_asset_arc_output_compare
$gwstmt279$;
	EXECUTE $gwstmt280$
DROP VIEW IF EXISTS am.v_asset_arc_corporate
$gwstmt280$;
	EXECUTE $gwstmt281$
DROP VIEW IF EXISTS am.ext_arc_asset
$gwstmt281$;
	EXECUTE $gwstmt282$
-- >>> reapply 4.18.0 rename and polarity
/*
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
*/

SET search_path = am, public
$gwstmt282$;
	EXECUTE $gwstmt283$
-- Assignation reads these. Sample leaks leave them null and use the spatial match.
ALTER TABLE am.leaks ADD COLUMN IF NOT EXISTS feature_id varchar(16)
$gwstmt283$;
	EXECUTE $gwstmt284$
ALTER TABLE am.leaks ADD COLUMN IF NOT EXISTS feature_type varchar(16)
$gwstmt284$;
	EXECUTE $gwstmt285$
-- Inventory views are read-only (v_). Input views are editable (ve_).
DO $rename$
DECLARE
	parent text;
	old_name text;
	new_name text;
BEGIN
	FOR old_name, new_name IN
		SELECT *
		FROM (VALUES
			('ext_ws_arc_asset', 'v_ext_ws_arc_asset'),
			('ext_ws_node_asset', 'v_ext_ws_node_asset'),
			('ext_ws_link_asset', 'v_ext_ws_link_asset'),
			('ext_ud_arc_asset', 'v_ext_ud_arc_asset'),
			('ext_ud_node_asset', 'v_ext_ud_node_asset'),
			('v_asset_ws_arc_input', 've_asset_ws_arc_input'),
			('v_asset_ws_node_input', 've_asset_ws_node_input'),
			('v_asset_ws_link_input', 've_asset_ws_link_input'),
			('v_asset_ud_arc_input', 've_asset_ud_arc_input'),
			('v_asset_ud_node_input', 've_asset_ud_node_input')
		) AS names(old_name, new_name)
	LOOP
		IF to_regclass('am.' || old_name) IS NOT NULL
			AND to_regclass('am.' || new_name) IS NULL THEN
			EXECUTE format('ALTER VIEW am.%I RENAME TO %I', old_name, new_name);
		END IF;
	END LOOP;

	FOR parent IN
		SELECT DISTINCT NULLIF(btrim(addparam->>'parentSchema'), '')
		FROM am.sys_version
	LOOP
		IF parent IS NULL OR to_regnamespace(parent) IS NULL THEN
			CONTINUE;
		END IF;
		IF to_regclass(format('%I.sys_table', parent)) IS NULL THEN
			CONTINUE;
		END IF;

		FOR old_name, new_name IN
			SELECT *
			FROM (VALUES
				('ext_ws_arc_asset', 'v_ext_ws_arc_asset'),
				('ext_ws_node_asset', 'v_ext_ws_node_asset'),
				('ext_ws_link_asset', 'v_ext_ws_link_asset'),
				('ext_ud_arc_asset', 'v_ext_ud_arc_asset'),
				('ext_ud_node_asset', 'v_ext_ud_node_asset'),
				('v_asset_ws_arc_input', 've_asset_ws_arc_input'),
				('v_asset_ws_node_input', 've_asset_ws_node_input'),
				('v_asset_ws_link_input', 've_asset_ws_link_input'),
				('v_asset_ud_arc_input', 've_asset_ud_arc_input'),
				('v_asset_ud_node_input', 've_asset_ud_node_input')
			) AS names(old_name, new_name)
		LOOP
			IF to_regclass(format('%I.sys_style', parent)) IS NOT NULL THEN
				EXECUTE format(
					'DELETE FROM %I.sys_style s WHERE s.layername = %L AND EXISTS ('
					|| 'SELECT 1 FROM %I.sys_style n WHERE n.layername = %L AND n.styleconfig_id = s.styleconfig_id)',
					parent, old_name, parent, new_name);
				EXECUTE format(
					'UPDATE %I.sys_style SET layername = %L WHERE layername = %L',
					parent, new_name, old_name);
			END IF;

			EXECUTE format(
				'DELETE FROM %I.sys_table WHERE id = %L AND source = %L AND EXISTS ('
				|| 'SELECT 1 FROM %I.sys_table WHERE id = %L)',
				parent, old_name, 'am', parent, new_name);
			EXECUTE format(
				'UPDATE %I.sys_table SET id = %L WHERE id = %L AND source = %L',
				parent, new_name, old_name, 'am');
		END LOOP;
	END LOOP;
END
$rename$
$gwstmt285$;
	EXECUTE $gwstmt286$
-- Inventory and AWARE grades are 1 = best, 5 = worst. Higher raw = higher priority.
-- Views and write-back triggers built before this stored (6 - grade). Drop that flip
-- in place so an upgrade does not have to rebuild the parent overlays.
DO $polarity$
DECLARE
	v_name text;
	v_def text;
	v_hits int;
	v_oid oid;
	v_func text;
BEGIN
	FOREACH v_name IN ARRAY ARRAY[
		'v_ext_ud_arc_asset', 'ext_ud_arc_asset',
		'v_ext_ud_node_asset', 'ext_ud_node_asset',
		'v_ext_ws_node_asset', 'ext_ws_node_asset'
	]
	LOOP
		v_oid := to_regclass('am.' || v_name);
		IF v_oid IS NULL THEN
			CONTINUE;
		END IF;
		v_def := pg_get_viewdef(v_oid, true);
		SELECT count(*) INTO v_hits
		FROM regexp_matches(v_def, '6[[:space:]]*-[[:space:]]*', 'g');
		IF v_hits = 0 THEN
			CONTINUE;
		END IF;
		IF v_hits <> 2 OR v_def !~ 'conserv_state' OR v_def !~ 'om_state' THEN
			RAISE EXCEPTION 'am.% grade polarity is not the expected (6 - grade) pair', v_name;
		END IF;
		v_def := regexp_replace(v_def, '6[[:space:]]*-[[:space:]]*', '', 'g');
		v_def := regexp_replace(v_def, '[[:space:]]*;[[:space:]]*$', '');
		EXECUTE 'CREATE OR REPLACE VIEW am.' || quote_ident(v_name) || ' AS ' || v_def;
	END LOOP;

	FOR v_oid, v_func IN
		SELECT p.oid, n.nspname || '.' || p.proname
		FROM pg_proc p
		JOIN pg_namespace n ON n.oid = p.pronamespace
		WHERE p.proname IN ('gw_trg_am_ud_arc_pathology', 'gw_trg_am_ud_node_pathology')
	LOOP
		v_def := pg_get_functiondef(v_oid);
		SELECT count(*) INTO v_hits
		FROM regexp_matches(v_def, '6[[:space:]]*-[[:space:]]*', 'g');
		IF v_hits = 0 THEN
			CONTINUE;
		END IF;
		IF v_hits <> 2 OR v_def !~ 'conserv_state' OR v_def !~ 'om_state' THEN
			RAISE EXCEPTION '% grade write-back is not the expected (6 - score) pair', v_func;
		END IF;
		v_def := regexp_replace(v_def, '6[[:space:]]*-[[:space:]]*', '', 'g');
		EXECUTE v_def;
	END LOOP;
END
$polarity$
$gwstmt286$;
	EXECUTE $gwstmt287$
-- >>> compliance on tables 4.18.0 skipped

-- 4.18.0 already flipped config_material* and config_catalog* on the broken
-- upgrade. Flip only the tables that file skipped, plus rows 4.17.0 seeded as 10.
DO $compliance$
DECLARE
	v_table text;
	v_parent text;
BEGIN
	FOREACH v_table IN ARRAY ARRAY[
		'config_nodecatalog_def', 'config_nodecatalog',
		'config_linkcatalog_def', 'config_linkcatalog',
		'ws_arc_input', 'ws_arc_output'
	]
	LOOP
		IF to_regclass('am.' || v_table) IS NULL THEN
			CONTINUE;
		END IF;
		IF NOT EXISTS (
			SELECT 1 FROM information_schema.columns
			WHERE table_schema = 'am' AND table_name = v_table
				AND column_name = 'compliance' AND data_type = 'integer'
		) THEN
			CONTINUE;
		END IF;
		EXECUTE format(
			'UPDATE am.%I SET compliance = 11 - compliance WHERE compliance BETWEEN 1 AND 10',
			v_table
		);
	END LOOP;

	FOR v_parent IN
		SELECT DISTINCT NULLIF(btrim(addparam->>'parentSchema'), '')
		FROM am.sys_version
	LOOP
		IF v_parent IS NULL OR to_regproc(format('%I.gw_trg_asset_cat_material', v_parent)) IS NULL THEN
			CONTINUE;
		END IF;
		EXECUTE format($fn$
			CREATE OR REPLACE FUNCTION %1$I.gw_trg_asset_cat_material() RETURNS trigger AS
			$BODY$
			DECLARE
				v_project_type varchar(2);
			BEGIN
				EXECUTE 'SET search_path TO '||quote_literal(TG_TABLE_SCHEMA)||', public';
				SELECT upper(project_type) INTO v_project_type FROM sys_version ORDER BY id DESC LIMIT 1;
				IF TG_OP = 'INSERT' THEN
					INSERT INTO am.config_material_def (
						material, project_type, pleak, age_max, age_med, age_min, builtdate_vdef, compliance
					)
					VALUES (NEW.id, v_project_type, 0.16, 58, 50, 42, 1964, 1)
					ON CONFLICT (material, project_type) DO NOTHING;
					RETURN NEW;
				END IF;
			END;
			$BODY$
			LANGUAGE plpgsql VOLATILE COST 100;
		$fn$, v_parent);
	END LOOP;
END
$compliance$
$gwstmt287$;
END
$am4181$;

DO $guard$
BEGIN
	IF to_regclass('am.arc_input') IS NOT NULL
		OR to_regclass('am.ws_arc_input') IS NULL
		OR to_regclass('am.ud_arc_input') IS NULL
		OR to_regclass('am.ext_arc_asset') IS NOT NULL
		OR to_regclass('am.v_asset_arc_input') IS NOT NULL
		OR to_regclass('am.v_asset_arc_output') IS NOT NULL THEN
		CALL am.gw_tmp_4181_catchup();
	END IF;
END
$guard$;

DROP PROCEDURE IF EXISTS am.gw_tmp_4181_catchup();
