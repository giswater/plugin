# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Fixed

- Psector report composer: `.qpt` templates load from `qgis_composers_folderpath`, or from the plugin folder when that path is empty or missing. Only psector composers are listed. `v_plan_psector` is added to the project when needed and linked to the atlas, and `psector_A4.qpt` no longer carries fixed layers or tables from another project. The `€` symbol prints correctly on Windows.
- Psector dialog, Other prices tab: the search box filters the price list again, by id and by description.
- Psector dialog, Other prices tab: "Set geometry" snaps to the project layers and shows a message in the dialog while it waits for the click on the map.

## [4.19.0] - 2026-12-22

### Added

- Activity trace when the audit addon is installed: entered flows and a fixed list of `gw_fct_*` calls go to `audit.activity` (48 h), every `gw_fct_*` failure to `audit.error` (7 days), and a trigger rolls both up per user and day into `audit.activity_user` (#987).
- Activity rows carry a session id, the plugin version and the tool that was open. Allowlisted calls and `audit.error` keep the feature id and the ids those calls send (`action_mode`, `psectorId`, `psector_id`, `dscenario_id`, `mincutId`, `mapzoneId`, …) (#987).
- Review manager (Utils managers) lists proposed feature changes from `feature_edit_request` and opens each one with the current value next to the proposed widget. Accept writes the edited values through the child view and stores them in `review_changes`; reject only stores the annotation. Pending reviews show Current | Proposed; accepted reviews show Proposed | Applied (#982).
- Store exploitation, municipality, psector and dscenario selectors in EPA result network stats.
- Arc fusion lets you pick `sys_code` the same way as `asset_id`. Arc divide asks whether to keep `asset_id` and `sys_code` on the two new arcs.

### Fixed

- A Go2EPA result name of 31–50 characters fits the child result tables. `result_id` on `rpt_*`, the rpt selectors, `temp_arc`, `temp_node` and `archived_rpt_*` is `varchar(50)` (`archived_rpt_inp_pattern_value` was `varchar(16)`). `anl_*` stays `varchar(16)` (#1023).
- Foreign key columns are as wide as the key they reference. Price ids (`plan_price.id`, `pricecat_id`, `plan_price_compost`, `plan_psector_x_other.price_id`, `plan_reh_result_*.pcompost_id` and every `*_cost` column on the catalogs) are `varchar(30)` like the catalog ids that `gw_fct_import_catalog` and `gw_fct_import_dbprices` write into them. Also widened: `soilcat_id`, `plan_arc_x_pavement.pavcat_id`, `cat_arc.shape` / `cat_link.shape`, `arc.arc_type`, `cat_connec.connec_type`, `man_netgully.gullycat_id`, `plan_reh_result_arc.arc_type`, `element.workcat_id(_end)`, `doc_x_workcat.workcat_id` and `doc_x_visit.visit_id` (`int8`). Brand and model are `varchar(50)` in ud as in ws. New `gw_fct_admin_widen_columns` (3590) does the widening for every 4.19.0 patch (#1023).
- Publication decodes `state` from the full `value_state` catalog, so planified rows keep `state_name` and a `sys_domain` entry when the form query hides that state. `state_type` stays its own domain. Column descriptions cover inventory state, lengths (`COALESCE(custom_length, gis_length)` in metres), `sys_type` / `arc_type`, `is_operative`, mapzone ids and valve `closed` / `broken` (#1003).
- Feature catalog fields (`nodecat_id`, `arccat_id`, `conneccat_id`, `gullycat_id`, `gullycat2_id`, `linkcat_id`) are filtered combos. Typing a catalog id that is not in the list no longer saves.
- Toolbox groups come from `sys_role`. `gw_fct_gettoolbox` no longer runs one query per role, and `sys_role_check` is dropped so a new role only needs a row in `sys_role`.
- EPA selector loads result layers by `sys_table` context, so UD compare layers are not added when compare is empty.
- Double-click on a CMMS attachment opens the file instead of the attachment dialog (#1004).
- A feature-info tab that shares an `orderby` is inserted beside that tab, and every later tab shifts by one, instead of being pushed to the end.
- Replace feature `Keep asset id` now honours the checkbox. Unchecked, the new feature does not receive the old `asset_id`.
- Upgrade from 4.17.x restores WS `om_state` / `conserv_state` foreign keys and form combos, and rebuilds AM schemas that 4.18.0 stamped without applying the 4.17.0 / 4.17.1 tables (`ud_arc_input`, `ws_arc_input`). (#1037)
- Upgrades keep the `gw_trg_edit_controls` triggers, and schemas that lost them in an earlier upgrade get them back. Without them, features with a `lock_level` could be edited or deleted and mapzones 0 and -1 were not protected.
- Deleting a psector no longer runs `ALTER TABLE arc DISABLE TRIGGER`. It sets `edit_disable_arc_fkarray` and the arc FK check is skipped while the flag is true (#1007).
- `xyz_date` is saved on insert and update: node and connec in WS, connec and gully in UD (#1005).
- Replace feature keeps mapzone `nodeParent` and the EPA values in sync for node types whose id is not the feature class, such as custom meters (#1013).
- Clearing `ymax` on a UD node keeps it empty instead of filling it again from the invert.
- Editing a WS node updates `custom_top_elev` only when it changes, so unrelated edits do not fire its triggers.
- Arc fusion lists only active arc catalogs. When both arcs share an inactive catalog the combo stays empty instead of picking another one.
- CIBS integration renames and re-links the remaining parent tables and foreign keys.
- Arc divide keeps `exit_id` on links that exit on a node. It was overwritten with the id of the new arc.
- Edits in the EPA tables of the info form are saved with the SQL column name instead of the translated header.
- Creating or duplicating a netscenario copies `expl_id`, `muni_id` and `sector_id` to its dma and presszone rows.
- A netscenario mapzone in conflict clears its old polygon, and the conflict layers load even when their style fails.
- When a node becomes a valve and already has an `inp_valve` row, empty fields take the `epa_valve_vdefault_*` values.

## [4.18.0] - 2026-11-26

### Added

- Go2EPA dialog can set the result description (`rpt_cat_result.descript`) at creation time.
- CMMS satellite integrated with each ws/ud parent. The feature info form gets `tab_cmms` (visits and attachments, linked by `sys_code`). Unlinking or dropping CMMS removes the tab and the views and keeps the cmms data.
- Add `synoptic_id` and `synoptic_geom` to `mapzone_graph` / `plan_netscenario_mapzone_graph` for mapzone synoptic layout (#965).
- Synoptic layers `v_synoptic_line_<type>` and `v_synoptic_point_<type>` for scada, dma, sector, and the project-specific mapzones (ws: dqa, presszone, supplyzone; ud: dwfzone). SCADA geometry is the schematic `synoptic_geom` (SRID 0). Mapzone lines join the border node to the zone polygon; `flow_sign` keeps the direction (`1` node→zone, `-1` zone→node) (#977).
- `gw_fct_getfeatures` applies `OFFSET (page - 1) * limit` from `pageInfo.page`. `lastPage` is `ceil(count / limit)`, the last 1-based page.
- Change feature type rewrites `code` from the target `cat_feature`: `custom_code_autofill` clears it so the edit trigger regenerates it, `code_autofill` alone copies the feature id, and both false leaves the current code.
- Arc fusion and arc divide give each new arc its own `code`. An explicit `data.code` wins on fusion; otherwise `custom_code_autofill` generates it and `code_autofill` copies the new `arc_id`. Both false leaves `code` null. On divide, `edit_arc_divide.setOldCode` still copies the parent `code` when `custom_code_autofill` is false.
- System parameter `edit_element_geom_from_feature` (default false). When true, the first relation of an element with no geometry copies a point from the associated feature: the feature point for a node, connec or gully, and the midpoint of the line for an arc or link. Flow regulators (FRELEM) are excluded.
- `exploitation.parent_id` (self-FK, #991). A child exploitation remaps feature `expl_id` to the parent and keeps the child in `expl_visibility`. Save is refused when the user has no permission on the parent via `vf_exploitation`.
- User parameter `disable_qgis_selector_zoom` (default false). When true, `gw_fct_getselectors` returns an empty geometry, so the canvas does not move when the selector changes.
- Publication (`publi`) syncs configured source tables through `config_publi_table` and `gw_fct_publi_sync` (`SECURITY DEFINER`, owned by `role_system`). New tables: `sys_metadata`, `sys_domain`, `sync_log`. `role_addon_publi_read` can read the schema. Manage Schemas can link a ws/ud parent. `config_materialized_views` and `gw_fct_refresh_materialized_views` are deprecated (#1003).

### Removed

- `gw_fct_scada_graph_export` and `om_scada_graph_json`. The check no longer reports a saved JSON (#977).

### Changed

- `om_scada_graph.group_id` renamed to `synoptic_id`. Schematic layout moves from `attrib.synopticGeometry` to `synoptic_geom geometry(LineString, 0)`. `v_om_scada_graph` is recreated. `temp_pgr_mapzone_synoptic.group_id` is also `synoptic_id`; `mapzone_graph` has no `group_id` (#977).
- `om_state` and `conserv_state` are 1 = Excellent through 5 = Critical. 4.17 stored the opposite labels, so existing grades change meaning. UD node, arc, connec and gully forms use the `om_state` combo; node and arc forms use the `conserv_state` combo.
- AM reads and writes `conserv_state` / `om_state` as 1 = best, 5 = worst, and stops inverting those grades with `(6 - grade)`. Compliance is 1 = best, 10 = worst; stored values are rewritten with `11 - compliance`.
- AM inventory views are renamed `ext_*_asset` to `v_ext_*_asset` (read-only) and input views `v_asset_*_input` to `ve_asset_*_input` (editable). `am.leaks` gains `feature_id` and `feature_type`.

### Fixed

- Hide `ve_element` from Add Layers and generated projects. `ve_man_genelem` and `ve_man_frelem` load in its place, unchecked, under INVENTORY / NETWORK / ELEMENT. Info on a generic element follows `ve_man_genelem`.
- `gw_fct_workspacemanager` drops sector 0 (Undefined) from `selector_sector` before the snapshot and does not restore it. Saved `cat_workspace` sector arrays lose that 0 (#974).
- Fid 377 D-W roughness range is 0.001 to 0.9 (#975). Fid 166 is an error.
- Create Demand Dscenario from CRM shows "Demand as DMA weight factor" again. When checked, each feature demand is its share of DMA billed volume. DATE_INTERVAL logs the date range (`sys_message` 4760) instead of the PERIOD combo value (#989).
- On valve insert, and when `epa_type` changes to `VALVE`, `epa_valve_vdefault_*` is copied onto `inp_valve` as `valve_type`, `custom_dint`, `setting` and `minorloss`. `status` stays computed on `ve_inp_valve` (#998).
- Seed `edit_insert_show_elevation_from_dem` on existing UD users. 4.9 removed it, so a new node form never filled `top_elev` from the DEM.
- Info on a generic element follows the GenElement layer (`ve_man_genelem`). `config_info_layer` only had `ve_element` (hidden since 4.17.7) and `ve_man_frelem`, so a click on GenElement returned "No feature found".

## [4.17.8] - 2026-11-24

### Added

- Arc insert form prefills node top elevations and `z1`/`z2` from the snapped nodes. `r1`/`r2` stay empty until the catalog section exists.

### Changed

- Check fid 166 is an error instead of a warning.
- Toolbox `Fluid type analysis` (`config_toolbox` 3424) is active. `3492` stays inactive (#1000).
- Sample projects set `edit_connect_autoupdate_fluid` to FALSE. Empty schemas keep TRUE (#1000).
- `fluid_type` on link forms is not mandatory (#1000).
- `cat_arc` form field `bulk` points at `thickness` (label `Thickness:`), so the arc-catalog column header follows the project language.

### Fixed

- UD `ve_arc` slope, `sys_y` and `z` use the same elevation as `sys_elev` (`custom_elev` / `elev`, then the node). The 4.17.0 fallback preferred the node invert, so a one-sided `y2` or `custom_elev2` moved `sys_elev2` and left slope unchanged. Slope is `numeric(12,4)` (#996).
- Clearing `y1` or `y2` on an arc drops the matching arc invert, so `sys_*` falls back to the node. `edit_slope_direction` reverses a new arc from the node invert when the arc has no y/elev, and leaves `sys_slope` NULL so the view keeps following the node (#996).
- UD fluid-type analysis follows interconnected connecs and gullies and updates when either the arc or the node changes. With `edit_connect_autoupdate_fluid`, editing a connec or gully takes `fluid_type` from its arc, and changing the arc pushes `fluid_type` to the connecs, gullies and links on that arc. Upstream features keep their own value (#997).
- A link takes `fluid_type` from its connec or gully. Moving or reconnecting a feature no longer copies `fluid_type` onto the connecs and gullies that drain into it (#997).
- `gw_fct_psector_merge` and `gw_fct_psector_duplicate` copy `plan_psector_x_other` onto the new psector (`observ`, `the_geom`, new `psector_id`). A shared `price_id` is one row and the measurements are summed. UD state-0 gully copy uses `gully_id` (#994).
- Show `observ` on the EPA-tab dscenario edit dialog. 4.17.0 registered the field only on `inp_dscenario_*` forms; that tab edits `ve_inp_dscenario_*` (#995).
- Create Demand Dscenario from CRM (`config_toolbox` 3110) shows "Demand as DMA weight factor" again. When checked, each feature demand is its share of DMA billed volume.
- On valve insert and when `epa_type` changes to `VALVE`, `epa_valve_vdefault_*` is copied onto `inp_valve` (`valve_type`, `custom_dint`, `setting`, `minorloss`). `status` stays computed on `ve_inp_valve` (#998).
- WS Go2EPA demand patterns compare `connec_id` as text, so a junction fed by a connec no longer fails with `integer = text`.
- WS Go2EPA keeps an inlet `head` on the inlet `addparam`. An inlet with `head` is exported as a reservoir and that head fills `elev` / `top_elev`. Reservoirs with `head` still do the same.
- New-link form fills `feature_type` and `exit_type` from the drawn endpoints. An empty combo no longer falls through to `ARC`.
- Feature relations list links that exit on the node (`exit_type = NODE`).
- Inserting a flow regulator (FRELEM) from a feature's info form passes the parent node. `gw_trg_edit_element` writes `element_x_node` and skips the geometry snap when `node_id` is set.
- Info Apply stays in edit mode and does not ask to confirm. It re-reads the row, including autoupdate siblings (`sys_elev`, `z`, `y`), and skips widgets that come back without `value` so the refresh does not abort.
- Arc insert catalog dimensions follow `feat_<id>_vdefault` only. Another `arccat_id` / `nodecat_id` default no longer fills `cat_geom*` while the catalog combo is empty. Apply re-reads the stored row.
- New macrodma id is `max(positive id) + 1` (or 1 when none exist). The create dialog leaves the id read-only.
- Feature insert stores a NULL `muni_id` as 0.
- Mapzone graphconfig check messages match what the check counts.
- `gw_fct_setfeaturereplaceplan` and `gw_fct_psector_merge` log lines go through `gw_fct_getmessage` (`sys_message` 4764-4788) so they follow the project language.
- Plan-tab pjoint rows use `sys_message` 4790 (connec) and 4792 (gully) instead of a hardcoded English description.
- SCADA graph node pick snaps to `ve_node`. The attribute table was leaving `v_om_scada_graph` as the current snap layer.
- `gw_fct_getfeatures` paginates non-desktop devices with `OFFSET (page - 1) * limit`. `lastPage` is `ceil(count / limit)`.

## [4.17.7] - 2026-11-11

### Added

- Go2EPA stores the SHA-256 of the exported INP in `rpt_cat_result.addparam` (`inpSha256`), including recursive EPA runs. Existing `addparam` keys are kept.
- EPA Result Manager warns before deleting a result that other results use as `parent_id`. Schema adds `rpt_cat_result.parent_id` → `result_id` (`ON DELETE SET NULL`); the plugin no longer clears `parent_id` itself.

### Fixed

- Mincut postnumber autocomplete no longer fails when the street name contains an apostrophe.
- Go2EPA result name field allows up to 50 characters to match `rpt_cat_result.result_id`.
- go2epa Close button (`btn_close`) gets `widgetfunction` `closeDlg` for web / dynamic clients.
- EPA Result Manager web list (`epa_results`): add `isvalidated` to the query and tableview, plus `btn_toggle_validated` (`toggleValidated`) in the top toolbar.
- Expose `parent_id` on `v_ui_rpt_cat_result`.
- `gw_fct_epa2data` fills `connec_add.demand_max/min/avg` (and matches `VN{link_id}` results); connec forms expose those fields (#990).

## [4.17.6] - 2026-10-07

### Fixed

- Renaming a ws/ud schema updates the parent link stored by every satellite (utils, am, cm, cmms, cibs, publi, multilang), so utils updates and Manage Schemas keep pointing at the renamed parent.
- End feature warns on the element or link tab when none of its layers are loaded, and disables the map and expression selection buttons on that tab.
- Selecting or removing features that sit on more than one layer (element: `ve_man_genelem` and `ve_man_frelem`) refreshes every layer. Previously only the first layer's highlight updated until the map was moved.
- Feature Replace no longer copies audit fields (`created_at`, `created_by`, `updated_at`, `updated_by`) to the new feature (#967).
- Return messages from `gw_fct_synoptic_core` via `gw_fct_getmessage`; same on Failed in scada graph check and mapzones v1.
- `gw_fct_graphanalytics_omunit`: re-point / zero `omunit.macroomunit_id` before deleting orphaned `macroomunit` rows so `omunit_macroomunit_id_fkey` is not violated (#968).
- UD `ve_cat_feature_node` exposes `graph_delimiter` (view, form field, edit trigger); it was present on WS only (#966).
- UD `cat_link` recreated like UD `cat_arc` (`shape`/`geom1`..`geom8` instead of WS `pnom`/`dnom`/`dint`/`dext`); data migrated from `_cat_link_` (#969).
- UD go2epa FIXED outfalls export `inp_outfall.stage`. The previous export wrote the node inventory state (#959).
- Go2EPA manager: corporate toggle now works in UD projects (no `gw_fct_epa2data` there).

## [4.17.5] - 2026-10-06

### Fixed

- UD `dma.the_geom` / `ve_dma.the_geom` follow the project SRID. The 4.7.0 patch recast them to EPSG:25831, so schemas created with `--srid` other than 25831 left DMA at 25831.
- `gw_fct_setinitproject` interpolates `cur_user` / `addSchema` as `format()` arguments so a first project open with no exploitation selected returns Accepted and inserts `cat_users`.
- `gw_fct_admin_role_upsertuser` grants the tier and upserts `cat_users` when the PostgreSQL role already exists (NOLOGIN); delete deactivates the catalog row instead of removing it.
- Admin dialog does not `CREATE EXTENSION` unless the session is a superuser (`intarray` / `fuzzystrmatch` belong in `gw db init`).
- Utils/cibs 4.17.5 patches grant `SELECT` to `role_basic` and reassign installer-owned relations to `role_system`.

## [4.17.4] - 2026-10-05

### Fixed

- `gw_fct_pg2epa_fill_data`: always require `value_state_type.is_operative = TRUE` so FICTICIO / non-operative features are not exported (regression from the psector/`vf_*` path).
- `gw_fct_pg2epa_fill_data` WS: filter connecs by `is_operative` and nest link insert under `networkmode = 4`; UD: drop redundant node `is_operative` filter (arcs already gate nodes).
- `gw_fct_pg2epa_nod2arc`: keep VALVE/SHORTPIPE nodarcs on the psector/operative boundary. Endpoint cleanup now uses `t_numarcs` (`temp_t_arc`) instead of `ve_inp_pipe`, so the `_n2a` arc is no longer dropped while its junctions remain.

## [4.17.3] - 2026-10-02

### Added

- Keep user settings in `init.config` when moving to a new Giswater minor version by copying them from the previous Roaming folder.

### Fixed

- UD Info Log warnings come from `rpt_warning_summary` as well as the classic `temp_csv` import. A warning does not fail the result.
- `gw_fct_rpt2pg_log` DETAILED USER INPUT OPTIONS reads from `rpt_cat_result.inp_options` (fallback to `config_param_user`).

## [4.17.2] - 2026-09-30

### Fixed

- Read form combo ids with `get_combo_value` instead of `currentData()` when enabling lot relations, saving lots and workorders, and checking UD pattern type. `currentData()` is the row `[id, idval]`, which produced SQL like `campaign_id = ['', '']`.
- Stop treating an unchanged `epa_type` as a change on info-form Accept. The snapshot used the combo label (empty or "Loading..." while the async combo loads). Compare and restore the id via `GwAsyncComboBox.selected_id`.
- Open Check Project (and other dynamic dialogs) when a `config_form_fields` row has `layoutorder` null. The widget is skipped with a warning instead of crashing on `int(None)`.
- Lower `wntr` requirement to `>=1.2.0` so QPIP can resolve under QGIS NumPy 1.x constraints (`wntr>=1.4` needs NumPy 2.2+).
- Fix mincut hydrometer list (`tbl_mincut_hydro`): `config_form_list` / `config_form_tableview` still used `hydrometer_customer_code` after the 4.12 rename to `hydro_customer_code`, so `gw_fct_getlist` failed with 42703.

## [4.17.1] - 2026-09-24

### Fixed

- Fill the element catalog combo for types whose id contains an underscore (`EHYDRANT_PLATE`, `EPROTECT_BAND`, `EIOT_SENSOR`). The form query was truncated at the first underscore, so the dropdown was empty.
- Place `dataquality` and `dataquality_obs` on GENELEM element forms when `layoutorder` was null, so the info dialog no longer warns that the widgets are not configured.
- Link a new element created from a feature's Elements tab into `element_x_*` on save. The Insert click had no parent form left, so the relation was never written.
- Fix schema rename crashing after the name change (`cmb_project_type`) and leaving the database connection in an aborted transaction. Create-on-existing-name waits for that rename before running `init.sql`.
- Fix `gw_trg_plan_psector_link` comparing integer `connec_id`/`gully_id` to text variables. `gw_fct_setarcdivide` failed with `integer = text` when reconnecting links inside a psector.
- Restore `comboIds`/`comboNames` on info forms for qwc2 (`device` 5) in `gw_fct_getformfields` and `gw_fct_getchilds`. Desktop (`device` 4) still loads combos from `queryText`.
- Fix `featuretype_change_btn` to handle empty values for fluid, location, category and function type.
- Network update (`update_step`) reloads `base/fct` and `base/ftrg` before applying version patches, so new trigger functions such as `gw_trg_set_updated` exist. Workaround until function bodies ship inside patches.
- Network update no longer crashes on `am`/`cm`/`audit` lockstep bumps: those manifests declare `update_step` and `version_bump`, and QGIS uses the same profile fallback as the CLI.
- Fix curve plot area calculation for NumPy 2.4+ (`np.trapezoid`, with `np.trapz` fallback for 1.x).

## [4.17.0] - 2026-09-17

### Added

- Fast print and Multi psector print load `.qpt` templates from `qgis_composers_folderpath`, same as mincut composer.
- Add `observ` column to `inp_dscenario_%` tables.
- Add `custom_code_autofill` column to `cat_feature` and `config_mapzones` tables.
- Materialize graph inundation into `anl_graphinundation` / `v_anl_graphinundation` for QGIS temporal playback.
- Extend `hydraulic_engine` Go2Epa path to UD (SWMM); fall back to classic EPA when the package is missing.
- Allow Execute EPA on Linux for UD when `hydraulic_engine` is installed.
- Add `btn_child` to campaign manager dialog to create a child campaign.
- Add Force node checkbox and node picker on UD Connect / Gully to network dialogs (`forceNode` / `forcedNodes`, `exit_type=NODE`).
- Add Extra filters on Connect to network dialogs (`extraFilters` for arc/node KNN). Extra filters retarget an existing link only when Force reconnect is checked; new links are always created.
- Add editable `userdefined_geom` checkbox to link info forms.
- Add filters to EPA result manager (status, network type, exploitation, exec date from).
- Add validated flag (`isvalidated`) to EPA results with toggle and filter in EPA result.
- Add `direct_insert` to `config_visit_parameter`. When true, Accept on a new visit inserts a default event and skips the extra event form.
- Add Config O&M checkbox `om_visit_direct_insert` (Visit direct insert) next to Visit parameter.
- Add Visit type combo (planned / unexpected) to the Add Visit form.

### Changed

- Rename Connect / Gully to network dialog layouts (`lyt_link_configuration`, `lyt_feature_selection`, `lyt_arc_selection`, `lyt_node_selection`, `lyt_extra_filters`).
- Generate `resources/gis/locales.sqlite` from `locales.sql` when missing instead of tracking the sqlite file.
- Keep `link.userdefined_geom` when provided on `ve_link` edit; set it to TRUE only on INSERT or when geometry changes.
- Skip `gw_fct_linktonetwork` entirely for links with `userdefined_geom` TRUE.
- Document optional manual install of `hydraulic_engine==0.9.0` for Go2Epa in README (kept out of `requirements.txt` / QPIP because of NumPy/SciPy conflicts with QGIS’s Python); include SciPy alignment steps and macOS codesign.
- Document macOS QPIP native-library codesign workaround for Go2Epa / `hydraulic_engine` in README.
- Refactor Go2Epa hydraulic_engine integration to share execute/import flow for WS and UD.
- Require `hydraulic_engine>=0.7.0` and align Go2Epa runners with its EPANET/SWMM export API.
- Remove unused `DEPRECATED` EPA result status; migrate any remaining rows to `ARCHIVED`.
- Rename feature-form Elements tab context menu from "Delete element" to "Delete element relation".

### Fixed

- Bind Elements-tab context menus to the clicked table: elements keep insert/delete/open/link, dscenario tables only show Remove from dscenario.
- Hide the feature-form Open Link action when the `link` widget is hidden in `config_form_fields`; warn if the widget is missing.
- Persist `visit_type` on Add Visit and capture `om_visit.muni_id` (and `sector_id`) in `gw_trg_om_visit`.
- Show `gw_fct_setfields` errors only on the info form, not also on the QGIS message bar.
- Open Help from Create project (and other dialogs) via Qt instead of `webbrowser`/`subprocess`, which crashed QGIS on Python 3.12+ (ResourceWarning from `Popen.__del__`). Skip `config_param_system` lookup when no schema is loaded.
- Hide Go2Epa option `inp_report_onlymaxmin_values` when `hydraulic_engine` is not installed (`find_spec` only; no package import).
- Defer `hydraulic_engine` import until Execute EPA actually uses it (export-only / import-only no longer load wntr on first run).
- Open catalog from Replace feature without crashing when combo fields have no `comboIds` (async `queryText` path).
- Show human-readable tooltips for Network Utilities and File Transfer toolbar buttons.
- Clear `selector_inp_dscenario` when creating a sample (same as `selector_psector`); fix `gw_fct_setinitproject` to delete from `selector_inp_dscenario`.
- Resolve `v_man_table` from `cat_feature` on `gw_trg_edit_link` child views so inserts into `ve_link_link` / `ve_link_condlink` write `man_pipelink` / `man_conduitlink`.
- Fix `gw_fct_linkexitgenerator` to filter links by sector_id > 0 when is called from `gw_fct_pg2epa_fill_data` function.
- Do not mark read-only non-mandatory fields Unique: QGIS paste was inventing `_1` / `1,2,3` (ConfigLayerFields still uses Soft NotNull so native Add Feature OK stays enabled on empty PKs).
- Paste onto mapzones with `expl_id`/`muni_id` `int4[]` (Sector, DMA, …): wrap a scalar copied from Exploitation and open the native form. QGIS was inserting `integer` into `integer[]` and skipping the dialog.
- Fix Connect to network Force reconnect + Extra filters: rebuild link from the connect, join `vf_arc`/`vf_node` inside KNN on `arc`/`node`, and log when no candidate is found.
- Drop `expl_id` parent filter on mapzone combos (`dma_id`, `presszone_id`, `dwfzone_id`); list all active mapzones like `sector_id` / `dqa_id`.
- Auto-loaded ValueRelation lookups are created on the GUI thread only, using the VR `keyColumn` (not `id`). Invalid leftovers are dropped; missing tables are not added to HIDDEN.
- UD `dwfzone_id` ValueRelation targets `ve_dwfzone` (not `ve_dma`); `gullycat_id` targets `cat_gully` (not `cat_grate`); `omzone_id` no longer points at `ve_dma`.
- Add Layers no longer moves the HIDDEN autoload: it deletes, reloads, and rebinds ValueRelations to the new `layer.id()`.
- ConfigLayerFields no longer leaves an empty ValueMap on text catalog fields (`macroexploitation.name` / `descript`): that made attribute-table edits revert on blur while the edit buffer stayed dirty.
- Clear the `multiple_option` typeahead after selecting a value and drop that value from the suggestion list.
- Load missing ValueRelation lookup tables (`sys_feature_type`, `macroexploitation`) into the HIDDEN group so native QGIS forms do not fall back to a frozen ValueMap.
- `ve_exploitation.macroexpl_id` ValueRelation uses `macroexploitation`, not `ve_macroexploitation`.
- Strip leftover self-ValueRelation from mapzone PK text fields (`ve_exploitation.expl_id`, `ve_dma.dma_id`, …).
- Do not auto-load `macroexploitation` into MAP ZONES; VR puts it in HIDDEN if missing. Add Layers shows it unchecked while in HIDDEN; checking reloads it into MAP ZONES.
- Apply native ValueRelation as configured (including `allowMulti`) instead of wiping the widget with an empty ValueMap first (`cat_material.feature_type` / `featurecat_id`).
- ConfigLayerFields now resolves geometryless catalog tables (`cat_material`, `cat_*`) so native forms actually get `getinfofromid` / CFF.
- Native form widgets fall back to `config_form_fields` when `gw_fct_getinfofromid` fails (missing `v_config_form_fields`).
- Fix Go2Epa hydraulic-engine result import crash when JSON `message` is null (`NoneType` has no attribute `get`).
- Fix EPANET-only `only_extrema` being passed to SWMM `export_result`.
- Fix `gw_fct_setsearch` function to use `COALESCE` to handle NULL geometry in `ve_address` table.
- Fix creation of temporary table `temp_ve_arc_geom_selector` to use `vf_arc` view.
- Fix performance on `sys_fprocess` queries.
- Fix open dialogs to skip database connection check when `skip_db_check` is True.
- Fix link_to_gully dialog adding widgets to select arcs by expression and by canvas clicking on the map.
- Mapzone manager create dialogs: `expl_id`/`sector_id`/`muni_id` arrays are optional with default Undefined (0); mapzone PK is empty, non-editable and assigned by `urn_id_seq`.
- Update mapzone `code` via `gw_fct_generate_code` when `gw_fct_graphanalytics_mapzones_v1` writes geometry directly to the table.
- Feature form `muni_id` uses ValueRelation on `ve_municipality` instead of a frozen ValueMap.
- `gw_fct_setfeaturereplace` restores `edit_connec_proximity` / `edit_gully_proximity` / `edit_arc_searchnodes` from the original column so a NULL `value` does not rewrite the param.
- Overlapping labels on UD element forms (TAPA/COVER): `ve_element` CFF had duplicate `layoutorder` for brand/rotation and model/top_elev, and `expl_id` alone in `lyt_data_2`.
- Add `addparam`, `is_templayer` and `active` to the Add category dialog (`config_style`).
- Show next `config_style.id` from `config_style_id_seq` as a read-only preview; INSERT lets the column default assign it. Active defaults to true.
- Network lockstep 4.16.1→4.17.0 with CIBS: recreate `v_hydrometer` from `cibs.hydrometer`, skip duplicate `config_form_tableview` doc rows, read `sys_version.language` with `LIMIT 1`.

## [4.16.1] - 2026-07-31

### Added

- Show hydraulic steps progress in EPA Execute dialog.

### Changed

- Improve EPA Execute cancel behavior.
- Improve general progress display in EPA Execute dialog.
- `gw_fct_getgraphinundation` now inserts into Postgres instead of returning a large GeoJSON FeatureCollection.

### Fixed

- Ensure QPIP dependency folder stays on `sys.path` when QPIP is disabled or uninstalled.
- Fix open advanced settings dialog.
- Update database connection handling.
- Update condition to exclude 'MINSECTOR' in query text exploitation.
- Comment out repeated paths check for future consideration
- Reorder utilities icons list.
- Fix `gw_fct_linktonetwork` function to add `minPipeDiameter` variable for massive process and adjust diameter comparison logic.
- Fix visits views to use selector filters.

## [4.16.0] - 2026-07-24

### Added

- Add force reconnect parameter to `gw_fct_setlinktonetwork` function.
- Integrate `hydraulic_engine` in Go2Epa for WS (EPANET) execute and result import; UD and missing package keep the classic EPA path.
- Allow Execute EPA on Linux for WS when `hydraulic_engine` is installed; keep it Windows-only for UD.
- Require Execute EPA when Import results is selected in Go2Epa.
- Add `inp_report_onlymaxmin_values` EPA option to store only max/min results when importing with hydraulic_engine.
- Add `hydraulic_engine` dependency to `requirements.txt`.

### Fixed

- Fix blank multilingual projects: respect locale `cat_feature.active` and keep MULTI-CREATE `config_form_fields` (skip sample CFF wipe in empty profile).
- Fix `gw_fct_mincut_minsector` and `gw_fct_setmincut` functions to count hydrometers correctly.
- Fix selector performance on large projects: optimize `vf_node`/`vf_arc`/`vf_connec`/`vf_element`/`vf_link` filters and stop probing `ve_node` inside `gw_fct_setselectors` (check-all exploitations was multi-second).
- Fix `vf_element` view to use `COALESCE(pp.state, e.state)` instead of `e.state` with plan_psector_x_node.
- Fix `admin_catalog` to check if audit schema is fully installed.
- Fix `update` to use the correct language from `sys_version` table.
- Fix `gw_fct_create_querytables` and `gw_fct_manage_temp_tables` functions to create indexes on the geometry columns.

## [4.15.4] - 2026-07-21

### Fixed

- Fix admin dialog: refresh Project Schema list after a connection error.
- Fix admin dialog: list all WS/UD schemas on the active connection.

## [4.15.3] - 2026-07-17

### Fixed

- Fix `tools_db.ensure_service_auth` to get correct credentials from `pg_service.conf`.
- Fix config_form_fields `dv_querytext` to use `vf_hydrometer` and `hydro_customer_code` instead of `v_rtc_hydrometer` and `hydrometer_customer_code`.

## [4.15.2] - 2026-07-16

### Fixed

- Fix `gw_fct_setnodefromarc` function to return the correct error message with `gw_fct_exception_others` function.
- Fix admin dialog: do not show ghost schemas in parentheses when switching connections or after delete; restore selection only if the schema exists on the current connection.
- Fix admin dialog: persist last selected schema per connection instead of globally.
- Fix admin dialog: refresh schema list and project info when switching connections (ignore stale async load results).
- Fix admin dialog: avoid `TypeError` and missing-table warnings when a deleted or invalid schema is still selected.
- Fix admin dialog: show PostgreSQL/PostGIS/pgRouting versions for the active connection even when the server version is incompatible.
- Fix admin dialog: pg_service connections without user/password in `pg_service.conf` now prompt credentials via QGIS (same as Browser) instead of failing with `fe_sendauth`.

## [4.15.1] - 2026-07-15

### Fixed

- Fix `gw_trg_edit_inp_gully` trigger to use `gully_method` instead of `method`.
- Fix `gw_trg_edit_inp_node` trigger to use `gully_method` instead of `method`.
- Fix `gw_trg_edit_node` trigger to use `gully_method` instead of `method`.
- Fix `gw_fct_setmincut` use DISTINCT ON to avoid duplicate records in `om_mincut_valve`.
- Fix check if column `addparam` exists in `sys_version` table.

### Changed
- Refactor `v_om_mincut_initpoint`: now uses a JOIN instead of a LEFT JOIN with `selector_mincut_result` and removes the check for `id > 0`.

## [4.15.0] - 2026-07-13

### Added

- Add unique index on `link` table to enforce feature_id and feature_type uniqueness when state is 1 and feature_id is not null.
- New validation message for invalid or missing QGIS project CRS (EPSG) on pg2epa INP export.
- New validation message for `sys_code` not null and `sys_code_autofill` activated.

### Changed

- Change `dataquality_obs` type to text[] in `arc`, `node`, `connec`, `link`, and `element` tables.
- Change `edit_sys_code_autofill` variable to accept new values: `uuid`, `code`, `none`.

### Fixed

- Fix schema integration of `cibs` and `utils`.
- Change wmeter_number type to text in ext_hydrometer table.
- Fix `gw_fct_settoarc` so setting `to_arc` no longer auto-adds the node to mapzone's `graphconfig`, it only updates `toArc` when the node is already configured as `nodeParent` (avoids duplicate mapzone delimiters after arc divide). 
- Fix `dqaId` parameter parsing (`dqaId` was incorrectly read from `presszoneId`).
- Fix `gw_fct_setsearch` function to improve `sys_query_text_add` functionality.
- Fix `gw_fct_setnodefromarc` function to return the correct error message.
- Fix `gw_trg_edit_<feature>` triggers to set the correct state in the polygon table.
- Fix `gw_trg_edit_psector` trigger to set the correct state in the polygon table.

## [4.14.5] - 2026-06-25

### Fixed

- Fix `get_major_version` function on `tools_qgis` to return the correct major version.

## [4.14.4] - 2026-06-19

### Fixed

- Fix `gw_fct_setselectors` and `gw_fct_getselectors` functions using cat_manager configuration.

## [4.14.3] - 2026-06-15

### Fixed

- Fix `add_demand_check`, initialize cur_step correctly.

## [4.14.2] - 2026-06-12

### Fixed

- Fix `gw_fct_graphanalytics_mapzones_v1` function to set `expl_visibility` and `expl_id` in mapzones expl_ids.

## [4.14.1] - 2026-06-11

### Fixed

- Fix `config_form_fields` `dv_querytext` to use `ve_exploitation` instead of `vf_exploitation` for `macroexpl_id` filter column.
- Enable and require `sector_id` and `muni_id` on netscenario mapzone forms `plan_netscenario_dma` and `plan_netscenario_presszone`.
- Fix netscenario mapzone Create/Update in `mapzone_manager` to upsert into `plan_netscenario_*` (not operative `ve_*`) and refresh the netscenario table after accept.
- Fix `gw_fct_graphanalytics_mapzones_v1` function to filter by `expl_id` in the graphconfig.
- Fix `gw_fct_graphanalytics_mapzones_v1` function to use `expl_visibility` with `expl_id` in the views.
- Add missing `cur_user` filter to `config_param_user` queries for `epa_dscenario_percent_hydro_threshold` parameter.
- Fix netscenario views to use `vf_exploitation` to filter with permissions.

## [4.14.0] - 2026-06-10

### Added

- Add "Filter by selector" checkbox to mapzone manager to toggle between exploitation-permission scope and user selector scope.
- Persist mapzone manager "Filter by selector" checkbox state per user session (defaults to checked on first open).
- Add `vf_exploitation` view (based on `cat_manager` and `admin_exploitation_x_user`).
- Add `v_ui_*_sel` mapzone views for selector-based filtering (`selector_sector`, `selector_macrosector`, `selector_expl`).
- New tests for `vf_exploitation` view and mapzones `_sel` views.

### Changed

- Refactor mapzone `v_ui_*` views to filter by `vf_exploitation` instead of inline selector filters.
- Improve `gw_fct_graphanalytics_manage_temporary` now uses the new `vf_exploitation` view to filter with permissions.

### Fixed

- Fix `gw_fct_getprofilevalues` function to use the correct columns for ud and ws.

## [4.13.1] - 2026-06-04

### Fixed

- Fix `graphanalytics_mapzones` function by adding `mapzone_type` filter to graph delete queries in order to avoid deleting graph records belonging to other mapzone types stored in the same table.
- Fix `cibs`.`cat_hydrometer_category` table by changing the id type to int4 and add foreign key constraint for cat_period_id in hydrometer_period table.
- Fix `graphanalytics_mapzones` mapzones for ud can also be in SelfConflict, fix small bugs.
- Fix `graphanalytics_omunit` function by resetting `omunit_id` to 0 when the referenced omunit no longer exists.

### Removed

- Remove default value for `dataquality_obs` columns.

## [4.13.0] - 2026-06-03

### Added

- Add new key `sys_limit` to `config_param_system` to set the limit of the search results, modify the `gw_fct_getsearch` function to use the new key, default to 10.
- Add new columns `dataquality` and `dataquality_obs` to the `node, arc, connec, link, element and gully` tables.
- Add new column `turns_count` to the `man_valve` table.

### Changed

- Ignore TCV valves on `sys_fprocess` process 368.

### Fixed

- Update messages for arcs without start/final nodes.
- Update `gw_fct_admin_manage_fields` function to use the correct schema name and table name.

## [4.12.0] - 2026-06-01

### Added

- **Manage Schemas** dialog (`GwManageSchemasDialog`): single UI to inventory network anchors and manage satellite schemas (utils, cibs, AM, CM, audit) with contextual actions, fixed geometry, and refresh after admin load.
- Connection selector and read-only **system info** panel in Manage Schemas (PostgreSQL / PostGIS / PgRouting versions and missing extensions); switch DB connection without closing the dialog (`reload_connection_for_manage_schemas`).
- Rename and delete actions for network (WS/UD) schemas from Manage Schemas, wired to existing admin rename/delete flows.
- `_admin_catalog` module and `AdminLoadTask`: fast `pg_catalog` inventory (schemas with `sys_version`, aux flags, pending updates) instead of repeated `information_schema` round-trips.
- `GwSchemaBuilderTask`: generic `QgsTask` around `giswater_admin.engine.SchemaBuilder`, replacing legacy per-schema create threads (`project_schema_*_create`).
- New **`cibs`** schema and manifest; `sys_version` on cibs; WS/UD integration SQL and admin actions to create, update, adapt, and copy hydrometer data from a selected network parent.
- Hydrometer model refresh (4.12.0): `ext_hydrometer_period`, `v_`/`ve_` hydrometer views, editable `ve_hydrometer_period`, and `v_cat_*` catalogue views; sample dumps and forms updated.
- AM/CM manifests and parent-schema creation stubs from Manage Schemas (WS-only AM).
- pgTAP tests for UD link views (`ve_link`, `ve_link_vlink`, `ve_link_pipelink`).
- CI/dbmodel: PostGIS matrix, Docker/Podman test runner, parallel `pg_prove`, and stricter SQL folder validation in `sql_runner`.
- libs: `show_warning_box`, configurable DB connection timeout, and message boxes that respect `message_parent` (modal child of admin dialogs).
- Add column `is_twin` and `parent_id` to `rpt_cat_result`
- Add column `vnom` to `man_tank`
- Recreate triggers for `pol` tables

### Changed

- Manage Schemas CM panel: Create/Integrate/Sample/QGIS actions replace the old `admin_cm_create` launcher dialog. schemas grouped under `dbmodel/schemas/main` and `addons`; network updates consolidated into `patch.sql` per version (drop separate `ddl`/`dml`/`ddlview`/`trg` files for new bumps).
- Admin: utils/cibs/audit flows consolidated; schema SQL paths point at `main/`; build logs list SQL files only; progress/time labels on schema builder tasks.
- Hydrometers: rename `ext_rtc_hydrometer` → `ext_hydrometer`, `ext_rtc_hydrometer_data` → `ext_hydrometer_period`; `sum` → `billed_volume`; form/list queries use `v_`/`ve_` views; `ext_cat_hydrometer_category` id type integer.
- SCADA tables: `ext_rtc_scada` / `ext_rtc_scada_x_data` naming aligned across imports, functions, and tests.
- `ws_gw_fct_create_dscenario_from_crm`: joins and `hydrometer_id` references updated for the new hydrometer tables (no `pattern_id`).
- Manage Schemas: cibs adapt/copy pass the selected network schema directly (no `dlg_readsql.cmb_cibs` workaround); info messages use `show_info_box` when opened from the dialog.
- Mapzone type columns (`sector_type`, `drainzone_type`, `omzone_type`, `dwfzone_type`) widened to `varchar(30)` in tests and patches.

### Removed

- Deprecated `ext_cat_hydrometer_category_x_pattern` table and related tests.
- Legacy admin threads: `project_schema_create`, `project_schema_utils_create`, `project_schema_cm_create`, `project_schema_audit_create`, `project_schema_asset_create`, `project_schema_update`.
- Standalone cibs “copy data” button from the main admin UI (copy remains available from Manage Schemas).
- Obsolete dbmodel per-version changelog/SQL trees under old `updates/` layout (superseded by `schemas/main/.../updates`).

### Fixed

- `gw_fct_anl_arc_*` pgTAP tests: drop leftover temp tables between cases.
- UD schema tests and link view definitions after hydrometer / structure refactors.
- WS schema tests after hydrometer catalogue and view renames.
- `om_mincut_hydrometer` FK targets `ext_hydrometer`; mincut hydrometer views rebuilt on `v_hydrometer` / `v_hydrometer_period`.
- Plugin/schema path resolution (`plugin_version`, cibs integration SQL, manifests).

## [4.11.2] - 2026-05-29

### Fixed

- Improve UD checks in getvisit and setvisit
- Update mincut selector config in `config_param_system` (`basic_selector_tab_mincut`): add `typeaheadFilter` so filter in web works.
- Rename columns in `tbl_mincut_manager` tableview: `expl_id` to `exploitation`, `muni_id` to `municipality`.
- Fix `gw_fct_setselectors`: use `selector_municipality` (muni) instead of `selector_sector` to update selector_expl.
- `gw_fct_setmincut`: set `expl_id` from arc and `macroexpl_id` from exploitation on `om_mincut`.
- Fix visit dialog: unify `parameter_id` combo fill logic and refresh it after visit load and on Event tab entry.

## [4.11.1] - 2026-05-27

### Fixed

- Update reference function id for gw_fct_anl_node_topological_consistency.
- `gw_fct_graphanalytics_omunit` function to disable `edit_disable_arc_fkarray` when updating omunits.
- Optimize `gw_trg_array_fk_array_table`: pg_catalog type lookup and global `edit_disable_arc_fkarray` bypass.
- Fix function id references in `sys_function` and `config_function` tables.

## [4.11.0] - 2026-05-26

### Added

- Algorithm to calculate omunits and macroomunits `gw_fct_graphanalytics_omunit`.
- `has_access` column to `node` table.
- `ve_omunit` and `ve_macroomunit` views with edit triggers.
- New function `gw_fct_admin_manage_view_dependencies` to manage view dependencies.

### Removed

- `sector_id` and `muni_id` from `exploitation` table.
- `psector_status` typevalue `4` (EXECUTED).

### Fixed

- `gw_trg_edit_psector` trigger to set obsolete features where psector_x_* state is 0 before setting on service features.
- `gw_fct_graphanalytics_mapzones_v1` check if there are any nodes/arcs in the graphconfig that are not in the operative network (only for connected networks).
- `config_form_fields` `dv_querytext` for `muni_id` in `mincut` form to use correct alias.
- `visit` insert correctly the records on `om_visit_x_*` tables.
- correct signal for rejected visit dialog.
- recreate the triggers for the mapzones when the utility scheme is activated.
- fix visit dialog to show the correct features when the dialog is accepted.
- fix update of omunit and macroomunit geometry type to multipolygon.
- add `work_order`, `forecast_start`, and `forecast_end` columns to `temp_t_mincut` table.
- Improve performance of `gw_fct_getinfofromcoordinates` function.

## [4.10.1] - 2026-05-20

### Fixed

- `config_form_fields` `dv_querytext` for `muni_id` in `mincut` form to use correct alias.
- `visit` insert correctly the records on `om_visit_x_*` tables.
- correct signal for rejected visit dialog.
- recreate the triggers for the mapzones when the utility scheme is activated.
- fix visit dialog to show the correct features when the dialog is accepted.
- fix update of omunit and macroomunit geometry type to multipolygon.
- add `work_order`, `forecast_start`, and `forecast_end` columns to `temp_t_mincut` table.

## [4.10.0] - 2026-05-18

### Added

- stable `gw_id` custom map layer property when adding layers to the TOC so lookup and removal do not rely on the layer display name alone.
- `add_layer_provider` with URI builders (WMS, WFS, OAPIF, XYZ, GeoJSON) for loading non-PostGIS layers from `providerConfig`.
- `gw_fct_getaddlayervalues`: return `providerConfig` from `sys_table` for add-layer value lists.
- Add `basic_search_v2_tab_visit` in config_param_system for web and desktop search

### Changed

- child-layer menu, temporal and snapshot layers, mincut/psector overlap layers, EPA dscenario/netscenario removal, Go2Iber imports, ValueRelation layers in HIDDEN, and backend query layers updated for the new TOC APIs.
- Profile algorithm: now accept mid features (arcs) in addition to nodes.

## [4.9.1] - 2026-05-18

### Fixed

- Fix functions and triggers to use `v_raster_dem` instead of `ext_raster_dem`.
- Fix mincut offline result layer names and styles.
- Align mincut plan address fields in `config_form_fields` (`muni_id`, `streetaxis_id`, `postnumber` on `lyt_plan_address`).
- Update mincut default JSON in `config_param_system` add `forecast_start/end`.
- Set default list sorting for `tbl_mincut_manager` in `config_form_list` (device 5).
- Fix mincut snapping and related signals on mincut buttons.

## [4.9.0] - 2026-05-14

### Added

- New dscenario pattern and pattern value tables (`inp_dscenario_pattern`, `inp_dscenario_pattern_value`).
- New typevalue for dscenario type: CALIBRATION.
- New visibility tables `node_x_sector_visibility`, `node_x_municipality_visibility`, `element_x_sector_visibility`, `element_x_municipality_visibility`.
- New trigger `gw_trg_update_element_mapzones` to update mapzone columns on `element`.
- `has_treatment` column on UD `node`, `connec`, and `gully` tables, related triggers, and `ve_node`, `ve_connec`, and `ve_gully` views.
- `drainzone_outfall` calculation and updates to `dwfzone_outfall` in graph analytics mapzones.
- `v_recalculate_macromapzones` parameter and related macro mapzone logic in `gw_fct_graphanalytics_mapzones`.
- Temporary table and view for element management inside graph analytics.
- Drainzone handling in graph analytics extended so `addfields` / `addparam.drainzone` receive aggregated results where applicable.
- `provider_config` column on `sys_table` plus related catalogue checks.
- View `v_type_street` and updated `config_form_fields` references for street types.
- CSO overflow mapping table for storm overflow workflows.

### Changed

- Config toolbox: SQL input parameters for graph class and exploitation options.
- `sys_style`: improved line symbology for fluid types.
- Municipality assignment for nodes when several municipalities lie nearby (selection logic refined).
- Upstream/downstream analysis: traverse network regardless of `is_operative` on elements.
- `fct_cm_check_progress`: exposes percentage of executed nodes per campaign.
- Network mincut: streamlined SQL queries and address autofill usable from web and desktop.
- Multiple SQL functions: `sector_id` conditions normalized for clearer integrity rules.
- i18n: labels, tooltips, and descriptions (graph tools, exploitation, and general wording).
- Optional dependencies resolved via `tools_os.get_dep` instead of bare imports.

### Fixed

- `inp_dscenario_demand`: move `id` column to first position for stable column ordering.
- Composer: logo image path resolution.
- `gw_fct_graphanalytics_mapzones_v1`: drainzone insert/update; correct `expl_id[]`, `muni_id[]`, `sector_id[]` arrays for mapzones; ignore `sector_id = 0` when aggregating sectors; create `temp_pgr_mapzone_graph` only when running graphanalytics mapzones.
- Graph analytics visibility: WS/UD compatibility for `node_x_sector_visibility`-related flows.
- `gw_fct_getfeatureupsert`: default value handling for filter combo widgets when updating features in Info.
- `gw_fct_cm_setcheckproject`: GeoJSON payload handling for check results.
- `gw_fct_cm_check_data_context`: expanded checks and clearer error texts; QC output limited to rows with `status = 1` and `action <> 3`.
- `gw_fct_pg2epa_check_network`: `sector_id` and `dma_id` behaviour on disconnected networks.
- `gw_fct_pg2epa_export` WS dscenario path: tank parameters updated correctly on inlet links.
- `gw_fct_getsearch`: optional JSON key to target a specific layer in the search call.
- `gw_fct_setelevfromdem`: propagate detailed errors back to the client on failure.
- `om_check_data`: use catalogued `t_tables` instead of ad hoc target tables.
- Asset Manager: insert into `sys_version` uses schema SRID (`SCHEMA_SRID`) for EPSG.
- `gw_fct_getprofilevalues`: cast JSON `descript` through text for stable typing.
- Lot/campaign selectors: `ON CONFLICT` handling for campaign/lot selectors to avoid duplicate key failures.
- `inp_subcatchment`: enforce foreign keys referencing municipality where defined in utils/tablect DDL.
- `temp_anl_arc` / `temp_anl_node`: drop redundant duplicate index DDL where the index already existed.

## [4.8.4] - 2026-05-07

### Fixed

- Improve composer warning handling and correct coverage.
- Fix ve_plan_psector and v_plan_psector references.
- Fix hardcoded logo.png path.
- Improve psector manager performance.
- Fix psector other_prices tab bug with ',' and '.' as decimal separator.
- Fix problem with psector pca calculation.
- Fix dscenario manager to check columns from views instead of tables.

### Changed

- Performance profiling in get_psector method when open existing one.
- References from `ve_plan_psector` to `v_plan_psector` in `sys_table` and `sys_style` tables.

### Removed

- Deprecated code on psector manager to improve performance.
- Hide pump additional tab in dscenario manager.

## [4.8.3] - 2026-05-05

### Fixed

- Fix `config_param_system` update epa_automatic_man2graph_values value

## [4.8.2] - 2026-04-20

### Changed

- Removed dependency on chardet.

## [4.8.1] - 2026-04-07

### Added

- This changelog file
- New indexes on `anl_*` tables.

### Fixed

- `gw_trg_arc_node_values` trigger on ws schemas.
- `gw_fct_graphanalytics_macromapzones` streamline temporary table management.
- `gw_fct_pg2epa_export_inp` add alias for emitter_coeff.
- `gw_fct_graphanalytics_mapzones_v1` function.
- Performance of dscenario views for ws and ud
- `gw_trg_gully_proximity`, `gw_trg_connec_proximity` triggers to use `ve_gully` and `ve_connec` tables instead of `gully` and `connec` tables.
- `gw_fct_getfeatureupsert` function to use `ve_node`, `ve_connec` and `ve_gully` tables instead of `node`, `connec` and `gully` tables.
- Recreated `ve_connec` and `ve_gully` views.
- Improved `inp_family` table and `result_families` function.
- `gw_fct_setfeaturereplaceplan` function.
- `ud_gw_trg_topocontrol_node` trigger.
- `ud_gw_trg_topocontrol_arc` trigger.
- `gw_fct_psector_merge` function.
- `ud_pg2epa` now export undefined nodes connected to not undefined arcs.

### Removed

- Losses dscenario.

## [4.8.0] - 2026-03-17

### Added

- Tab `supplyzone` on mapzone manager.

### Fixed

- Getting style for some layers.
- QGIS crash with toolbox processes.
- QGIS project creation.
- Various CM bug fixes.

### Changed

- Refactor `getlist` and tableviews header with alias management.
- QGIS maximum version to 4.0.

## [4.7.1] - 2026-02-24

### Fixed

- Make some user parameters mandatory (`sys_param_user`).
- Mapzone checks on mapzones.

## [4.7.0] - 2026-01-30

### Added

- New EPA export result families.
- Mapzones checks before execution.
- New checks on `pg2epa` export.
- Load temporal layers when getting profile values.

### Fixed

- Topology fields and various UD/WS analysis routines.
- Graph inundation and profile values retrieval.

### Changed

- Refactor UD topology fields and related views.
- Update psector/mincut logic to use `pgr_linegraph` and new algorithms.

## [4.6.0] - 2025-12-18

### Added

- Update submodules and database logic for new CI and tests.

## [4.5.4] - 2025-11-12

### Fixed

- Multiple triggers and functions related to config control, proximity, connectivity and plan psector logic.
- `config_form_fields` to use the correct `dv_query_text` on `man_type_*` columns.
- Deleting psectors with `to_arc` property.
- Various EPA export and topology control routines (`pg2epa`, `setfeaturereplace`, `setendfeature`, `topocontrol_arc`, etc.).

## [4.5.3] - 2025-10-28

### Fixed

- Translation of `cat_arc.area` for `es_CR`.
- `admin_currency` translation.
- `config_fprocess` to add `rpt_arc_stats` and `rpt_node_stats` entries.
- `pg2epa` network check to use `-2` as `dma_id` for undefined values.

## [4.5.2] - 2025-10-27

### Fixed

- Widget type compatibility and UI checks.
- Psector topology validation and error handling.
- Psector translations, initproject, `config_form_fields` for dma and canvas refresh.

## [4.5.1] - 2025-10-23

### Fixed

- GwPlan application when a psector is current.
- Psignals on psector manager and play/pause button.
- Psector merge, duplicate and topology when duplicated nodes are found.
- Adding connecs into a psector without `arc_id`.
- Several rows on `sys_message` and selector_psector clarity.
- Log order on `audit_check_data`.

### Removed

- Legacy `chk_enable_all` behavior.
- Deleting from `selector_psector` when psector is set to inactive.

## [4.5.0] - 2025-10-20

### Added

- New CM toolbar for campaigns, lots, organizations, teams and users with role-based permissions.
- New AM toolbar for priority calculation, breakage analysis and result management.
- New translation logic and i18n overhaul.
- Psector mode toggle in status bar with context menu.
- Go2IBER integration (DAT/RPT support).
- Import EPANET/SWMM with save-to-psector.
- New selection-by-expression tools and unified selection logic.
- New elements managers (`ve_genelem`, `ve_frelem`) and non-visual managers enhancements.
- Markdown generator for documentation.
- Hidden form logic for feature creation.
- PgRouting version compatibility check on project load.
- GitHub workflow templates and flake8 CI for Python compatibility checks.

### Fixed

- Project creation for `es_CR` and other locales with malformed JSON.
- Psector toggling and table relation refresh.
- Mincut conflicts deletion and result selector updates.
- EPANET import (time options, diameters, catalogs).
- SWMM import (flow regulators, trigger enabling).
- Selection tools snapping precision and map/table interaction.
- macOS dialogs that blocked the main QGIS window.
- Feature replace catalogs and arc snapping in psector mode.
- Info docker double-click and cross-section image display.
- Signal/thread handling for psector, CM and selection tools.

### Changed

- Massive refactor of `v_edit_*` views to `ve_*` prefix.
- Refactor of setfields logic to use database-side feature creation.
- Refactor of docker references and psector UI buttons.
- Consolidation of psector loading and signal management.
- Performance optimizations on selectors, table refresh and map rendering.
- SQL performance improvements for i18n, CM and EPA imports.
- Form change detection and caching improvements.
- Large-scale flake8 and typing standardization.

[unreleased]: https://github.com/giswater/plugin/compare/v4.19.0...main
[4.19.0]: https://github.com/giswater/plugin/compare/v4.18.0...v4.19.0
[4.18.0]: https://github.com/giswater/plugin/compare/v4.17.8...v4.18.0
[4.17.8]: https://github.com/giswater/plugin/compare/v4.17.7...v4.17.8
[4.17.7]: https://github.com/giswater/plugin/compare/v4.17.6...v4.17.7
[4.17.6]: https://github.com/giswater/plugin/compare/v4.17.5...v4.17.6
[4.17.5]: https://github.com/giswater/plugin/compare/v4.17.4...v4.17.5
[4.17.4]: https://github.com/giswater/plugin/compare/v4.17.3...v4.17.4
[4.17.3]: https://github.com/giswater/plugin/compare/v4.17.2...v4.17.3
[4.17.2]: https://github.com/giswater/plugin/compare/v4.17.1...v4.17.2
[4.17.1]: https://github.com/giswater/plugin/compare/v4.17.0...v4.17.1
[4.17.0]: https://github.com/giswater/plugin/compare/v4.16.1...v4.17.0
[4.16.1]: https://github.com/giswater/plugin/compare/v4.16.0...v4.16.1
[4.16.0]: https://github.com/giswater/plugin/compare/v4.15.4...v4.16.0
[4.15.4]: https://github.com/giswater/plugin/compare/v4.15.3...v4.15.4
[4.15.3]: https://github.com/giswater/plugin/compare/v4.15.2...v4.15.3
[4.15.2]: https://github.com/giswater/plugin/compare/v4.15.1...v4.15.2
[4.15.1]: https://github.com/giswater/plugin/compare/v4.15.0...v4.15.1
[4.15.0]: https://github.com/giswater/plugin/compare/v4.14.5...v4.15.0
[4.14.5]: https://github.com/giswater/plugin/compare/v4.14.4...v4.14.5
[4.14.4]: https://github.com/giswater/plugin/compare/v4.14.3...v4.14.4
[4.14.3]: https://github.com/giswater/plugin/compare/v4.14.2...v4.14.3
[4.14.2]: https://github.com/giswater/plugin/compare/v4.14.1...v4.14.2
[4.14.1]: https://github.com/giswater/plugin/compare/v4.14.0...v4.14.1
[4.14.0]: https://github.com/giswater/plugin/compare/v4.13.1...v4.14.0
[4.13.1]: https://github.com/giswater/plugin/compare/v4.13.0...v4.13.1
[4.13.0]: https://github.com/giswater/plugin/compare/v4.12.0...v4.13.0
[4.12.0]: https://github.com/giswater/plugin/compare/v4.11.2...v4.12.0
[4.11.2]: https://github.com/giswater/plugin/compare/v4.11.1...v4.11.2
[4.11.1]: https://github.com/giswater/plugin/compare/v4.11.0...v4.11.1
[4.11.0]: https://github.com/giswater/plugin/compare/v4.10.1...v4.11.0
[4.10.1]: https://github.com/giswater/plugin/compare/v4.10.0...v4.10.1
[4.10.0]: https://github.com/giswater/plugin/compare/v4.9.1...v4.10.0
[4.9.1]: https://github.com/giswater/plugin/compare/v4.9.0...v4.9.1
[4.9.0]: https://github.com/giswater/plugin/compare/v4.8.4...v4.9.0
[4.8.4]: https://github.com/giswater/plugin/compare/v4.8.3...v4.8.4
[4.8.3]: https://github.com/giswater/plugin/compare/v4.8.2...v4.8.3
[4.8.2]: https://github.com/giswater/plugin/compare/v4.8.1...v4.8.2
[4.8.1]: https://github.com/giswater/plugin/compare/v4.8.0...v4.8.1
[4.8.0]: https://github.com/giswater/plugin/compare/v4.7.1...v4.8.0
[4.7.1]: https://github.com/giswater/plugin/compare/v4.7.0...v4.7.1
[4.7.0]: https://github.com/giswater/plugin/compare/v4.6.0...v4.7.0
[4.6.0]: https://github.com/giswater/plugin/compare/v4.5.4...v4.6.0
[4.5.4]: https://github.com/giswater/plugin/compare/v4.5.3...v4.5.4
[4.5.3]: https://github.com/giswater/plugin/compare/v4.5.2...v4.5.3
[4.5.2]: https://github.com/giswater/plugin/compare/v4.5.1...v4.5.2
[4.5.1]: https://github.com/giswater/plugin/compare/v4.5.0...v4.5.1
[4.5.0]: https://github.com/giswater/plugin/releases/tag/v4.5.0
