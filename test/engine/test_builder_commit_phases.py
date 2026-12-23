"""SchemaBuilder commit_phases: checkpoints and cleanup of a failed build."""

from __future__ import annotations

from pathlib import Path

import pytest

from giswater_admin.engine.builder import BuildParams, SchemaBuilder
from giswater_admin.engine.manifest import Manifest, Phase, Profile, Step


class _Conn:
    def __init__(self, fail_on: str = "", fail_drop: bool = False) -> None:
        self.log: list[str] = []
        self.fail_on = fail_on
        self.fail_drop = fail_drop

    def execute(self, sql: str, *, filepath: str | None = None) -> bool:
        self.log.append(sql.strip())
        if self.fail_drop and "DROP SCHEMA" in sql:
            return False
        return not (self.fail_on and self.fail_on in sql)

    def execute_scalar(self, sql: str, *, filepath: str | None = None):
        return ("-- restore session", True)

    def last_error(self) -> str:
        return "boom"

    def commit(self) -> None:
        self.log.append("COMMIT")

    def rollback(self) -> None:
        self.log.append("ROLLBACK")

    def close(self) -> None:
        pass


def _build(tmp_path: Path, conn, *, kind="ws", profile="empty", run_mode="new_project", progress_cb=None, **kwargs):
    files = {
        "base/init.sql": "-- init",
        "updates/4/0/0/patch.sql": "-- patch 400",
        "updates/4/1/0/patch.sql": "-- patch 410",
        "last/last.sql": "-- last",
    }
    for name, sql in files.items():
        path = tmp_path / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(sql, encoding="utf-8")
    manifest = Manifest(
        kind=kind,
        engine_version=1,
        substitutions={},
        phases=(
            Phase(id="load_base", type="sql_dir", steps=(Step(source="base"),)),
            Phase(id="updates", type="version_walk", root="updates", range={"mode": "{{ run_mode }}"}),
            Phase(id="last", type="sql_dir", steps=(Step(source="last"),)),
        ),
        profiles={
            "empty": Profile(name="empty", phases=("load_base", "updates", "last")),
            "update": Profile(name="update", phases=("updates", "last")),
        },
    )
    params = BuildParams(
        schema_name="ws_demo", sql_root=str(tmp_path), plugin_version="4.1.0", profile=profile, run_mode=run_mode
    )
    return SchemaBuilder(conn, manifest, params, progress_cb=progress_cb, **kwargs)


def _dropped(conn: _Conn) -> bool:
    return any("DROP SCHEMA" in sql for sql in conn.log)


def test_commits_after_each_phase_and_version(tmp_path: Path):
    conn = _Conn()
    assert _build(tmp_path, conn, commit_phases=True).run().ok
    steps = [s for s in conn.log if s in ("COMMIT", "-- init", "-- patch 400", "-- patch 410", "-- last")]
    assert steps == [
        "-- init", "COMMIT", "-- patch 400", "COMMIT", "-- patch 410", "COMMIT", "COMMIT", "-- last", "COMMIT",
    ]
    assert not _dropped(conn)


@pytest.mark.parametrize("kwargs", [
    {},
    {"commit_phases": True, "kind": "utils"},
    {"commit_phases": True, "profile": "update", "run_mode": "upgrade"},
])
def test_other_builds_stay_in_one_transaction(tmp_path: Path, kwargs):
    conn = _Conn(fail_on="-- last")
    assert not _build(tmp_path, conn, **kwargs).run().ok
    assert "COMMIT" not in conn.log
    assert not _dropped(conn)


def test_failure_drops_partial_schema_and_restores_session(tmp_path: Path):
    conn = _Conn(fail_on="-- patch 410")
    result = _build(tmp_path, conn, commit_phases=True).run()
    assert result.first_failure().error == "boom"
    after = conn.log[conn.log.index("-- patch 410"):]
    drop = next(i for i, sql in enumerate(after) if 'DROP SCHEMA IF EXISTS "ws_demo" CASCADE' in sql)
    assert "ROLLBACK" in after[:drop]
    assert after.index("-- restore session") > drop
    assert after[-1] == "COMMIT"


def test_failure_in_load_base_never_drops_an_existing_schema(tmp_path: Path):
    conn = _Conn(fail_on="-- init")
    assert not _build(tmp_path, conn, commit_phases=True).run().ok
    assert "ROLLBACK" in conn.log
    assert not _dropped(conn)


def test_failed_cleanup_is_reported(tmp_path: Path):
    conn = _Conn(fail_on="-- last", fail_drop=True)
    result = _build(tmp_path, conn, commit_phases=True).run()
    assert "ws_demo" in result.first_failure().error
    assert "could not be removed" in result.first_failure().error


def test_cancel_drops_partial_schema(tmp_path: Path):
    conn = _Conn()
    builder = _build(tmp_path, conn, commit_phases=True)

    def _cancel(_seen, _total, label, _fx):
        if label == "phase:last":
            builder.params.cancel_token.cancel()

    builder.progress_cb = _cancel
    assert builder.run().cancelled
    assert _dropped(conn)


def test_interrupt_drops_partial_schema(tmp_path: Path):
    def _raise(_seen, _total, label, _fx):
        if label == "phase:last":
            raise KeyboardInterrupt

    conn = _Conn()
    with pytest.raises(KeyboardInterrupt):
        _build(tmp_path, conn, commit_phases=True, progress_cb=_raise).run()
    assert _dropped(conn)
