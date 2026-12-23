"""Static progression rules and data-contract checks."""
import json
from pathlib import Path
root = Path(__file__).resolve().parents[1]
def load(path): return json.loads((root / path).read_text())

tiers = load("data/progression/difficulty_tiers.json")["tiers"]
assert [(t["id"], t["label"], t["xp_mult"], t["patience_mult"], t["hint_mode"], t["zero_tolerance"]) for t in tiers] == [
    ("observer", "OBSERVER", .8, 1.4, "full_mentor", False),
    ("student", "STUDENT", 1.0, 1.15, "light_prompts", False),
    ("intern", "INTERN", 1.15, 1.0, "manual_lookup", False),
    ("pharmacist", "PHARMACIST", 1.35, .85, "off", False),
    ("specialist", "SPECIALIST", 1.6, .75, "off", False),
    ("consultant", "CONSULTANT", 2.0, .65, "off", True),
]
facilities = load("data/progression/pharmacies.json")["pharmacies"]
assert [f["id"] for f in facilities] == ["dadmum_pharmacy", "kronum_pharmacy", "adom_pharmacy", "jj_pharmacy"]
assert [f["unlock_gate"]["required_difficulty_label"] for f in facilities] == ["OPEN", "INTERN+", "PHARMACIST+", "SPECIALIST+"]
assert [f["unlock_gate"]["required_shifts"] for f in facilities] == [0, 3, 3, 3]
for f in facilities:
    if f["scene_path"]: assert (root / f["scene_path"].removeprefix("res://")).exists()
career = (root / "scripts/progression/career_progression.gd").read_text()
for api in ["reset_difficulty_profile", "get_pharmacy_progression_status", "get_active_modifiers", "complete_shift", "get_blind_encounter_pool", "select_pharmacy"]:
    assert f"func {api}(" in career
assert '"difficulty_profiles"' in career and '"active_difficulty"' in career
assert 'const SAVE_PATH := "user://pps_career_progression.json"' in career
assert 'const SHARED_LEGACY_SAVE_PATH := "user://pps_save.json"' in career
save_manager = (root / "scripts/autoload/save_manager.gd").read_text()
assert 'const SAVE_PATH := "user://pps_save.json"' in save_manager
assert 'signal state_changed' in career and 'signal xp_gained' in career
for api in ["get_tier_save_state", "start_or_continue_tier", "set_sandbox_override", "is_sandbox_override_active"]:
    assert f"func {api}(" in career
assert "OS.is_debug_build()" in career
assert "func get_pharmacy_progression_status(tier_id: String) -> Array[Dictionary]" in career
for key in ["xp_multiplier", "guidance_level", "tempo_level", "strictness_level", "complexity_level", "rule_summary"]:
    assert all(key in tier for tier in tiers)
ui = (root / "scripts/ui/character_select.gd").read_text()
assert "scenario.get(\"title\"" not in ui, "pre-shift UI must not reveal case titles"
play = (root / "scripts/gameplay/play_session.gd").read_text()
for field in ["hint_mode", "patience_multiplier", "xp_multiplier", "zero_tolerance_safety", "encounter_tier_pool"]:
    assert field in play
print("progression contract checks passed")
