"""
Schema build orchestrator.

The plugin task wraps a :class:`SchemaBuilder`; the CLI calls it
directly. No Qt, no QGIS, no global state.
"""

from __future__ import annotations

import datetime as _dt
import fnmatch
import logging
import os
from dataclasses import dataclass, field
from typing import Any, Callable, Optional

from . import sql_runner
from .cancel import CancelToken
from .manifest import Manifest, Phase, Step
from .templating import apply_subs, render
from .version_guard import assert_no_downgrade

logger = logging.getLogger(__name__)


ProgressCb = Callable[[int, int, str, Optional[sql_runner.FileExec]], None]

# load_base / load_base_schema: init.sql creates roles and the schema (needs
# CREATE ON DATABASE) and ends with SET ROLE role_system so base DDL is owned
# by role_system. RESET afterwards so updates/load_sample run as the installer
# login — sample binds selector_* / config_param_user to current_user (pgTAP,
# QGIS). Do not SET ROLE role_system on later phases.
_RESET_ROLE_AFTER_PHASES = frozenset({"load_base", "load_base_schema"})

# On a fresh database role_system does not exist yet; init.sql creates it.
# pg_has_role(..., 'role_system', ...) errors if the role is missing — guard first.
_ENSURE_ROLE_SYSTEM_SQL = """
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'role_system')
     AND NOT pg_has_role(current_user, 'role_system', 'member')
     AND (SELECT rolsuper FROM pg_roles WHERE rolname = current_user) IS TRUE THEN
    EXECUTE 'GRANT role_system TO ' || quote_ident(current_user);
  END IF;
END $$;
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'role_system') THEN
    EXECUTE 'SET ROLE role_system';
  END IF;
END $$;
"""

_RESET_ROLE_SQL = "RESET ROLE;"

# Session settings changed by init.sql and the patches. A rollback only undoes them
# back to the last commit, so a failed build with commit_phases restores them itself.
_SAVE_SESSION_SQL = """
SELECT string_agg(format('SELECT set_config(%L, %L, false);', name, current_setting(name)), ' ')
FROM unnest(ARRAY[
  'search_path', 'statement_timeout', 'check_function_bodies', 'client_min_messages'
]) AS name
"""

# Linking a second parent must not replay patches already applied to the satellite.
# Those patches rename or rebuild objects that belong to the parent linked first.
_INTEGRATE_PROFILES = frozenset({
    "integrate",
    "integrate_sample",
    "integrate_ws",
    "integrate_ud",
    "activate",
})

# After RESET ROLE, addon update patches create objects as the installer login,
# so default privileges set by role_system do not apply. Re-grant and reassign.
_ADDON_PRIVILEGES_SQL = """
DO $priv$
DECLARE
  r record;
  sch text := 'SCHEMA_NAME';
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_namespace WHERE nspname = sch) THEN
    RETURN;
  END IF;
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'role_basic') THEN
    EXECUTE format('GRANT USAGE ON SCHEMA %I TO role_basic', sch);
    EXECUTE format('GRANT SELECT ON ALL TABLES IN SCHEMA %I TO role_basic', sch);
    EXECUTE format('GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA %I TO role_basic', sch);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'role_system') THEN
    RETURN;
  END IF;
  -- Tables first so SERIAL/IDENTITY sequences follow the table owner.
  -- PG16 rejects ALTER SEQUENCE OWNER on sequences linked to a table.
  FOR r IN
    SELECT c.relname, c.relkind
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    JOIN pg_roles o ON o.oid = c.relowner
    WHERE n.nspname = sch
      AND c.relkind IN ('r', 'p', 'v', 'm')
      AND o.rolname IS DISTINCT FROM 'role_system'
    ORDER BY CASE c.relkind WHEN 'v' THEN 1 WHEN 'm' THEN 1 ELSE 0 END
  LOOP
    IF r.relkind = 'v' THEN
      EXECUTE format('ALTER VIEW %I.%I OWNER TO role_system', sch, r.relname);
    ELSIF r.relkind = 'm' THEN
      EXECUTE format('ALTER MATERIALIZED VIEW %I.%I OWNER TO role_system', sch, r.relname);
    ELSE
      EXECUTE format('ALTER TABLE %I.%I OWNER TO role_system', sch, r.relname);
    END IF;
  END LOOP;
  FOR r IN
    SELECT c.relname
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    JOIN pg_roles o ON o.oid = c.relowner
    WHERE n.nspname = sch
      AND c.relkind = 'S'
      AND o.rolname IS DISTINCT FROM 'role_system'
      AND NOT EXISTS (
        SELECT 1
        FROM pg_depend d
        WHERE d.classid = 'pg_class'::regclass
          AND d.objid = c.oid
          AND d.deptype IN ('a', 'i')
      )
  LOOP
    EXECUTE format('ALTER SEQUENCE %I.%I OWNER TO role_system', sch, r.relname);
  END LOOP;
  FOR r IN
    SELECT p.oid::regprocedure::text AS sig
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    JOIN pg_roles o ON o.oid = p.proowner
    WHERE n.nspname = sch
      AND o.rolname IS DISTINCT FROM 'role_system'
  LOOP
    EXECUTE format('ALTER FUNCTION %s OWNER TO role_system', r.sig);
  END LOOP;
END
$priv$;
"""


