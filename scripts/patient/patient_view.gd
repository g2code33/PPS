extends Node3D
## PatientView — binds a scenario's hero character to a real, exported model.
##
## The gap this closes
## -------------------
## `scenes/environment/pharmacy_environment.tscn` has eight `CharSlot_*` markers,
## and **every one of them is empty**. They carry `metadata/character` naming a
## cast id, but no model was ever instanced under them, so opening the room showed
## an empty pharmacy. This script is what makes a `CharSlot` mean something: it
## looks up the cast id, and either instances the approved GLB or refuses, loudly.
##
## Refusing is the important half. Only `PPS_CHAR_PATIENT_ADULT_M` is exported
## (see `docs/production/CHARACTER_REEXPORT.json`), while the cast lists eight.
## A scene that silently instanced *something* for `PPS_CHAR_PATIENT_CHILD` would
## put a 34-year-old man in the child slot and call it a child. So an unexported id
## produces no model, a `push_error`, and a machine-readable `bind()` return value —
## and `validate_scenarios.py` refuses to certify a scenario whose hero is missing.
##
## Reuse rather than duplication
## -----------------------------
## The GLB is the same one the player uses, so the animation clip names, the
## skeleton and the 180 degree forward correction are identical. Those facts are
## read from the loaded scene rather than restated here; the only thing this class
## decides is *which clip to play*, and it delegates that to `PatientActor`.

## Cast id -> exported GLB. Populated from the cast spec by the scene builder; a
## missing entry is a missing export, not a wrong path.
@export var character_catalog: Dictionary = {
	"PPS_CHAR_PATIENT_ADULT_M":
		"res://production_assets/exports/characters/PPS_CHAR_PATIENT_ADULT_M.glb",
}
## glTF forward is +Z and the rig's forward is -Z, so the model is turned around.
## Taken from `player.tscn`, where the same correction is documented.
@export var model_yaw_degrees: float = 180.0

var character_id: String = ""
var model: Node3D = null
var load_error: String = ""


## Instance `character_id` under this node. Returns "" on success, or the reason
## it could not be bound — never a silent empty scene.
func bind(id: String) -> String:
	character_id = id
	load_error = ""
	if id == "":
		load_error = "no character id given"
		return load_error
	if not character_catalog.has(id):
		load_error = ("'%s' has no exported model. Only %d cast member(s) are "
			% [id, character_catalog.size()]) + "exported; this slot stays empty on purpose."
		push_error("PatientView: " + load_error)
		return load_error
	var path := str(character_catalog[id])
	if not ResourceLoader.exists(path):
		load_error = "export missing on disk: %s" % path
		push_error("PatientView: " + load_error)
		return load_error
	var packed: Resource = load(path)
	if packed == null or not packed is PackedScene:
		load_error = "could not load %s as a PackedScene" % path
		push_error("PatientView: " + load_error)
		return load_error
	model = (packed as PackedScene).instantiate() as Node3D
	if model == null:
		load_error = "%s did not instantiate as a Node3D" % path
		push_error("PatientView: " + load_error)
		return load_error
	model.name = "Model"
	# glTF forward is +Z, the rig's forward is -Z.
	model.rotation_degrees.y = model_yaw_degrees
	add_child(model)
	return ""


func has_model() -> bool:
	return model != null


func is_bound() -> bool:
	return model != null and load_error == ""
