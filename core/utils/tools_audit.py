"""
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
"""
# -*- coding: utf-8 -*-
import configparser
import json
import os
import threading
import time
import uuid

from ...libs import lib_vars, tools_db, tools_log
from .activity_body import (
    attach_call_parameters, cap_utf8, extract_call_parameters, shape_activity_body, stamp_context,
)

# Allowlist of calls written to audit.activity. Failures of every gw_fct_* go to
# audit.error and do not consult this set. Widen it only in a plugin release.
_ACTIVITY_FUNCTIONS = frozenset((
    'gw_fct_setarcdivide',
    'gw_fct_setarcfusion',
    'gw_fct_setmincut',
    'gw_fct_config_mapzones',
    'gw_fct_graphanalytics_mapzones_advanced',
    'gw_fct_setrepairpsector',
    'gw_fct_psector_duplicate',
    'gw_fct_create_dscenario_empty',
    'gw_fct_manage_dscenario_values',
    'gw_fct_duplicate_dscenario',
))

_PURGE_S = 3600
_tls = threading.local()
_session_id = ''
_place = ''
_version = None
_error_body = None


class _Raw(object):
    """Unshaped payload. Shaped only when the call fails."""

    def __init__(self, value):
        self.value = value


class _Shot(object):
    """Body plus the scalar parameters, captured before the caller rewrites the dict."""

    def __init__(self, body, parameters):
        self.body = body
        self.parameters = parameters


_INSERT_ACTIVITY = (
    "INSERT INTO audit.activity (schema_name, kind, name, status, body) "
    "VALUES (%s, %s, %s, %s, %s::jsonb)"
)
_INSERT_ERROR = (
    "INSERT INTO audit.error (schema_name, function_name, status, message, sqlstate, origin) "
    "VALUES (%s, %s, %s, %s, %s, 'call')"
)
_INSERT_ERROR_BODY = (
    "INSERT INTO audit.error (schema_name, function_name, status, message, sqlstate, origin, body) "
    "VALUES (%s, %s, %s, %s, %s, 'call', %s::jsonb)"
)
_PURGE = "SELECT audit.gw_fct_activity_purge()"
# 4.18.1 adds audit.error.body. Older audit schemas keep the insert that omits it.
_PROBE_BODY = """
SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'audit' AND table_name = 'error' AND column_name = 'body'
)
"""
# has_table_privilege is false for a column-only INSERT grant.
_PROBE = """
SELECT CASE
    WHEN to_regclass('audit.activity') IS NULL THEN false
    WHEN to_regclass('audit.error') IS NULL THEN false
    WHEN has_any_column_privilege('audit.activity', 'INSERT') IS NOT TRUE THEN false
    WHEN has_any_column_privilege('audit.error', 'INSERT') IS NOT TRUE THEN false
    ELSE true
END
"""


class _State(object):
    """UI-thread cache for the audit connection. Workers do not use it."""

    def __init__(self):
        self.conn = None
        self.off = False
        self.probed = False
        self.last_purge = 0.0


def trace(event):
    """Record that the user entered a flow. No-op when the audit addon is absent."""
    if event == 'project':
        _rotate_session()
    _set_place(event)
    body = stamp_context({}, _session(), _plugin_version(), None)
    _write('place', event, '', body, False, force_purge=(event == 'project'))


def reset():
    """Close the UI audit connection and clear session flags."""
    global _session_id, _place, _error_body
    st = getattr(_tls, 'st', None)
    if st is not None and st.conn is not None:
        _drop(st.conn)
    _tls.st = None
    _session_id = ''
    _place = ''
    _error_body = None


def snapshot(function_name, parameters):
    """Payload for the audit row, taken before the caller rewrites it.

    Allowlisted calls are shaped now. Other calls keep the original object and
    are shaped only if the call fails. The scalar parameters are always copied
    here, so a later rewrite cannot drop name, expl or copyFrom from the error.
    """
    try:
        call_parameters = extract_call_parameters(parameters)
        if _bare_name(function_name) not in _ACTIVITY_FUNCTIONS:
            return _Shot(_Raw(parameters), call_parameters)
        return _Shot(shape_activity_body(parameters), call_parameters)
    except Exception:
        return _Shot({'unparseable': True, 'bytes': 0}, None)