@dataclass
class BuildParams:
    """Runtime inputs. Drives substitutions, version filtering, and dir walks."""

    schema_name: str
    srid: str = "25831"
    locale: str = "en_US"
    profile: str = "empty"
    plugin_version: str = "0.0.0"
    project_version: str = "0.0.0"
    run_mode: str = "new_project"  # new_project | upgrade | upgrade_step
    db_user: str = ""

    sql_root: str = ""
    today: str = ""

    # Linked / parent schemas.
    aux_schema_name: str = ""
    ws_schema: str = ""
    ud_schema: str = ""
    parent_schema: str = ""
    parent_type: str = ""  # "ws" or "ud" (auto-detected by CLI for cm)

    # Per-kind specifics.
    am_target: str = ""
    main_project_version: str = ""
    db_name: str = ""

    # sys_version registration (manifest sql_function payloads).
    creation_profile: str = ""
    copy_source_schema: str = ""
    register_is_new: str = "false"
    infer_parents_from_config: str = "false"
    register_parent_schema: str = ""

    # Cooperative cancel.
    cancel_token: CancelToken = field(default_factory=CancelToken)

    def __post_init__(self) -> None:
        if not self.today:
            object.__setattr__(self, "today", _dt.date.today().strftime("%d-%m-%Y"))
        if not self.main_project_version:
            object.__setattr__(self, "main_project_version", self.plugin_version)

    def as_ctx(self) -> dict[str, Any]:
        return {
            "schema_name": self.schema_name,
            "srid": self.srid,
            "locale": self.locale,
            "project_version": self.project_version,
            "plugin_version": self.plugin_version,
            "main_project_version": self.main_project_version,
            "db_user": self.db_user,
            "db_name": self.db_name,
            "run_mode": self.run_mode,
            "aux_schema_name": self.aux_schema_name,
            "ws_schema": self.ws_schema,
            "ud_schema": self.ud_schema,
            "parent_schema": self.parent_schema,
            "parent_type": self.parent_type,
            "am_target": self.am_target,
            "today": self.today,
            "profile": self.profile,
            "creation_profile": self.creation_profile,
            "copy_source_schema": self.copy_source_schema,
            "register_is_new": self.register_is_new,
            "infer_parents_from_config": self.infer_parents_from_config,
            "register_parent_schema": self.register_parent_schema,
        }

    def integration_parent_schema(self) -> str:
        """WS/UD network schema when running an integrate_* profile."""
        if self.profile == "integrate_ws":
            return (
                self.register_parent_schema
                or self.parent_schema
                or self.ws_schema
                or ""
            ).strip()
        if self.profile == "integrate_ud":
            return (
                self.register_parent_schema
                or self.parent_schema
                or self.ud_schema
                or ""
            ).strip()
        if self.profile == "integrate":
            return (
                self.register_parent_schema
                or self.parent_schema
                or ""
            ).strip()
        return ""

    def base_subs(self) -> dict[str, str]:
        """
        File-content substitutions. Mirrors legacy ``_read_execute_file`` +
        ``_read_execute_cm_file`` behaviour.

        Integrate profiles run parent-network SQL (``integration/*.sql``) where
        ``SCHEMA_NAME`` must be the ws/ud anchor, not the ``utils`` satellite.
        """
        schema_name = self.schema_name
        parent = self.integration_parent_schema()
        if parent:
            schema_name = parent
        return {
            "SCHEMA_NAME": schema_name,
            "SRID_VALUE": str(self.srid),
            "SCHEMA_SRID": str(self.srid),
            "AUX_SCHEMA_NAME": self.aux_schema_name or "",
            "PARENT_SCHEMA": self.parent_schema or "",
            "PARENT_TYPE": self.parent_type or "",
            "BD_NAME": self.db_name or "",
        }


@dataclass
class PhaseResult:
    phase_id: str
    files: list[sql_runner.FileExec] = field(default_factory=list)
    skipped: bool = False
    skipped_reason: str = ""

    @property
    def ok(self) -> bool:
        if self.skipped:
            return True
        return all(f.ok for f in self.files)


@dataclass
class BuildResult:
    profile: str
    phases: list[PhaseResult] = field(default_factory=list)
    cancelled: bool = False

    @property
    def ok(self) -> bool:
        if self.cancelled:
            return False
        return all(p.ok for p in self.phases)

    def first_failure(self) -> sql_runner.FileExec | None:
        for pr in self.phases:
            for fx in pr.files:
                if not fx.ok:
                    return fx
        return None


