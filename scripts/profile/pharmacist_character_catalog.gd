extends RefCounted
class_name PharmacistCharacterCatalog
## Data-backed list of playable pharmacist models and their small profile portraits.

const CATALOG_PATH := "res://data/profile/pharmacist_characters.json"
const FALLBACK_ID := "PPS_CHAR_PHARMACIST"


static func characters() -> Array[Dictionary]:
	var file := FileAccess.open(CATALOG_PATH, FileAccess.READ)
	if file == null:
		return []
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary or int(parsed.get("schema_version", 0)) != 1:
		return []
	var records: Array[Dictionary] = []
	for value in parsed.get("characters", []):
		if not value is Dictionary:
			continue
		var character := (value as Dictionary).duplicate(true)
		var model_path := str(character.get("model_path", ""))
		var portrait_path := str(character.get("portrait_path", ""))
		if str(character.get("character_id", "")).is_empty() \
				or model_path.is_empty() or portrait_path.is_empty() \
				or not ResourceLoader.exists(model_path) \
				or not FileAccess.file_exists(portrait_path):
			continue
		records.append(character)
	return records


static func default_character_id() -> String:
	var file := FileAccess.open(CATALOG_PATH, FileAccess.READ)
	if file != null:
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		file.close()
		if parsed is Dictionary:
			var default_id := str(parsed.get("default_character_id", ""))
			if not default_id.is_empty():
				return default_id
	return FALLBACK_ID


static func resolve_character_id(character_id: String) -> String:
	for character in characters():
		if str(character.get("character_id", "")) == character_id:
			return character_id
	return default_character_id()


static func character_for_id(character_id: String) -> Dictionary:
	var resolved := resolve_character_id(character_id)
	for character in characters():
		if str(character.get("character_id", "")) == resolved:
			return character
	return {}


static func model_path_for_id(character_id: String) -> String:
	return str(character_for_id(character_id).get("model_path", ""))


static func portrait_path_for_id(character_id: String) -> String:
	return str(character_for_id(character_id).get("portrait_path", ""))


static func portrait_texture_for_id(character_id: String) -> Texture2D:
	var portrait_path := portrait_path_for_id(character_id)
	if portrait_path.is_empty():
		return null
	var loaded := ResourceLoader.load(portrait_path) as Texture2D
	if loaded != null:
		return loaded
	# Source-image fallback mirrors the title art path and works in clean
	# headless checkouts before Godot has generated an import cache.
	var image := Image.new()
	if image.load(portrait_path) != OK:
		return null
	return ImageTexture.create_from_image(image)