def after_call(function_name, body, json_result, last_error, is_thread):
    """One row after a gw_fct_* call. The mincut cursor uses this too; its except does not."""
    try:
        name = _bare_name(function_name)
        failed = _is_failure(json_result)
        accepted = isinstance(json_result, dict) and json_result.get('status') == 'Accepted'
        if not failed and not (accepted and name in _ACTIVITY_FUNCTIONS):
            return
        raw_body, call_parameters = _split_shot(body)
        stamped = stamp_context(_materialize(raw_body), _session(), _plugin_version(), _place or None)
        if failed:
            if call_parameters is None:
                source = raw_body.value if isinstance(raw_body, _Raw) else raw_body
                call_parameters = extract_call_parameters(source)
            stamped = attach_call_parameters(stamped, call_parameters)
            status, message, sqlstate = _error_bits(json_result, last_error)
            _write('error', name, status, stamped, is_thread, message, sqlstate)
            return
        _write('call', name, 'Accepted', stamped, is_thread)
    except Exception as exc:
        _log(exc)


def _state():
    st = getattr(_tls, 'st', None)
    if st is None:
        st = _State()
        _tls.st = st
    return st


def _log(exc):
    if exc is None:
        return
    try:
        detail = cap_utf8(str(exc), 300)
        tools_log.log_info("Activity trace skipped: {0}", msg_params=(detail,))
    except Exception:
        pass


def _schema():
    name = lib_vars.schema_name
    if not name:
        return ''
    return str(name)


def _bare_name(function_name):
    if not isinstance(function_name, str):
        return ''
    return function_name.rsplit('.', 1)[-1]


def _closed(conn):
    return conn is None or getattr(conn, 'closed', 1) != 0


def _drop(conn):
    if conn is None:
        return
    try:
        if tools_db.dao is not None:
            tools_db.dao.delete_aux_con(conn)
            return
    except Exception:
        pass
    try:
        conn.close()
    except Exception:
        pass


def _open():
    """Own autocommit connection. Never the caller's dao or aux_conn."""
    if tools_db.dao is None:
        return None
    try:
        conn = tools_db.dao.get_aux_conn()
    except Exception as exc:
        _log(exc)
        return None
    if conn is None:
        return None
    try:
        conn.autocommit = True
    except Exception as exc:
        _drop(conn)
        _log(exc)
        return None
    return conn


def _exec(conn, sql, params):
    """Run SQL on the audit connection. Does not touch dao.last_error."""
    cur = None
    try:
        cur = conn.cursor()
        if params is None:
            cur.execute(sql)
        else:
            cur.execute(sql, params)
        row = cur.fetchone() if cur.description is not None else None
        return True, row
    except Exception as exc:
        return False, exc
    finally:
        if cur is not None:
            try:
                cur.close()
            except Exception:
                pass


def _probe_conn(conn):
    ok, row = _exec(conn, _PROBE, None)
    if not ok:
        return False, row
    return bool(row and row[0]), None


def _close_cached(st):
    _drop(st.conn)
    st.conn = None


def _maybe_purge(st, force):
    now = time.monotonic()
    if not force and (now - st.last_purge) < _PURGE_S:
        return
    st.last_purge = now
    ok, err = _exec(st.conn, _PURGE, None)
    if not ok:
        _log(err)


def _insert(conn, sql, params):
    """One attempt. A dropped connection loses this row; the next event reconnects."""
    ok, err = _exec(conn, sql, params)
    if not ok:
        _log(err)


def _run_worker(sql, params, body_sql=None, body_params=None):
    conn = _open()
    if conn is None:
        return
    try:
        enabled, err = _probe_conn(conn)
        if enabled:
            sql, params = _choose_sql(conn, sql, params, body_sql, body_params)
            _insert(conn, sql, params)
        else:
            _log(err)
    finally:
        _drop(conn)