class SchemaBuilder:
    """Run one manifest profile against a database connection."""

    def __init__(
        self,
        conn: sql_runner.ConnectionLike,
        manifest: Manifest,
        params: BuildParams,
        progress_cb: ProgressCb | None = None,
        commit_each_file: bool = False,
        commit_phases: bool = False,
    ) -> None:
        self.conn = conn
        self.manifest = manifest
        self.params = params
        self.progress_cb: ProgressCb = progress_cb or (lambda *_a, **_k: None)
        self.commit_each_file = commit_each_file
        # A new ws/ud schema in one transaction needs more locks than the default
        # max_locks_per_transaction gives. Commit per phase and per version folder,
        # and drop the partial schema if the build does not finish.
        self.commit_phases = (
            commit_phases
            and manifest.kind in ("ws", "ud")
            and params.run_mode == "new_project"
            and manifest.profile(params.profile)[:1] == ("load_base",)
        )
        self._committed = False
        self._restore_session_sql = ""
        self._ctx = params.as_ctx()
        # Manifest-level substitutions are layered on top of the engine's
        # baseline (SCHEMA_NAME etc.) and rendered with the context.
        rendered_manifest_subs = render(manifest.substitutions, self._ctx) or {}
        self._subs = {**params.base_subs(), **rendered_manifest_subs}

    # ------------------------------------------------------------------ public

    def run(self) -> BuildResult:
        if not self.commit_phases:
            return self._run()
        fetch = getattr(self.conn, "execute_scalar", None)
        if callable(fetch):
            value, ok = fetch(_SAVE_SESSION_SQL)
            self._restore_session_sql = str(value) if ok and value else ""
        try:
            result = self._run()
        except BaseException:  # includes Ctrl+C in the CLI
            self._drop_partial_schema()
            raise
        if not result.ok:
            error = self._drop_partial_schema()
            failure = result.first_failure()
            if error and failure is not None:
                failure.error = f"{failure.error}\n{error}"
        return result

    def _checkpoint(self) -> None:
        """Release the locks held so far."""
        if self.commit_phases:
            self.conn.commit()
            self._committed = True

    def _drop_partial_schema(self) -> str:
        """Undo a failed build. Returns an error message when the schema is left behind."""
        self.conn.rollback()
        # Nothing committed: the rollback was enough. The schema may also be someone
        # else's, because CREATE SCHEMA fails in load_base when the name is taken.
        if not self._committed:
            return ""
        schema = self.params.schema_name
        fx = drop_schema(self.conn, schema, cascade=True)
        if not fx.ok:
            self.conn.rollback()
        if self._restore_session_sql:
            sql_runner.execute_inline(
                self.conn, self._restore_session_sql, label="run:restore_session", commit=True
            )
        if fx.ok:
            return ""
        error = f"Incomplete schema '{schema}' could not be removed, delete it by hand: {fx.error}"
        logger.error(error)
        return error

    def _run(self) -> BuildResult:
        phase_ids = self.manifest.profile(self.params.profile)
        result = BuildResult(profile=self.params.profile)

        try:
            self._keep_applied_updates()
            if self.params.run_mode in ("upgrade", "upgrade_step"):
                err = assert_no_downgrade(
                    self.params.project_version,
                    self.params.plugin_version,
                    label=f"schema '{self.params.schema_name}'",
                )
                if err:
                    result.phases.append(
                        PhaseResult(
                            phase_id="version_guard",
                            files=[
                                sql_runner.FileExec(
                                    path="version_guard",
                                    ok=False,
                                    error=err,
                                )
                            ],
                        )
                    )
                    self.progress_cb(0, 0, "done", None)
                    return result

            plan = self._plan(phase_ids)
            total = sum(item[1] for item in plan)
            seen = 0

            for phase, count in plan:
                if self._is_cancelled():
                    result.cancelled = True
                    break
                self.progress_cb(seen, total, f"phase:{phase.id}", None)
                pr = self._run_phase(phase, seen, total)
                result.phases.append(pr)
                seen += count
                if not pr.ok:
                    break  # stop on first failure
                if not self._is_cancelled():
                    self._checkpoint()

            if self._is_cancelled() and not result.cancelled:
                result.cancelled = True
            if (
                result.ok
                and not result.cancelled
                and self.manifest.kind not in ("ws", "ud")
            ):
                fx = sql_runner.execute_inline(
                    self.conn,
                    apply_subs(_ADDON_PRIVILEGES_SQL, self._subs),
                    label="run:addon_privileges",
                    commit=self.commit_each_file,
                )
                result.phases.append(
                    PhaseResult(phase_id="addon_privileges", files=[fx])
                )
            self.progress_cb(seen, total, "done", None)
            return result
        finally:
            # Shared QGIS connection must not stay SET ROLE role_system.
            sql_runner.execute_inline(
                self.conn,
                _RESET_ROLE_SQL,
                label="run:reset_role",
                commit=self.commit_each_file,
            )

    # ----------------------------------------------------------------- planning

    def plan(self) -> list[tuple[Phase, int]]:
        """Public planning helper used by ``--check``."""
        self._keep_applied_updates()
        return self._plan(self.manifest.profile(self.params.profile))

    def _keep_applied_updates(self) -> None:
        """Integrate an existing satellite from its current version, not from 0.0.0."""
        if self.params.profile not in _INTEGRATE_PROFILES:
            return
        if self.params.run_mode != "new_project":
            return
        fetch = getattr(self.conn, "execute_scalar", None)
        if not callable(fetch):
            return
        schema = (self.params.schema_name or "").replace('"', "").replace(";", "")
        if not schema:
            return
        sql = (
            f'SELECT giswater FROM "{schema}".sys_version '
            "ORDER BY id DESC LIMIT 1"
        )
        value, ok = fetch(sql)
        if not ok or value is None or not str(value).strip():
            return
        version = str(value).strip()
        self.params.run_mode = "upgrade"
        self.params.project_version = version
        self._ctx["run_mode"] = "upgrade"
        self._ctx["project_version"] = version
        logger.info(
            "integrate %s: schema is already %s; applying only newer updates",
            schema,
            version,
        )

    def _plan(self, phase_ids: tuple[str, ...]) -> list[tuple[Phase, int]]:
        plan: list[tuple[Phase, int]] = []
        for pid in phase_ids:
            phase = self.manifest.phase(pid)
            count = self._count_files(phase)
            plan.append((phase, count))
        return plan

    def _count_files(self, phase: Phase) -> int:
        if phase.type == "sql_dir":
            return sum(len(self._files_for_step(s)) for s in phase.steps)
        if phase.type == "version_walk":
            return sum(
                len(self._files_in(os.path.join(folder, sub), recursive=False))
                for _, folders in self._walk_versions(phase)
                for folder in folders
                for sub in (phase.subdirs or ("",))
            )
        if phase.type == "dir_walk":
            recursive = bool(phase.range.get("recursive", False))
            return sum(
                len(self._files_in(folder, recursive=recursive))
                for folder in self._walk_dirs(phase)
            )
        if phase.type == "sql_file":
            return sum(1 for s in phase.steps if self._resolve_file(s))
        if phase.type == "sql_function":
            return 1
        if phase.type == "sql_inline":
            return 1
        return 0

    # ------------------------------------------------------------------- phases

    def _run_phase(self, phase: Phase, seen: int, total: int) -> PhaseResult:
        pr: PhaseResult | None = None
        try:
            if phase.type == "sql_dir":
                pr = self._run_sql_dir(phase, seen, total)
            elif phase.type == "version_walk":
                pr = self._run_version_walk(phase, seen, total)
            elif phase.type == "dir_walk":
                pr = self._run_dir_walk(phase, seen, total)
            elif phase.type == "sql_file":
                pr = self._run_sql_file(phase, seen, total)
            elif phase.type == "sql_function":
                pr = self._run_sql_function(phase, seen, total)
            elif phase.type == "sql_inline":
                pr = self._run_sql_inline(phase, seen, total)
            else:
                raise ValueError(f"Unsupported phase type: {phase.type}")
        finally:
            if (
                pr is not None
                and phase.id in _RESET_ROLE_AFTER_PHASES
                and pr.files
            ):
                reset_fx = sql_runner.execute_inline(
                    self.conn,
                    _RESET_ROLE_SQL,
                    label=f"phase:{phase.id}:reset_role",
                    commit=self.commit_each_file,
                )
                pr.files.append(reset_fx)
        assert pr is not None
        return pr

    def _run_sql_dir(self, phase: Phase, seen: int, total: int) -> PhaseResult:
        pr = PhaseResult(phase_id=phase.id)
        any_file = False
        for step in phase.steps:
            subs = self._step_subs(step)
            files = self._files_for_step(step)
            if files:
                any_file = True
            for path in files:
                if self._is_cancelled():
                    return pr
                seen += 1
                fx = sql_runner.execute_file(self.conn, path, subs, self.commit_each_file)
                pr.files.append(fx)
                self.progress_cb(seen, total, fx.path, fx)
                if not fx.ok:
                    return pr
        if not any_file and phase.optional:
            pr.skipped = True
            pr.skipped_reason = "no files found"
        return pr

    def _run_version_walk(self, phase: Phase, seen: int, total: int) -> PhaseResult:
        pr = PhaseResult(phase_id=phase.id)
        any_file = False
        for _, folders in self._walk_versions(phase):
            for folder in folders:
                for sub in (phase.subdirs or ("",)):
                    target = os.path.join(folder, sub) if sub else folder
                    for path in self._files_in(target, recursive=False):
                        if self._is_cancelled():
                            return pr
                        any_file = True
                        seen += 1
                        fx = sql_runner.execute_file(self.conn, path, self._subs, self.commit_each_file)
                        pr.files.append(fx)
                        self.progress_cb(seen, total, fx.path, fx)
                        if not fx.ok:
                            return pr
            self._checkpoint()
        if not any_file and phase.optional:
            pr.skipped = True
            pr.skipped_reason = "no version folders matched"
        return pr

    def _run_dir_walk(self, phase: Phase, seen: int, total: int) -> PhaseResult:
        pr = PhaseResult(phase_id=phase.id)
        recursive = bool(phase.range.get("recursive", False))
        any_file = False
        for folder in self._walk_dirs(phase):
            for path in self._files_in(folder, recursive=recursive):
                if self._is_cancelled():
                    return pr
                any_file = True
                seen += 1
                fx = sql_runner.execute_file(self.conn, path, self._subs, self.commit_each_file)
                pr.files.append(fx)
                self.progress_cb(seen, total, fx.path, fx)
                if not fx.ok:
                    return pr
        if not any_file and phase.optional:
            pr.skipped = True
            pr.skipped_reason = "no subfolders matched"
        return pr

    def _run_sql_file(self, phase: Phase, seen: int, total: int) -> PhaseResult:
        pr = PhaseResult(phase_id=phase.id)
        for step in phase.steps:
            path = self._resolve_file(step)
            if not path:
                if phase.optional:
                    pr.skipped = True
                    pr.skipped_reason = f"file not found: {step.source}"
                    continue
                pr.files.append(
                    sql_runner.FileExec(
                        path=render(step.source, self._ctx),
                        ok=False,
                        error="file not found",
                    )
                )
                return pr
            if self._is_cancelled():
                return pr
            seen += 1
            subs = self._step_subs(step)
            fx = sql_runner.execute_file(self.conn, path, subs, self.commit_each_file)
            pr.files.append(fx)
            self.progress_cb(seen, total, fx.path, fx)
            if not fx.ok:
                return pr
        return pr

    def _run_sql_function(self, phase: Phase, seen: int, total: int) -> PhaseResult:
        pr = PhaseResult(phase_id=phase.id)
        fn = render(phase.function, self._ctx)
        payload = render(phase.payload, self._ctx)
        fx = sql_runner.execute_function_call(
            self.conn,
            fn,
            payload,
            self.commit_each_file,
        )
        pr.files.append(fx)
        self.progress_cb(seen + 1, total, f"<fn:{fn}>", fx)
        return pr

    def _run_sql_inline(self, phase: Phase, seen: int, total: int) -> PhaseResult:
        pr = PhaseResult(phase_id=phase.id)
        # Inline SQL goes through both the manifest-level {{ var }} renderer
        # and the file-content substitution layer, so authors can use either.
        sql = apply_subs(render(phase.sql, self._ctx), self._subs)
        fx = sql_runner.execute_inline(
            self.conn, sql, label=f"phase:{phase.id}", commit=self.commit_each_file
        )
        pr.files.append(fx)
        self.progress_cb(seen + 1, total, f"<inline:{phase.id}>", fx)
        return pr

    # ---------------------------------------------------------- filesystem util

    def _files_for_step(self, step: Step) -> list[str]:
        locale_files = self._locale_files(step)
        if not step.shared_source:
            return self._exclude_files(locale_files, step)
        by_name: dict[str, str] = {}
        for path in self._files_in(self._path_of(step.shared_source), step.recursive):
            by_name[os.path.basename(path)] = path
        for path in locale_files:
            by_name[os.path.basename(path)] = path
        return self._exclude_files([by_name[name] for name in sorted(by_name)], step)

    @staticmethod
    def _exclude_files(files: list[str], step: Step) -> list[str]:
        if not step.exclude:
            return files
        return [
            path for path in files
            if not any(fnmatch.fnmatch(os.path.basename(path), pat) for pat in step.exclude)
        ]

    def _locale_files(self, step: Step) -> list[str]:
        path = self._path_of(step.source)
        if os.path.exists(path):
            return self._files_in(path, step.recursive)
        fallback = self._fallback_source(step)
        return self._files_in(self._path_of(fallback), step.recursive) if fallback else []

    def _files_in(self, folder: str, recursive: bool) -> list[str]:
        return sql_runner.list_sql_files(folder, recursive=recursive)

    def _path_of(self, source: str) -> str:
        return os.path.join(self.params.sql_root, render(source, self._ctx))

    def _fallback_source(self, step: Step) -> str:
        if (self.params.locale == "no_TR" and "i18n" in step.source) or not step.fallback_source:
            return ""
        if self.params.locale.startswith("es_"):
            parent, sep, _ = step.fallback_source.replace("\\", "/").rpartition("/")
            return f"{parent}{sep}es_ES" if sep else "es_ES"
        return step.fallback_source

    def _resolve_file(self, step: Step) -> str | None:
        for source in (step.source, self._fallback_source(step)):
            if source and os.path.isfile(path := self._path_of(source)):
                return path
        return None

    def _integration_parent_schema(self) -> str:
        """Network schema for integration SQL (ws/ud parent, not the satellite)."""
        parent = self.params.integration_parent_schema()
        if parent:
            return parent
        for key in ("parent_schema", "ws_schema", "ud_schema"):
            value = str(self._ctx.get(key) or "").strip()
            if value:
                return value
        return ""

    def _step_subs(self, step: Step) -> dict[str, str]:
        if not step.schema_override and not step.aux_override:
            return self._subs
        s = dict(self._subs)
        if step.schema_override:
            rendered = render(step.schema_override, self._ctx).strip()
            if not rendered or "{{" in rendered:
                rendered = self._integration_parent_schema()
            if rendered:
                s["SCHEMA_NAME"] = rendered
        if step.aux_override:
            s["AUX_SCHEMA_NAME"] = render(step.aux_override, self._ctx)
        return s

    # ------------------------------------------------------------- walks (dir)

    def _walk_dirs(self, phase: Phase) -> list[str]:
        """Alphabetical folder walk under ``phase.root``, filtered by range."""
        root = os.path.join(self.params.sql_root, render(phase.root or "", self._ctx))
        if not os.path.isdir(root):
            return []
        entries = sorted(
            e
            for e in os.listdir(root)
            if os.path.isdir(os.path.join(root, e)) and not e.startswith(".")
        )
        rng = phase.range or {}
        mode = render(rng.get("mode", self.params.run_mode), self._ctx)
        from_excl = render(rng.get("from_exclusive", ""), self._ctx)
        to_incl = render(rng.get("to_inclusive", ""), self._ctx)
        out: list[str] = []
        for e in entries:
            full = os.path.join(root, e)
            if mode == "upgrade":
                if from_excl and not (e > from_excl):
                    continue
                if to_incl and not (e <= to_incl):
                    continue
            elif mode in ("new_project", "all"):
                if to_incl and not (e <= to_incl):
                    continue
            else:
                raise ValueError(f"Unsupported dir_walk range.mode: {mode}")
            out.append(full)
        return out

    # --------------------------------------------------------- walks (version)

    def _walk_versions(
        self, phase: Phase
    ) -> list[tuple[tuple[int, int, int], list[str]]]:
        """Walk semver ``M/m/p`` folders under one root or several.

        With single ``root``: returns each present version with a one-element
        list. With ``roots: [a, b, ...]``: returns per-version the list of
        patch paths from each declared root that contains that version, in
        declaration order. Versions missing from a given root are silently
        skipped for that root (still included if at least one root has them).
        Resulting list is sorted ascending by semver.
        """
        if phase.roots:
            roots = [render(r, self._ctx) for r in phase.roots]
        else:
            roots = [render(phase.root or "updates", self._ctx)]

        # version -> list of patch_path indexed by root order (None if absent)
        versions: dict[tuple[int, int, int], list[str | None]] = {}
        for ri, rrel in enumerate(roots):
            rabs = os.path.join(self.params.sql_root, rrel)
            if not os.path.isdir(rabs):
                continue
            for entry in os.listdir(rabs):
                major_path = os.path.join(rabs, entry)
                if not (entry.isdigit() and os.path.isdir(major_path)):
                    continue
                for entry2 in os.listdir(major_path):
                    minor_path = os.path.join(major_path, entry2)
                    if not (entry2.isdigit() and os.path.isdir(minor_path)):
                        continue
                    for entry3 in os.listdir(minor_path):
                        patch_path = os.path.join(minor_path, entry3)
                        if not (entry3.isdigit() and os.path.isdir(patch_path)):
                            continue
                        key = (int(entry), int(entry2), int(entry3))
                        if key not in versions:
                            versions[key] = [None] * len(roots)
                        versions[key][ri] = patch_path

        plugin_v = _parse_version(self.params.plugin_version)
        project_v = _parse_version(self.params.project_version)
        mode = render(phase.range.get("mode", self.params.run_mode), self._ctx)

        out: list[tuple[tuple[int, int, int], list[str]]] = []
        for v in sorted(versions.keys()):
            if mode == "new_project":
                if not (v <= plugin_v):
                    continue
            elif mode == "upgrade":
                if not (project_v < v <= plugin_v):
                    continue
            elif mode == "upgrade_step":
                if v != plugin_v or not (project_v < v):
                    continue
            elif mode == "all":
                pass
            else:
                raise ValueError(f"Unsupported version_walk range.mode: {mode}")
            paths = [p for p in versions[v] if p is not None]
            out.append((v, paths))
        return out

    # ----------------------------------------------------------- cancel helper

    def _is_cancelled(self) -> bool:
        return bool(self.params.cancel_token.cancelled)


