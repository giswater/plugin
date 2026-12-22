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
	COALESCE(n.code, a.code, c.code, l.code) AS feature_code,
	COALESCE(n.node_type, a.arc_type, c.connec_type, l.link_type) AS feature_type,
	COALESCE(n.expl_id, a.expl_id, c.expl_id, l.expl_id) AS expl_id,
	r.field_user, r.field_date, r.field_annotation, r.field_changes, r.review_changes,
	r.review_user, r.review_date, r.review_annotation,
	r.status, et.idval AS status_name
FROM feature_edit_request r
LEFT JOIN ve_node n ON r.table_name = 'node' AND n.node_id = r.table_id
LEFT JOIN ve_arc a ON r.table_name = 'arc' AND a.arc_id = r.table_id
LEFT JOIN ve_connec c ON r.table_name = 'connec' AND c.connec_id = r.table_id
LEFT JOIN ve_link l ON r.table_name = 'link' AND l.link_id = r.table_id
LEFT JOIN edit_typevalue et ON et.typevalue = 'review_status' AND et.id = r.status::text;


-- ws EPA result_id to varchar(50), as in the common patch. onBlocked raise.
SELECT gw_fct_admin_widen_columns($${"data":{"onBlocked":"raise", "columns":[
	{"table":"rpt_energy_usage", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_hydraulic_status", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_arc_stats", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_node_stats", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_energy_usage", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_hydraulic_status", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_arc_stats", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_node_stats", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_inp_pattern_value", "column":"result_id", "dataType":"varchar(50)"}
]}}$$);

-- ws catalog keys stored narrower than the catalog they reference. onBlocked skip.
SELECT gw_fct_admin_widen_columns($${"data":{"onBlocked":"skip", "columns":[
	{"table":"cat_connec", "column":"connec_type", "dataType":"varchar(30)"}
]}}$$);
