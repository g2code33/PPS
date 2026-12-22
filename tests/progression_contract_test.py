"""Static checks for progression data contracts; runtime checks are in career_progression_test.gd."""
import json
from pathlib import Path
root = Path(__file__).resolve().parents[1]
ranks = json.loads((root / "data/progression/career_ranks.json").read_text())
gates = json.loads((root / "data/progression/scenario_gates.json").read_text())
source = (root / "scripts/progression/career_progression.gd").read_text()
items = ranks["ranks"]
assert [r["rank_id"] for r in items] == ["pharmacy_student", "clinical_clerkship_student", "pre_registration_intern", "registered_community_pharmacist"]
assert [r["minimum_xp"] for r in items] == sorted(r["minimum_xp"] for r in items)
assert all(0 <= r["minimum_safety"] <= 100 for r in items)
assert all(tag in source for tag in ("triage", "otc_counseling", "prescription_audit", "interactions", "inventory_control"))
assert '"schema_version": SCHEMA_VERSION' in source
assert "func can_access(scenario_or_difficulty: String, sandbox_override: bool = false)" in source
assert "signal xp_gained" in source and "signal rank_promoted" in source and "signal unlock_achieved" in source
rank_ids = {r["rank_id"] for r in items}
assert all(g["minimum_rank"] in rank_ids for g in gates["gates"])
print("progression static contract checks passed")