def _parse_version(s: str) -> tuple[int, int, int]:
    parts = (s or "0.0.0").split(".")
    nums: list[int] = []
    for p in parts[:3]:
        try:
            nums.append(int(p))
        except ValueError:
            nums.append(0)
    while len(nums) < 3:
        nums.append(0)
    return nums[0], nums[1], nums[2]


def _sql_literal(value: str) -> str:
    return "'" + value.replace("'", "''") + "'"


def _drop_pre_sql(schema: str) -> str:
    """Remember project_type and unlink cmms rows before the drop.

    A ws/ud drop unlinks that parent. A cmms drop unlinks every parent listed
    in cmms.sys_version, so parent views are gone before the schema goes.
    The DO block swallows unlink errors so a missing function cannot abort
    the drop transaction.
    """
    literal = _sql_literal(schema)
    return f"""
DO $gw_drop_pre$
DECLARE
  v_schema text := {literal};
  v_kind text;
  v_parent text;
  v_parents jsonb;
BEGIN
  CREATE TEMP TABLE IF NOT EXISTS gw_drop_kind (kind text);
  TRUNCATE gw_drop_kind;

  IF to_regclass(format('%I.sys_version', v_schema)) IS NOT NULL THEN
    EXECUTE format(
      'SELECT lower(project_type) FROM %I.sys_version ORDER BY id DESC LIMIT 1',
      v_schema
    ) INTO v_kind;
  END IF;
  INSERT INTO gw_drop_kind VALUES (v_kind);

  IF v_kind IN ('ws', 'ud')
     AND to_regprocedure('cmms.gw_fct_cmms_unlink_parent(text)') IS NOT NULL THEN
    BEGIN
      PERFORM cmms.gw_fct_cmms_unlink_parent(v_schema);
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'cmms.gw_fct_cmms_unlink_parent(%) failed: %', v_schema, SQLERRM;
    END;
  ELSIF v_kind = 'cmms'
     AND to_regprocedure('cmms.gw_fct_cmms_unlink_parent(text)') IS NOT NULL THEN
    BEGIN
      SELECT COALESCE(addparam -> 'parent_schemas', '[]'::jsonb)
      INTO v_parents
      FROM cmms.sys_version
      ORDER BY id DESC
      LIMIT 1;

      FOR v_parent IN
        SELECT jsonb_array_elements_text(COALESCE(v_parents, '[]'::jsonb))
      LOOP
        PERFORM cmms.gw_fct_cmms_unlink_parent(v_parent);
      END LOOP;
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'cmms.gw_fct_cmms_unlink_parent failed: %', SQLERRM;
    END;
  END IF;
END
$gw_drop_pre$;
"""


