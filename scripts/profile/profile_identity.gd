extends RefCounted
class_name ProfileIdentity
## Shared formatting rules for the persistent local pharmacist identity.

const DEFAULT_PHARMACIST_NAME := "Pharmacist"
const MAX_PHARMACIST_NAME_LENGTH := 18


static func normalize_pharmacist_name(value: String) -> String:
	var normalized := value.strip_edges()
	# Strip repeated leading titles so pasted or legacy input can never render
	# as "DR. DR. NAME". Only the stored bare name is persisted.
	while true:
		var lower := normalized.to_lower()
		if lower.begins_with("dr."):
			normalized = normalized.substr(3).strip_edges()
		elif lower.begins_with("dr "):
			normalized = normalized.substr(3).strip_edges()
		else:
			break
	if normalized.length() > MAX_PHARMACIST_NAME_LENGTH:
		normalized = normalized.substr(0, MAX_PHARMACIST_NAME_LENGTH).strip_edges()
	return DEFAULT_PHARMACIST_NAME if normalized.is_empty() else normalized


static func display_pharmacist_name(value: String) -> String:
	return "DR. " + normalize_pharmacist_name(value).to_upper()
