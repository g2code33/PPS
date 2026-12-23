extends Node
## Small session state shared by the five-step NEW CAREER flow. Persistent
## profile, tier progression, slot JSON and launch configuration remain owned by
## their existing services; this carries the in-progress contract between scenes.

const PROFILE_IDENTITY := preload("res://scripts/profile/profile_identity.gd")
const CHARACTER_CATALOG := preload("res://scripts/profile/pharmacist_character_catalog.gd")

var active := false
## True only while the five-step setup overlay is in progress. The selected
## career slot can remain active after launch without reopening the wizard.
var wizard_open := false
var mode_id := "career"
var slot_name := "My First Career"
var slot_id := ""
var pharmacist_name := PROFILE_IDENTITY.DEFAULT_PHARMACIST_NAME
var character_id := CHARACTER_CATALOG.default_character_id()
var difficulty_tier := "student"
var facility_id := "dadmum_pharmacy"
var current_step := 1


func begin_new_career(next_mode: String = "career") -> void:
	active = true
	wizard_open = true
	mode_id = next_mode.to_lower() if next_mode.to_lower() in ["career", "locum"] else "career"
	slot_name = "My First Career"
	slot_id = ""
	difficulty_tier = "student"
	facility_id = "dadmum_pharmacy"
	current_step = 1
	_seed_saved_identity()


func set_slot(next_slot_id: String, next_slot_name: String) -> void:
	slot_id = next_slot_id
	slot_name = next_slot_name.strip_edges() if not next_slot_name.strip_edges().is_empty() \
		else "My First Career"
	active = true
	wizard_open = true
	current_step = 2


func complete_setup() -> void:
	wizard_open = false


func reopen_setup() -> void:
	wizard_open = true


## Leave the setup flow without deleting the already-saved career slot.
func cancel_new_career() -> void:
	active = false
	wizard_open = false
	slot_name = "My First Career"
	slot_id = ""
	current_step = 1


func set_profile(next_name: String, next_character_id: String) -> void:
	pharmacist_name = PROFILE_IDENTITY.normalize_pharmacist_name(next_name)
	character_id = CHARACTER_CATALOG.resolve_character_id(next_character_id)


func set_difficulty(next_tier: String) -> void:
	difficulty_tier = next_tier


func set_facility(next_facility_id: String) -> void:
	facility_id = next_facility_id


func set_step(step_number: int) -> void:
	current_step = clampi(step_number, 1, 5)


func contract_snapshot() -> Dictionary:
	return {
		"active": active,
		"wizard_open": wizard_open,
		"mode_id": mode_id,
		"slot_name": slot_name,
		"slot_id": slot_id,
		"pharmacist_name": pharmacist_name,
		"character_id": character_id,
		"difficulty_tier": difficulty_tier,
		"facility_id": facility_id,
		"current_step": current_step,
	}


func _seed_saved_identity() -> void:
	var save_manager := get_node_or_null("/root/SaveManager")
	if save_manager == null or not save_manager.has_method("get_profile"):
		pharmacist_name = PROFILE_IDENTITY.DEFAULT_PHARMACIST_NAME
		character_id = CHARACTER_CATALOG.default_character_id()
		return
	var profile: Dictionary = save_manager.call("get_profile")
	pharmacist_name = PROFILE_IDENTITY.normalize_pharmacist_name(
		str(profile.get("pharmacist_name", PROFILE_IDENTITY.DEFAULT_PHARMACIST_NAME)))
	character_id = CHARACTER_CATALOG.resolve_character_id(
		str(profile.get("selected_character_id", CHARACTER_CATALOG.default_character_id())))