def _drop_post_sql() -> str:
    """Strip satellites.<kind> from parents after a satellite schema is gone.

    Calls the parent register function when it understands removeSatellite.
    Older functions get one new sys_version row with the key removed.
    """
    return """
DO $gw_drop_post$
DECLARE
  v_kind text;
  v_parent text;
  v_has boolean;
  v_fn regprocedure;
  v_supports boolean;
BEGIN
  IF to_regclass('pg_temp.gw_drop_kind') IS NULL THEN
    RETURN;
  END IF;
  SELECT kind INTO v_kind FROM gw_drop_kind LIMIT 1;
  IF v_kind IS NULL OR v_kind IN ('ws', 'ud') THEN
    RETURN;
  END IF;

  FOR v_parent IN
    SELECT n.nspname
    FROM pg_namespace n
    JOIN pg_class c ON c.relnamespace = n.oid
    WHERE c.relname = 'sys_version'
      AND c.relkind = 'r'
      AND n.nspname <> 'information_schema'
      AND n.nspname NOT LIKE 'pg_%'
  LOOP
    BEGIN
      EXECUTE format(
        'SELECT COALESCE((addparam -> ''satellites'') ? %L, false) '
        'FROM %I.sys_version ORDER BY id DESC LIMIT 1',
        v_kind, v_parent
      ) INTO v_has;
      IF NOT COALESCE(v_has, false) THEN
        CONTINUE;
      END IF;

      v_fn := to_regprocedure(format('%I.gw_fct_admin_sys_version_register(json)', v_parent));
      v_supports := false;
      IF v_fn IS NOT NULL THEN
        SELECT strpos(prosrc, 'removeSatellite') > 0 INTO v_supports
        FROM pg_proc WHERE oid = v_fn;
      END IF;

      IF v_supports THEN
        EXECUTE format(
          'SELECT %I.gw_fct_admin_sys_version_register(%L::json)',
          v_parent,
          json_build_object('data', json_build_object('removeSatellite', v_kind))::text
        );
      ELSE
        EXECUTE format(
          'INSERT INTO %1$I.sys_version '
          '(giswater, project_type, postgres, postgis, language, epsg, addparam) '
          'SELECT giswater, project_type, version(), postgis_version(), language, epsg, '
          'jsonb_set(COALESCE(addparam, ''{}''::jsonb), ''{satellites}'', '
          'COALESCE(addparam -> ''satellites'', ''{}''::jsonb) - %2$L, true) '
          'FROM %1$I.sys_version ORDER BY id DESC LIMIT 1',
          v_parent, v_kind
        );
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'satellite unlink on parent % failed: %', v_parent, SQLERRM;
    END;
  END LOOP;
END
$gw_drop_post$;
"""


