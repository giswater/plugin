"""Function files are loaded again on every upgrade: they must not drop what depends on them."""

from __future__ import annotations

import re
from pathlib import Path

DBMODEL = Path(__file__).resolve().parents[2] / "dbmodel" / "schemas"
DROP_CASCADE = re.compile(
    r"^\s*DROP\s+FUNCTION\s+(?:IF\s+EXISTS\s+)?(?:\"?SCHEMA_NAME\"?\.)?(\w+)\s*\([^)]*\)\s*CASCADE",
    re.IGNORECASE | re.MULTILINE,
)
CREATE = re.compile(
    r"^\s*CREATE\s+(?:OR\s+REPLACE\s+)?FUNCTION\s+(?:\"?SCHEMA_NAME\"?\.)?(\w+)\s*\(", re.IGNORECASE | re.MULTILINE
)
# No trigger uses these functions.
UNUSED = {"gw_trg_edit_foreignkey", "gw_trg_man_addfields_value_control"}


def test_trigger_functions_are_not_dropped_with_their_triggers():
    found = {}
    for path in DBMODEL.rglob("ftrg/*.sql"):
        sql = path.read_text(encoding="utf-8")
        for name in set(DROP_CASCADE.findall(sql)) & set(CREATE.findall(sql)):
            if name not in UNUSED:
                found.setdefault(name, []).append(str(path.relative_to(DBMODEL)))
    assert not found, f"DROP FUNCTION ... CASCADE removes the triggers on upgrade: {found}"
