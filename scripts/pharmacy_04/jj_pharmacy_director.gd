extends Node
## Production-line entry adapter for the promoted J & J Stage 2 greybox.
## The five-step sequence is a demonstrator only; no prescription or patient data
## system is connected.

const STEPS := [
	{"id": "RX_INTAKE", "label": "Prescription intake"},
	{"id": "RX_ASSESS", "label": "Clinical and legal checks"},
	{"id": "RX_PICK", "label": "Pick and prepare"},
	{"id": "RX_VERIFY", "label": "Pharmacist final check"},
	{"id": "RX_HANDOVER", "label": "Prescription handover"},
]

var _next_step := 0


func _ready() -> void:
	add_to_group("jj_prescription_flow")


func attempt_station(sequence_index: int, station_id: String,
		station_name: String, _hint: String) -> Dictionary:
	if sequence_index != _next_step or sequence_index < 0 or sequence_index >= STEPS.size():
		if _next_step >= STEPS.size():
			return {"ok": false, "reason": "Practice sequence complete"}
		return {"ok": false, "reason": "Next practice step: %s" % STEPS[_next_step]["label"]}
	if station_id != str(STEPS[sequence_index]["id"]):
		return {"ok": false, "reason": "Station identity does not match this step"}
	_next_step += 1
	return {
		"ok": true,
		"station_id": station_id,
		"step": station_name,
		"completed_steps": _next_step,
		"remaining_steps": STEPS.size() - _next_step,
	}