def rename_parent_links_sql(old: str, new: str) -> str:
    """Point every satellite link at a renamed ws/ud parent.

    Rewrites parent_schemas and network_parents.ws/ud in the latest
    sys_version row of each schema, and the legacy utils current-schema
    parameters. Per-schema errors only warn, so the rename never aborts.
    """
    old_lit = _sql_literal(old)
    new_lit = _sql_literal(new)
    return f"""
DO $gw_rename_links$
DECLARE
  v_schema text;
  v_id integer;
  v_addparam jsonb;
  v_names jsonb;
  v_kind text;
  v_old text := {old_lit};
  v_new text := {new_lit};
BEGIN
  FOR v_schema IN
    SELECT n.nspname
    FROM pg_namespace n
    JOIN pg_class c ON c.relnamespace = n.oid
    WHERE c.relname = 'sys_version'
      AND c.relkind = 'r'
      AND n.nspname <> 'information_schema'
      AND n.nspname NOT LIKE 'pg_%'
  LOOP
    BEGIN
      EXECUTE format(
        'SELECT id, COALESCE(addparam, ''{{}}''::jsonb) '
        'FROM %I.sys_version ORDER BY id DESC LIMIT 1',
        v_schema
      ) INTO v_id, v_addparam;

      IF v_id IS NULL
         OR NOT (v_addparam ? 'parent_schemas' OR v_addparam ? 'network_parents') THEN
        CONTINUE;
      END IF;

      IF v_addparam ? 'parent_schemas' THEN
        SELECT COALESCE(
          jsonb_agg(DISTINCT CASE WHEN elem = v_old THEN v_new ELSE elem END),
          '[]'::jsonb
        )
        INTO v_names
        FROM jsonb_array_elements_text(
          COALESCE(v_addparam -> 'parent_schemas', '[]'::jsonb)
        ) AS elem;
        v_addparam := jsonb_set(v_addparam, '{{parent_schemas}}', v_names, true);
      END IF;

      IF v_addparam ? 'network_parents' THEN
        FOREACH v_kind IN ARRAY ARRAY['ws', 'ud']
        LOOP
          IF COALESCE(v_addparam -> 'network_parents', '{{}}'::jsonb) ? v_kind THEN
            SELECT COALESCE(
              jsonb_agg(DISTINCT CASE WHEN elem = v_old THEN v_new ELSE elem END),
              '[]'::jsonb
            )
            INTO v_names
            FROM jsonb_array_elements_text(
              COALESCE(v_addparam -> 'network_parents' -> v_kind, '[]'::jsonb)
            ) AS elem;
            v_addparam := jsonb_set(
              v_addparam, ARRAY['network_parents', v_kind], v_names, true
            );
          END IF;
        END LOOP;
      END IF;

      EXECUTE format(
        'UPDATE %I.sys_version SET addparam = $1 WHERE id = $2',
        v_schema
      ) USING v_addparam, v_id;
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'parent link rename on % failed: %', v_schema, SQLERRM;
    END;
  END LOOP;

  IF to_regclass('utils.config_param_system') IS NOT NULL THEN
    BEGIN
      UPDATE utils.config_param_system
      SET value = v_new
      WHERE parameter IN ('ws_current_schema', 'ud_current_schema')
        AND value = v_old;
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'utils current schema rename failed: %', SQLERRM;
    END;
  END IF;
END
$gw_rename_links$;
"""


