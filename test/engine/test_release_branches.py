"""scripts/check_release_branches.py against a throwaway git repo."""

import os
import subprocess
import sys
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[2] / "scripts" / "check_release_branches.py"
FOLDER = "dbmodel/schemas/main/common/updates/4/17"


def _git(repo, *args):
    env = {**os.environ, "GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_SYSTEM": os.devnull}
    subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@t", *args], cwd=repo, env=env, check=True,
                   stdout=subprocess.PIPE, stderr=subprocess.PIPE)


def _commit(repo, path, text, subject):
    target = repo / path
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(text)
    _git(repo, "add", "-A")
    _git(repo, "commit", "-m", subject)


def _check(repo, *args):
    return subprocess.run([sys.executable, str(SCRIPT), *args], cwd=repo, stdout=subprocess.PIPE, encoding="utf-8")


def _repo(tmp_path):
    _git(tmp_path, "init", "-b", "main")
    _commit(tmp_path, "metadata.txt", "version=4.17.1\n", "chore: init")
    _git(tmp_path, "tag", "v4.17.0")
    _git(tmp_path, "branch", "release/4.17")
    return tmp_path


def test_frozen_rejects_published_folder_only(tmp_path):
    repo = _repo(tmp_path)
    _commit(repo, f"{FOLDER}/1/patch.sql", "SELECT 1;\n", "fix: pending")
    assert _check(repo, "frozen", "v4.17.0", "main").returncode == 0
    _commit(repo, f"{FOLDER}/0/patch.sql", "SELECT 1;\n", "fix: late")
    result = _check(repo, "frozen", "v4.17.0", "main")
    assert result.returncode == 1
    assert f"{FOLDER}/0/patch.sql" in result.stdout


def test_sync_reports_missing_commit_until_picked(tmp_path):
    repo = _repo(tmp_path)
    _git(repo, "switch", "release/4.17")
    _commit(repo, f"{FOLDER}/1/patch.sql", "SELECT 1;\n", "fix: only in ltr")
    result = _check(repo, "sync", "release/4.17", "main")
    assert result.returncode == 1
    assert "fix: only in ltr" in result.stdout
    assert "patch.sql differs" in result.stdout
    _git(repo, "switch", "main")
    _git(repo, "cherry-pick", "-x", "release/4.17")
    assert _check(repo, "sync", "release/4.17", "main").returncode == 0
