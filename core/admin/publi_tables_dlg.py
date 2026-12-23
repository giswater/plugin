"""
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
"""
# -*- coding: utf-8 -*-
from functools import partial

from qgis.PyQt.QtCore import Qt
from qgis.PyQt.QtWidgets import QHeaderView, QTreeWidgetItem

from ..ui.ui_manager import GwAdminPubliTablesUi
from ..utils import tools_gw
from ...libs import tools_db, tools_qt


_GROUP_ORDER = ("parent", "child", "epa", "mapzone", "catalog", "doc", "result", "other")


def fill_unlisted_relations(source_schema):
    """List every table of a schema the network seed does not know.

    The installed gw_fct_publi_seed_config only inserts ve_*/catalog/mapzone rows.
    am, audit, utils and cm match none of those, so the picker would be empty.
    """
    sql = tools_db._get_sql(
        """
        INSERT INTO publi.config_publi_table (
            source_schema, source_relation, target_name, object_type, pk_columns, rls_mode, orderby
        )
        SELECT %s, c.relname, %s || '_' || c.relname, 'other', pk.cols,
            CASE
                WHEN cols.names @> ARRAY['expl_id'] THEN 'expl'
                WHEN cols.names @> ARRAY['sector_id'] THEN 'sector'
                ELSE 'none'
            END,
            100
        FROM pg_class c
        JOIN LATERAL (
            SELECT COALESCE(array_agg(a.attname::text ORDER BY a.attnum), ARRAY[]::text[]) AS names
            FROM pg_attribute a
            WHERE a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
        ) cols ON true
        JOIN LATERAL (
            SELECT COALESCE(
                (
                    SELECT array_agg(a.attname::text ORDER BY array_position(i.indkey, a.attnum))
                    FROM pg_index i
                    JOIN pg_attribute a ON a.attrelid = i.indrelid AND a.attnum = ANY (i.indkey)
                    WHERE i.indrelid = c.oid AND i.indisprimary
                ),
                CASE WHEN cols.names @> ARRAY['id'] THEN ARRAY['id']::text[] END
            ) AS cols
        ) pk ON pk.cols IS NOT NULL AND cardinality(pk.cols) > 0 AND pk.cols <@ cols.names
        WHERE c.relnamespace = to_regnamespace(%s)
        AND c.relkind IN ('r', 'v', 'm', 'p')
        AND c.relpersistence = 'p'
        AND left(c.relname, 1) <> '_'
        AND left(c.relname, 5) <> 'temp_'
        AND NOT EXISTS (
            SELECT 1 FROM publi.config_publi_table t
            WHERE t.source_schema = %s AND t.source_relation = c.relname
        )
        ON CONFLICT (target_name) DO NOTHING
        """,
        params=(source_schema, source_schema, source_schema, source_schema),
    )
    tools_db.execute_sql(sql, commit=True)


def _as_bool(value):
    if isinstance(value, str):
        return value.lower() in ("t", "true", "1")
    return bool(value)


def _group_labels():
    msg = "Parents"
    parent = tools_qt.tr(msg)
    msg = "Children"
    child = tools_qt.tr(msg)
    msg = "EPA"
    epa = tools_qt.tr(msg)
    msg = "Mapzones"
    mapzone = tools_qt.tr(msg)
    msg = "Catalogs"
    catalog = tools_qt.tr(msg)
    msg = "Documents"
    doc = tools_qt.tr(msg)
    msg = "Results"
    result = tools_qt.tr(msg)
    msg = "Other"
    other = tools_qt.tr(msg)
    return {
        "parent": parent,
        "child": child,
        "epa": epa,
        "mapzone": mapzone,
        "catalog": catalog,
        "doc": doc,
        "result": result,
        "other": other,
    }