def drop_schema(
    conn: sql_runner.ConnectionLike,
    schema: str,
    *,
    cascade: bool = False,
    commit: bool = True,
) -> sql_runner.FileExec:
    """Drop a schema. Used by both CLI ``drop`` and plugin delete handlers.

    Best-effort link cleanup, never fails the drop:
    - ws/ud: ``cmms.gw_fct_cmms_unlink_parent`` before the drop
    - cmms: unlink every parent in ``parent_schemas`` before the drop
    - any other project type: strip ``satellites.<kind>`` from parents after
    """
    safe = schema.replace('"', '').replace(';', '').replace("'", "")
    notes: list[str] = []
    cascade_kw = "CASCADE" if cascade else "RESTRICT"
    drop_sql = f'DROP SCHEMA IF EXISTS "{safe}" {cascade_kw};'
    pre_sql = _drop_pre_sql(safe)
    post_sql = _drop_post_sql()

    def _role() -> None:
        sql_runner.execute_inline(
            conn, _ENSURE_ROLE_SYSTEM_SQL, label=f"drop:{safe}:set_role_system", commit=False
        )

    def _run(sql: str, label: str) -> sql_runner.FileExec:
        return sql_runner.execute_inline(conn, sql, label=label, commit=False)

    _role()
    try:
        pre = _run(pre_sql, f"drop:{safe}:pre")
        if not pre.ok:
            notes.append(pre.error or "pre-drop cleanup failed")
            conn.rollback()
            _role()
        fx = _run(drop_sql, f"drop:{safe}")
        if fx.ok:
            post = _run(post_sql, f"drop:{safe}:post")
            if not post.ok:
                notes.append(post.error or "post-drop cleanup failed")
                conn.rollback()
                _role()
                pre_retry = _run(pre_sql, f"drop:{safe}:pre")
                if not pre_retry.ok:
                    notes.append(pre_retry.error or "pre-drop cleanup failed")
                    conn.rollback()
                    _role()
                fx = _run(drop_sql, f"drop:{safe}")
        if fx.ok and commit:
            conn.commit()
        fx.notes = "\n".join(note for note in notes if note)
        return fx
    finally:
        sql_runner.execute_inline(
            conn, _RESET_ROLE_SQL, label=f"drop:{safe}:reset_role", commit=False
        )