def _run_ui(sql, params, force_purge, body_sql=None, body_params=None):
    st = _state()
    if st.off:
        return
    if _closed(st.conn):
        _close_cached(st)
        st.conn = _open()
        if st.conn is None:
            st.off = True
            return
    if not st.probed:
        enabled, err = _probe_conn(st.conn)
        if err is not None and _closed(st.conn):
            _close_cached(st)
            return
        st.probed = True
        if not enabled:
            _log(err)
            st.off = True
            _close_cached(st)
            return
    sql, params = _choose_sql(st.conn, sql, params, body_sql, body_params)
    _maybe_purge(st, force_purge)
    _insert(st.conn, sql, params)


def _run(is_thread, sql, params, force_purge, body_sql=None, body_params=None):
    if tools_db.dao is None:
        return
    # Callers do not always flag worker threads; a UI connection cached per worker thread would leak.
    if is_thread or threading.current_thread() is not threading.main_thread():
        _run_worker(sql, params, body_sql, body_params)
        return
    _run_ui(sql, params, force_purge, body_sql, body_params)


def _choose_sql(conn, sql, params, body_sql, body_params):
    if body_sql is None or not _has_error_body(conn):
        return sql, params
    return body_sql, body_params


def _has_error_body(conn):
    global _error_body
    if _error_body is not None:
        return _error_body
    ok, row = _exec(conn, _PROBE_BODY, None)
    if not ok:
        return False
    _error_body = bool(row and row[0])
    return _error_body


def _message(json_result):
    msg = json_result.get('message')
    if isinstance(msg, dict):
        msg = msg.get('text') or ''
    if not msg:
        msg = json_result.get('NOSQLERR') or json_result.get('SQLERR') or json_result.get('MSGERR') or ''
    if isinstance(msg, dict):
        msg = msg.get('text') or ''
    if msg is None:
        return ''
    return str(msg)


def _error_bits(json_result, last_error):
    status = ''
    message = ''
    sqlstate = ''
    if isinstance(json_result, dict):
        if json_result.get('status') is not None:
            status = str(json_result.get('status'))
        message = _message(json_result)
        sqlstate = str(json_result.get('SQLSTATE') or json_result.get('sqlstate') or '')
    if last_error is not None:
        if not message:
            message = str(last_error)
        pgcode = getattr(last_error, 'pgcode', None)
        if pgcode and not sqlstate:
            sqlstate = str(pgcode)
    if not status:
        status = 'Error'
    return status, cap_utf8(message), cap_utf8(sqlstate, 64)


def _is_failure(json_result):
    """after_call only runs once the call returned, so anything but a dict is a failure."""
    if isinstance(json_result, dict):
        return json_result.get('status', 'Failed') in ('Failed', 'Error')
    return True


def _rotate_session():
    global _session_id
    _session_id = uuid.uuid4().hex


def _session():
    if not _session_id:
        _rotate_session()
    return _session_id


def _set_place(event):
    global _place
    _place = event or ''


def _plugin_version():
    global _version
    if _version is not None:
        return _version
    _version = ''
    try:
        parser = configparser.RawConfigParser()
        path = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'metadata.txt'))
        parser.read(path, encoding='utf-8')
        _version = parser.get('general', 'version', fallback='') or ''
    except Exception:
        _version = ''
    return _version


def _split_shot(body):
    if isinstance(body, _Shot):
        return body.body, body.parameters
    return body, None


def _materialize(body):
    if isinstance(body, _Raw):
        raw = body.value
        if raw is None:
            return {}
        try:
            return shape_activity_body(raw)
        except Exception:
            return {'unparseable': True, 'bytes': 0}
    if isinstance(body, dict):
        return body
    if body is None:
        return {}
    try:
        return shape_activity_body(body)
    except Exception:
        return {'unparseable': True, 'bytes': 0}


def _write(kind, name, status, body, is_thread, message='', sqlstate='', force_purge=False):
    try:
        schema = _schema()
        payload = body if isinstance(body, dict) else {}
        encoded = json.dumps(payload, ensure_ascii=False, default=str)
        if kind == 'error':
            plain = (schema, name or '', status or '', message or '', sqlstate or '')
            _run(is_thread, _INSERT_ERROR, plain, force_purge, _INSERT_ERROR_BODY, plain + (encoded,))
            return
        _run(
            is_thread, _INSERT_ACTIVITY,
            (schema, kind, name or '', status or '', encoded),
            force_purge,
        )
    except Exception as exc:
        _log(exc)