class GwPubliTablesDialog:
    """Checklist of publi.config_publi_table rows for one source schema."""

    def __init__(self, source_schema, rows):
        self.source_schema = source_schema
        self.dlg = GwAdminPubliTablesUi(self)
        self._block = False
        self._labels = _group_labels()
        self._setup()
        self._fill(rows)

    def open(self, parent=None):
        title = "Publish tables of {0}"
        # Admin connection is already open. The project connection may be down, and
        # open_dialog would then refuse to show anything.
        tools_gw.open_dialog(
            self.dlg,
            dlg_name="admin_publi_tables",
            title=title,
            title_params=(self.source_schema,),
            skip_db_check=True,
        )
        if parent is not None:
            flags = (
                Qt.WindowType.Dialog
                | Qt.WindowType.WindowTitleHint
                | Qt.WindowType.WindowSystemMenuHint
                | Qt.WindowType.WindowCloseButtonHint
            )
            self.dlg.setParent(parent, flags)
            self.dlg.setWindowModality(Qt.WindowModality.WindowModal)
        self.dlg.show()
        self.dlg.raise_()
        self.dlg.activateWindow()

    def checked(self):
        """Return (config ids, target names) for checked rows."""
        ids = []
        names = []
        tree = self.dlg.tree_tables
        for i in range(tree.topLevelItemCount()):
            group = tree.topLevelItem(i)
            for c in range(group.childCount()):
                child = group.child(c)
                if child.checkState(0) != Qt.CheckState.Checked:
                    continue
                ids.append(int(child.data(0, Qt.ItemDataRole.UserRole)))
                names.append(child.text(1))
        return ids, names

    def _setup(self):
        msg = "Checked tables of {0} are published into publi. The list opens with the current selection."
        self.dlg.lbl_info.setText(tools_qt.tr(msg, list_params=(self.source_schema,)))
        msg = "Source"
        source = tools_qt.tr(msg)
        msg = "Name in publi"
        published = tools_qt.tr(msg)
        self.dlg.tree_tables.setHeaderLabels([source, published])
        header = self.dlg.tree_tables.header()
        header.setSectionResizeMode(0, QHeaderView.ResizeMode.ResizeToContents)
        header.setStretchLastSection(True)
        msg = "Publish"
        self.dlg.btn_accept.setText(tools_qt.tr(msg))
        self.dlg.btn_accept.clicked.connect(self.dlg.accept)
        self.dlg.btn_cancel.clicked.connect(self.dlg.reject)
        self.dlg.btn_select_all.clicked.connect(partial(self._set_all, Qt.CheckState.Checked))
        self.dlg.btn_clear_all.clicked.connect(partial(self._set_all, Qt.CheckState.Unchecked))
        self.dlg.tree_tables.itemChanged.connect(self._on_item_changed)

    def _fill(self, rows):
        grouped = {}
        order = []
        for row in rows or []:
            object_type = str(row[1] or "other")
            if object_type not in grouped:
                grouped[object_type] = []
                order.append(object_type)
            grouped[object_type].append(row)
        order.sort(key=lambda name: _GROUP_ORDER.index(name) if name in _GROUP_ORDER else len(_GROUP_ORDER))

        tree = self.dlg.tree_tables
        tree.clear()
        self._block = True
        flags = (
            Qt.ItemFlag.ItemIsEnabled
            | Qt.ItemFlag.ItemIsSelectable
            | Qt.ItemFlag.ItemIsUserCheckable
        )
        for object_type in order:
            group = QTreeWidgetItem([self._labels.get(object_type, object_type), ""])
            group.setFlags(flags)
            tree.addTopLevelItem(group)
            for row in grouped[object_type]:
                source = str(row[2] or row[3] or "")
                target = str(row[3] or "")
                child = QTreeWidgetItem([source, target])
                child.setFlags(flags)
                child.setData(0, Qt.ItemDataRole.UserRole, int(row[0]))
                child.setCheckState(
                    0,
                    Qt.CheckState.Checked if _as_bool(row[4]) else Qt.CheckState.Unchecked,
                )
                group.addChild(child)
            self._refresh_group(group)
            group.setExpanded(True)
        self._block = False
        self._update_count()

    def _set_all(self, state):
        self._block = True
        tree = self.dlg.tree_tables
        for i in range(tree.topLevelItemCount()):
            group = tree.topLevelItem(i)
            group.setCheckState(0, state)
            for c in range(group.childCount()):
                group.child(c).setCheckState(0, state)
        self._block = False
        self._update_count()

    def _on_item_changed(self, item, _column):
        if self._block:
            return
        self._block = True
        try:
            if item.parent() is None:
                state = item.checkState(0)
                if state == Qt.CheckState.PartiallyChecked:
                    state = Qt.CheckState.Checked
                    item.setCheckState(0, state)
                for i in range(item.childCount()):
                    item.child(i).setCheckState(0, state)
            else:
                self._refresh_group(item.parent())
        finally:
            self._block = False
        self._update_count()

    def _refresh_group(self, group):
        states = [group.child(i).checkState(0) for i in range(group.childCount())]
        if states and all(state == Qt.CheckState.Checked for state in states):
            group.setCheckState(0, Qt.CheckState.Checked)
        elif not states or all(state == Qt.CheckState.Unchecked for state in states):
            group.setCheckState(0, Qt.CheckState.Unchecked)
        else:
            group.setCheckState(0, Qt.CheckState.PartiallyChecked)

    def _update_count(self):
        tree = self.dlg.tree_tables
        total = 0
        checked = 0
        for i in range(tree.topLevelItemCount()):
            group = tree.topLevelItem(i)
            for c in range(group.childCount()):
                total += 1
                if group.child(c).checkState(0) == Qt.CheckState.Checked:
                    checked += 1
        msg = "{0} of {1} tables selected"
        self.dlg.lbl_count.setText(tools_qt.tr(msg, list_params=(checked, total)))
