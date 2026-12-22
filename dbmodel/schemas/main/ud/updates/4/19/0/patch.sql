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
	COALESCE(n.code, a.code, c.code, l.code, g.code) AS feature_code,
	COALESCE(n.node_type, a.arc_type, c.connec_type, l.link_type, g.gully_type) AS feature_type,
	COALESCE(n.expl_id, a.expl_id, c.expl_id, l.expl_id, g.expl_id) AS expl_id,
	r.field_user, r.field_date, r.field_annotation, r.field_changes, r.review_changes,
	r.review_user, r.review_date, r.review_annotation,
	r.status, et.idval AS status_name
FROM feature_edit_request r
LEFT JOIN ve_node n ON r.table_name = 'node' AND n.node_id = r.table_id
LEFT JOIN ve_arc a ON r.table_name = 'arc' AND a.arc_id = r.table_id
LEFT JOIN ve_connec c ON r.table_name = 'connec' AND c.connec_id = r.table_id
LEFT JOIN ve_link l ON r.table_name = 'link' AND l.link_id = r.table_id
LEFT JOIN ve_gully g ON r.table_name = 'gully' AND g.gully_id = r.table_id
LEFT JOIN edit_typevalue et ON et.typevalue = 'review_status' AND et.id = r.status::text;


-- ud EPA result_id to varchar(50), as in the common patch. onBlocked raise.
SELECT gw_fct_admin_widen_columns($${"data":{"onBlocked":"raise", "columns":[
	{"table":"rpt_arcflow_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_arcpolload_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_arcpollutant_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_condsurcharge_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_continuity_errors", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_control_actions_taken", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_critical_elements", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_flowclass_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_flowrouting_cont", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_groundwater_cont", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_high_conterrors", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_high_flowinest_ind", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_inp_raingage", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_instability_index", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_lidperformance_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_nodedepth_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_nodeflooding_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_nodeinflow_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_nodesurcharge_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_outfallflow_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_outfallload_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_pumping_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_qualrouting_cont", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_rainfall_dep", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_runoff_qual", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_runoff_quant", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_storagevol_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_subcatchment", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_subcatchrunoff_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_subcatchwashoff_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_summary_arc", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_summary_crossection", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_summary_node", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_summary_raingage", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_summary_subcatchment", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_timestep_critelem", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"rpt_warning_summary", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_inp_raingage", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_subcatchment", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_subcatchrunoff_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_subcatchwashoff_sum", "column":"result_id", "dataType":"varchar(50)"},
	{"table":"archived_rpt_lidperformance_sum", "column":"result_id", "dataType":"varchar(50)"}
]}}$$);

-- ud catalog keys stored narrower than the catalog they reference. onBlocked skip.
SELECT gw_fct_admin_widen_columns($${"data":{"onBlocked":"skip", "columns":[
	{"table":"cat_arc", "column":"shape", "dataType":"varchar(30)"},
	{"table":"cat_link", "column":"shape", "dataType":"varchar(30)"},
	{"table":"man_netgully", "column":"gullycat_id", "dataType":"varchar(30)"},
	{"table":"cat_gully", "column":"brand_id", "dataType":"varchar(50)"},
	{"table":"cat_gully", "column":"model_id", "dataType":"varchar(50)"}
]}}$$);

-- ud feature tables. Their ve_* views are the ones projects customise most. onBlocked skip.
SELECT gw_fct_admin_widen_columns($${"data":{"onBlocked":"skip", "columns":[
	{"table":"arc", "column":"arc_type", "dataType":"varchar(30)"},
	{"table":"arc", "column":"soilcat_id", "dataType":"varchar(30)"},
	{"table":"node", "column":"soilcat_id", "dataType":"varchar(30)"},
	{"table":"gully", "column":"soilcat_id", "dataType":"varchar(30)"}
]}}$$);
