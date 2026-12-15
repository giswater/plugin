"""
This file is part of Giswater
The program is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version.
"""
# -*- coding: utf-8 -*-
import json

# UTF-8 bytes, not characters. ñ is 2 bytes and must count as 2.
ACTIVITY_BODY_CAP = 2048
# Failures are rare. The error row keeps the scalars the call sent.
ERROR_BODY_CAP = 8192
_PARAM_TEXT_CAP = 200
_PARAM_LIST_CAP = 20

_KEEP_KEYS = (
    'action', 'action_mode', 'mincutId', 'nodeId', 'mapzoneId', 'configZone',
    'nodeParent', 'psectorId', 'psector_id', 'dscenario_id',
)
_KEEP_KEY_SET = set(_KEEP_KEYS)
_DROP_KEYS = set(('config', 'preview', 'fields', 'the_geom'))
_EMPTY = (None, '', [])


def cap_utf8(text, limit=ACTIVITY_BODY_CAP):
    """Cut *text* so its UTF-8 encoding is at most *limit* bytes."""
    if text is None:
        return ''
    if not isinstance(text, str):
        text = str(text)
    raw = text.encode('utf-8')
    if len(raw) <= limit:
        return text
    return raw[:limit].decode('utf-8', errors='ignore')


def shape_activity_body(raw):
    """Ids stored in audit.activity, and the same ids inside audit.error.body.

    Keeps the tool ids these calls actually send, plus client.cur_user and
    client.version. feature.id is stored as id. Drops config, preview, fields
    and the_geom. Never sends unparseable source text to jsonb. Call parameters
    are not kept here; extract_call_parameters does that for the error row.
    """
    text, parsed, n_bytes = _decode_body(raw)
    if parsed is None:
        return {'unparseable': True, 'bytes': n_bytes if text is not None else 0}

    shaped = _pick(parsed)
    over = n_bytes > ACTIVITY_BODY_CAP or _json_bytes(shaped) > ACTIVITY_BODY_CAP
    if not over:
        return shaped

    shaped['truncated'] = True
    shaped['bytes'] = n_bytes
    if _json_bytes(shaped) <= ACTIVITY_BODY_CAP:
        return _ordered_truncated(shaped)

    reduced = {'truncated': True, 'bytes': n_bytes}
    action = shaped.get('action')
    if action is not None:
        reduced['action'] = action
    if _json_bytes(reduced) <= ACTIVITY_BODY_CAP:
        return reduced
    return {'truncated': True, 'bytes': n_bytes}


def extract_call_parameters(raw):
    """Scalars sent on the call, taken before the caller rewrites the dict.

    Reads data.parameters when that object exists, otherwise the scalar keys
    on data, otherwise a flat payload. Null and empty values go to nulls and
    are not repeated in parameters. config, preview, fields and the_geom are
    dropped. A key that was not sent does not appear in either bag.
    """
    _text, parsed, _n_bytes = _decode_body(raw)
    if not isinstance(parsed, dict):
        return None
    bag = _parameter_bag(parsed)
    if not isinstance(bag, dict):
        return None

    kept = {}
    nulls = []
    for key, value in bag.items():
        if key in _DROP_KEYS:
            continue
        if value in _EMPTY:
            nulls.append(key)
            continue
        stored = _scalar_parameter(value)
        if stored is not None:
            kept[key] = stored

    extracted = {}
    if kept:
        extracted['parameters'] = kept
    if nulls:
        extracted['nulls'] = nulls
    return extracted or None


def attach_call_parameters(stamped, extracted):
    """Put the call bag on an error body. Activity rows do not use this."""
    if not extracted or not isinstance(stamped, dict):
        return stamped
    merged = dict(stamped)
    if extracted.get('parameters'):
        merged['parameters'] = extracted['parameters']
    if extracted.get('nulls'):
        merged['nulls'] = extracted['nulls']
    if _json_bytes(merged) <= ERROR_BODY_CAP:
        return merged

    merged.pop('parameters', None)
    merged['truncated'] = True
    if isinstance(stamped, dict) and stamped.get('bytes') is not None:
        merged['bytes'] = stamped.get('bytes')
    if _json_bytes(merged) <= ERROR_BODY_CAP:
        return merged
    return stamped


