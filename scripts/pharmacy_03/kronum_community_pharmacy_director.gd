extends Node3D

@export var pharmacy_identity: Resource

func _ready() -> void:
	if pharmacy_identity != null:
		set_meta("pharmacy_name", pharmacy_identity.get("pharmacy_name"))
		set_meta("pharmacy_tagline", pharmacy_identity.get("tagline"))
		print("Loaded ", pharmacy_identity.get("pharmacy_name"), " practice environment")
