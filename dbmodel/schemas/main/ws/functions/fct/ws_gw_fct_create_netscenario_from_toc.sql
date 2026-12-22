/*
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
*/

--FUNCTION CODE: 3262

CREATE OR REPLACE FUNCTION "SCHEMA_NAME".gw_fct_create_netscenario_from_toc(p_data json)
RETURNS json AS
$BODY$

/*EXAMPLE
SELECT SCHEMA_NAME.gw_fct_create_netscenario_from_toc($${"client":{"device":4, "infoType":1, "lang":"ES"}, "data":{"parameters":{"target":"1", "copyFrom":"2", "action":"DELETE-COPY"}}}$$)

-- fid: 512

*/


DECLARE

object_rec record;

v_version text;
v_result json;
v_result_info json;
v_error_context text;
v_fid integer = 512;

v_name text;
v_descript text;
v_parent_id integer;
v_netscenario_type text;
v_active boolean;
v_expl_id integer;
v_scenario_id integer;

BEGIN

	SET search_path = "SCHEMA_NAME", public;

	-- SELECT giswater
	SELECT giswater INTO v_version FROM sys_version ORDER BY id DESC LIMIT 1;

	-- getting input data
	v_name :=  p_data->'data'->'parameters'->>'name';
	v_descript :=  p_data->'data'->'parameters'->>'descript';
	v_parent_id :=  p_data->'data'->'parameters'->>'parent';
	v_netscenario_type :=  p_data->'data'->'parameters'->>'type';
	v_active :=  p_data->'data'->'parameters'->>'active';
	v_expl_id :=  p_data->'data'->'parameters'->>'expl';


	-- Reset values
	DELETE FROM anl_node WHERE cur_user="current_user"() AND fid=v_fid;
	DELETE FROM audit_check_data WHERE cur_user="current_user"() AND fid=v_fid;

	EXECUTE 'SELECT gw_fct_getmessage($${"data":{"function":"3262", "fid":"'||v_fid||'", "criticity":"4", "is_process":true, "is_header":"true"}}$$)';

	EXECUTE 'SELECT gw_fct_getmessage($${"data":{"message":"3662", "function":"3262", "parameters":{"v_name":"'||v_name||'"}, "fid":"'||v_fid||'", "criticity":"4", "is_process":true}}$$)';

	EXECUTE 'SELECT gw_fct_getmessage($${"data":{"message":"3664", "function":"3262", "parameters":{"v_descript":"'||quote_nullable(v_descript)||'"}, "fid":"'||v_fid||'", "criticity":"4", "is_process":true}}$$)';

	EXECUTE 'SELECT gw_fct_getmessage($${"data":{"message":"3666", "function":"3262", "parameters":{"v_parent_id":"'||quote_nullable(v_parent_id)||'"}, "fid":"'||v_fid||'", "criticity":"4", "is_process":true}}$$)';

	EXECUTE 'SELECT gw_fct_getmessage($${"data":{"message":"3762", "function":"3262", "parameters":{"v_netscenario_type":"'||v_netscenario_type||'"}, "fid":"'||v_fid||'", "criticity":"4", "is_process":true}}$$)';

	EXECUTE 'SELECT gw_fct_getmessage($${"data":{"message":"3670", "function":"3262", "parameters":{"v_active":"'||v_active||'"}, "fid":"'||v_fid||'", "criticity":"4", "is_process":true}}$$)';
	INSERT INTO audit_check_data (fid, result_id, criticity, error_message) VALUES (v_fid, null, 4, concat(''));

	EXECUTE 'SELECT gw_fct_getmessage($${"data":{"function":"3262", "fid":"'||v_fid||'", "criticity":"3", "is_process":true, "is_header":"true", "label_id":"3003", "separator_id":"2008"}}$$)';

	EXECUTE 'SELECT gw_fct_getmessage($${"data":{"function":"3262", "fid":"'||v_fid||'", "criticity":"2", "is_process":true, "is_header":"true", "label_id":"3002", "separator_id":"2009"}}$$)';

	EXECUTE 'SELECT gw_fct_getmessage($${"data":{"function":"3262", "fid":"'||v_fid||'", "criticity":"1", "is_process":true, "is_header":"true", "label_id":"3001", "separator_id":"2009"}}$$)';

	-- process
	-- inserting on catalog table
	PERFORM setval('SCHEMA_NAME.plan_netscenario_netscenario_id_seq'::regclass,(SELECT max(netscenario_id) FROM plan_netscenario) ,true);

	INSERT INTO plan_netscenario (name, descript, parent_id, netscenario_type, active, expl_id,log)
	VALUES (v_name, v_descript, v_parent_id, v_netscenario_type, v_active, v_expl_id, concat('Created by ',current_user,' on ',substring(now()::text,0,20)))
	ON CONFLICT (name) DO NOTHING
	RETURNING netscenario_id INTO v_scenario_id;

	IF v_scenario_id IS NULL THEN
		SELECT netscenario_id INTO v_scenario_id FROM plan_netscenario where name = v_name;
		EXECUTE 'SELECT gw_fct_getmessage($${"data":{"message":"3764", "function":"3262", "parameters":{"v_scenario_id":"'||v_scenario_id||'", "v_name":"'||v_name||'"}, "fid":"'||v_fid||'", "criticity":"3", "prefix_id":"1003", "is_process":true}}$$)';
	ELSE
		EXECUTE 'SELECT gw_fct_getmessage($${"data":{"message":"3766", "function":"3262", "fid":"'||v_fid||'", "criticity":"1", "is_process":true}}$$)';

		IF v_netscenario_type = 'DMA' THEN
			INSERT INTO plan_netscenario_dma (netscenario_id, name, code, descript, expl_id, muni_id, sector_id, pattern_id, graphconfig, the_geom, active)
			SELECT v_scenario_id, name, code, descript, expl_id, muni_id, sector_id, pattern_id, graphconfig, the_geom, TRUE FROM dma WHERE (v_expl_id = ANY(expl_id) AND active = true) OR dma_id = 0 OR dma_id = -1
			ON CONFLICT (netscenario_id, dma_id) DO NOTHING;
		ELSIF v_netscenario_type = 'PRESSZONE' THEN
			INSERT INTO plan_netscenario_presszone (netscenario_id, name, code, descript, expl_id, muni_id, sector_id, head, graphconfig, the_geom, active)
			SELECT v_scenario_id, name, code, descript, expl_id, muni_id, sector_id, head, graphconfig, the_geom, TRUE FROM presszone WHERE (v_expl_id = ANY(expl_id) AND active = true) OR presszone_id = 0 OR presszone_id = -1
			ON CONFLICT (netscenario_id, presszone_id) DO NOTHING;
		END IF;

		EXECUTE 'SELECT gw_fct_getmessage($${"data":{"message":"3768", "function":"3262", "fid":"'||v_fid||'", "criticity":"1", "is_process":true}}$$)';
	END IF;

	-- insert spacers
	INSERT INTO audit_check_data (fid, result_id, criticity, error_message) VALUES (v_fid, null, 3, concat(''));
	INSERT INTO audit_check_data (fid, result_id, criticity, error_message) VALUES (v_fid, null, 2, concat(''));

	-- get results
	-- info
	SELECT array_to_json(array_agg(row_to_json(row))) INTO v_result
	FROM (SELECT id, error_message as message FROM audit_check_data WHERE cur_user="current_user"() AND fid=v_fid order by criticity desc, id asc) row;
	v_result := COALESCE(v_result, '{}');
	v_result_info = concat ('{"values":',v_result, '}');

	-- Control nulls
	v_result_info := COALESCE(v_result_info, '{}');

	-- Return
	RETURN gw_fct_json_create_return(('{"status":"Accepted", "message":{"level":1, "text":"Analysis done successfully"}, "version":"'||v_version||'"'||
             ',"body":{"form":{}'||
		     ',"data":{ "info":'||v_result_info||
			'}}'||
	    '}')::json, 3262, null, null, null);
	
	-- Exception handling
	EXCEPTION WHEN OTHERS THEN
	GET STACKED DIAGNOSTICS v_error_context = PG_EXCEPTION_CONTEXT;
	RETURN json_build_object('status', 'Failed', 'NOSQLERR', SQLERRM, 'message', json_build_object('level', right(SQLSTATE, 1), 'text', SQLERRM), 'SQLSTATE', SQLSTATE, 'SQLCONTEXT', v_error_context)::json;


END;
$BODY$
  LANGUAGE plpgsql VOLATILE
  COST 100;