def stamp_context(shaped, session, version=None, place=None):
    """Add the path key, the plugin version and the tool the user had open.

    Session, version and place stay even when the id bag is over the cap.
    """
    stamped = {}
    if session:
        stamped['session'] = session
    if version:
        stamped['version'] = version
    if place:
        stamped['place'] = place
    if isinstance(shaped, dict):
        if shaped.get('client'):
            stamped['client'] = shaped['client']
        if 'id' in shaped:
            stamped['id'] = shaped['id']
        for key in _KEEP_KEYS:
            if key in shaped:
                stamped[key] = shaped[key]
        if shaped.get('unparseable'):
            stamped['unparseable'] = True
            stamped['bytes'] = shaped.get('bytes', 0)
        elif shaped.get('truncated'):
            stamped['truncated'] = True
            stamped['bytes'] = shaped.get('bytes')
    if _json_bytes(stamped) <= ACTIVITY_BODY_CAP:
        return stamped

    reduced = {}
    for key in ('session', 'version', 'place'):
        if key in stamped:
            reduced[key] = stamped[key]
    reduced['truncated'] = True
    if isinstance(shaped, dict) and shaped.get('bytes') is not None:
        reduced['bytes'] = shaped.get('bytes')
    return reduced


def _decode_body(raw):
    if raw is None:
        return None, {}, 2
    if isinstance(raw, dict):
        try:
            text = json.dumps(raw, ensure_ascii=False, default=str)
        except (TypeError, ValueError):
            text = ''
        return text, raw, len(text.encode('utf-8'))
    if not isinstance(raw, str):
        raw = str(raw)
    text = raw.strip()
    if text.startswith('$$') and text.endswith('$$') and len(text) >= 4:
        text = text[2:-2]
    n_bytes = len(text.encode('utf-8'))
    try:
        parsed = json.loads(text)
    except (TypeError, ValueError):
        return text, None, n_bytes
    if not isinstance(parsed, dict):
        return text, {'_value': parsed}, n_bytes
    return text, parsed, n_bytes


def _parameter_bag(data):
    data_node = data.get('data')
    if isinstance(data_node, dict):
        params = data_node.get('parameters')
        if isinstance(params, dict):
            return params
        return data_node
    if any(key in data for key in ('client', 'form', 'feature', 'data')):
        return None
    return data


def _scalar_parameter(value):
    if isinstance(value, bool) or isinstance(value, (int, float)) or isinstance(value, str):
        if isinstance(value, str):
            return cap_utf8(value, _PARAM_TEXT_CAP)
        return value
    if isinstance(value, list) and len(value) <= _PARAM_LIST_CAP:
        stored = []
        for item in value:
            if isinstance(item, bool) or isinstance(item, (int, float)):
                stored.append(item)
            elif isinstance(item, str):
                stored.append(cap_utf8(item, _PARAM_TEXT_CAP))
            else:
                return None
        return stored
    return None


def _pick(data):
    found = {}
    _walk(data, found)
    shaped = {}
    client = {}
    cur_user = _client_field(data, 'cur_user')
    version = _client_field(data, 'version')
    if cur_user not in _EMPTY:
        client['cur_user'] = cur_user
    if version not in _EMPTY:
        client['version'] = version
    if client:
        shaped['client'] = client
    feature_id = _feature_id(data)
    if feature_id not in _EMPTY:
        shaped['id'] = feature_id
    for key in _KEEP_KEYS:
        if key in found:
            shaped[key] = found[key]
    return shaped


def _walk(node, found):
    if isinstance(node, dict):
        for key, value in node.items():
            if key in _DROP_KEYS:
                continue
            if key in _KEEP_KEY_SET and key not in found:
                found[key] = value
                continue
            _walk(value, found)
    elif isinstance(node, list):
        for item in node:
            _walk(item, found)


def _client_field(node, field):
    if isinstance(node, dict):
        client = node.get('client')
        if isinstance(client, dict) and client.get(field) not in _EMPTY:
            return client.get(field)
        for key, value in node.items():
            if key in _DROP_KEYS:
                continue
            found = _client_field(value, field)
            if found not in _EMPTY:
                return found
    elif isinstance(node, list):
        for item in node:
            found = _client_field(item, field)
            if found not in _EMPTY:
                return found
    return None


def _feature_id(node):
    """Only feature.id. A bare id elsewhere in the payload is a different thing."""
    if isinstance(node, dict):
        feature = node.get('feature')
        if isinstance(feature, dict) and feature.get('id') not in _EMPTY:
            return feature.get('id')
        for key, value in node.items():
            if key in _DROP_KEYS:
                continue
            found = _feature_id(value)
            if found not in _EMPTY:
                return found
    elif isinstance(node, list):
        for item in node:
            found = _feature_id(item)
            if found not in _EMPTY:
                return found
    return None


def _json_bytes(payload):
    return len(json.dumps(payload, ensure_ascii=False, default=str).encode('utf-8'))


def _ordered_truncated(shaped):
    ordered = {'truncated': True, 'bytes': shaped.get('bytes')}
    if 'client' in shaped:
        ordered['client'] = shaped['client']
    if 'id' in shaped:
        ordered['id'] = shaped['id']
    for key in _KEEP_KEYS:
        if key in shaped:
            ordered[key] = shaped[key]
    return ordered
