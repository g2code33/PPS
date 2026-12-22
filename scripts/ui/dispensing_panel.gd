extends CanvasLayer
## DispensingPanel — the counter surface for the sixteen-step dispensing workflow.
##
## What this presents, and why in this order
## -----------------------------------------
## The panel is the *counter*, so it shows what a dispenser would actually have in
## front of them rather than a form to fill in: the request as it was received, the
## checks the engine ran and what each of them could and could not establish, the
## label as it will be printed, and the audit trail of what has been done.
##
## The evidence split is the design centre. A check that passed, a check that
## failed, and a check that **could not be run because the data does not exist** are
## three different colours and three different words. Merging the third into the
## first is the failure this phase is built to avoid: a student who sees "no
## interaction found" when nothing was ever searched learns the wrong lesson and
## cannot tell that they have learned it.
##
## The label pane is plain and monospaced and carries its own disclaimer, because
## the difference between a dispensing label and a prescription has to be *visible*
## rather than asserted in documentation a student never opens.
##
## What this panel does not do
## ---------------------------
## It decides nothing and it advances nothing on its own. Every button calls the
## workflow, the workflow refuses steps out of order and refuses handover on
## anything but `proceed`, and a refusal is shown to the student verbatim — a refusal
## nobody can read is indistinguishable from a bug.
##
## The panel holds no copies of the workflow's tables. Sequence, purposes and
## required inputs all come from `dispensing_presenter.gd`, which reads them from the
## workflow. One list, one truth.
##
## No Godot binary exists in this environment: this script has not been executed.

signal step_requested(step_name: String, payload: Dictionary)
signal panel_closed()

const WORKFLOW_PATH := "res://scripts/dispensing/dispensing_workflow.gd"
const PRESENTER_PATH := "res://scripts/ui/dispensing_presenter.gd"
const RULES_PATH := "res://scripts/dispensing/dispensing_rules.gd"

## Same wording as the workflow's own DISCLAIMER, repeated here as a constant so the
## panel still shows it if the workflow fails to load. The moment a student most
## needs to be told this is a simulation is the moment something is broken.
const DISCLAIMER := ("Educational simulation. Not a prescription, not a dispensing "
	+ "record, and not a substitute for professional supervision or a real pharmacy "
	+ "system. Every patient and every prescription here is fictional.")

## The step -> call table. A `match` with fifteen return statements tripped the
## linter's return-count rule, and the rule was right: the shape of this is data,
## not branch logic. Each entry names the workflow method and the payload keys it
## takes, in order.
const STEP_CALLS := {
	"DS-02": ["receive", ["words"]],
	"DS-03": ["identify", ["service"]],
	"DS-04": ["gather", ["facts"]],
	"DS-05": ["assess_request", []],
	"DS-06": ["check_availability", []],
	"DS-07": ["run_checks", []],
	"DS-08": ["decide", ["outcome", "reason"]],
	"DS-09": ["select", ["medicine_id", "reason"]],
	"DS-10": ["confirm", ["quantity", "unit", "directions"]],
	"DS-11": ["prepare_label", ["label", "required_fields"]],
	"DS-12": ["final_check", ["confirmed"]],
	"DS-13": ["counsel", ["points"]],
	"DS-14": ["hand_over", ["quantity", "medicine_id"]],
	"DS-15": ["update_inventory", ["movement"]],
	"DS-16": ["record_transaction", ["reference"]],
}

## Payload keys that the workflow types as int; a JSON panel or a spinbox hands
## back a float and the callee rejects it.
const INT_KEYS := ["quantity"]

@export var panel_width_fraction := 0.52

var _workflow: Node
var _presenter: GDScript
var _rules: Node
var _request: Dictionary = {}
var _assessment: Dictionary = {}

var _root: PanelContainer
var _header: Label
var _evidence_line: Label
var _step_list: VBoxContainer
var _finding_list: VBoxContainer
var _label_view: RichTextLabel
var _audit_view: RichTextLabel
var _action_row: HBoxContainer
var _problem_line: Label


## Default per-key payload values; built on demand rather than held as a
## `const` because packed arrays are not constant expressions in Godot 4.7
## (GH-113228 / GH-116954). A `const` built from constructor calls is a parse
## error that takes the whole script down with it.
static func _default_payload() -> Dictionary:
	return {
		"words": "", "service": "", "facts": PackedStringArray(),
		"outcome": "", "reason": "", "medicine_id": "",
		"quantity": 0, "unit": "", "directions": "",
		"label": {}, "required_fields": PackedStringArray(),
		"confirmed": {}, "points": PackedStringArray(),
		"movement": {}, "reference": "",
	}

func _ready() -> void:
	layer = 8
	visible = false
	_presenter = load(PRESENTER_PATH)
	_workflow = load(WORKFLOW_PATH).new()
	add_child(_workflow)
	_rules = load(RULES_PATH).new()
	add_child(_rules)
	_workflow.connect("step_completed", _on_step_completed)
	_workflow.connect("problem_raised", _on_problem_raised)
	_build()


## Open the panel on a request. `assessment` is the engine's result; passing it in
## rather than re-running it here keeps one source of truth for the decision.
func open(request: Dictionary, assessment: Dictionary) -> void:
	_request = request
	_assessment = assessment
	_workflow.call("begin", request, assessment,
		Time.get_datetime_string_from_system())
	visible = true
	_problem_line.text = ""
	_refresh()


func close() -> void:
	visible = false
	panel_closed.emit()


func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(margin)

	_root = PanelContainer.new()
	_root.anchor_top = 0.04
	_root.anchor_bottom = 0.96
	_root.anchor_left = 1.0 - panel_width_fraction
	_root.anchor_right = 1.0
	margin.add_child(_root)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_root.add_child(column)

	_header = Label.new()
	_header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_header)

	_evidence_line = Label.new()
	_evidence_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_evidence_line)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(tabs)

	_step_list = _make_scroll(tabs, "Steps")
	_finding_list = _make_scroll(tabs, "Checks")

	var label_scroll := ScrollContainer.new()
	label_scroll.name = "Label"
	tabs.add_child(label_scroll)
	_label_view = RichTextLabel.new()
	_label_view.bbcode_enabled = true
	_label_view.fit_content = true
	_label_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_scroll.add_child(_label_view)

	var audit_scroll := ScrollContainer.new()
	audit_scroll.name = "Record"
	tabs.add_child(audit_scroll)
	_audit_view = RichTextLabel.new()
	_audit_view.bbcode_enabled = true
	_audit_view.fit_content = true
	_audit_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	audit_scroll.add_child(_audit_view)

	_problem_line = Label.new()
	_problem_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_problem_line.modulate = Color(0.86, 0.68, 0.30)
	column.add_child(_problem_line)

	_action_row = HBoxContainer.new()
	column.add_child(_action_row)

	var disclaimer := Label.new()
	disclaimer.text = DISCLAIMER
	disclaimer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	disclaimer.add_theme_color_override("font_color", Color(0.72, 0.64, 0.52))
	column.add_child(disclaimer)


func _make_scroll(tabs: TabContainer, title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	tabs.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	return list


func _refresh() -> void:
	var ctx: Dictionary = _request.get("patient_context", {})
	_header.text = "%s  ·  %s  ·  %s" % [
		str(_request.get("request_id", "")),
		str(ctx.get("name", "unnamed patient")),
		str(_workflow.get("current")),
	]
	_evidence_line.text = _presenter.call("evidence_line", _assessment)
	if _presenter.call("finding_counts", _assessment)["not_checked"] > 0:
		_evidence_line.add_theme_color_override("font_color",
			_presenter.get("SEVERITY_STYLE")["not_checked"]["colour"])
	_render_steps()
	_render_findings()
	_render_label()
	_render_audit()
	_render_actions()


func _render_steps() -> void:
	_clear(_step_list)
	for step in _presenter.call("steps", _workflow):
		var row := HBoxContainer.new()
		var mark := Label.new()
		match str(step["state"]):
			"done":
				mark.text = "done"
				mark.add_theme_color_override("font_color",
					_presenter.get("SEVERITY_STYLE")["ok"]["colour"])
			"current":
				mark.text = "NEXT"
				mark.add_theme_color_override("font_color",
					_presenter.get("SEVERITY_STYLE")["not_checked"]["colour"])
			_:
				mark.text = "    "
		mark.custom_minimum_size = Vector2(48, 0)
		row.add_child(mark)

		var text := Label.new()
		text.text = "%s  %s" % [str(step["id"]), str(step["title"])]
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if str(step["state"]) == "upcoming":
			text.modulate = Color(1, 1, 1, 0.5)
		row.add_child(text)
		_step_list.add_child(row)

		var purpose := Label.new()
		purpose.text = "        " + str(step["purpose"])
		purpose.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		purpose.modulate = Color(1, 1, 1, 0.4)
		_step_list.add_child(purpose)


func _render_findings() -> void:
	_clear(_finding_list)
	for f in _presenter.call("grouped_findings", _assessment):
		var box := VBoxContainer.new()
		var head := Label.new()
		head.text = "%s — %s" % [str(f["heading"]), str(f["title"])]
		head.add_theme_color_override("font_color", f["colour"] as Color)
		head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(head)

		var detail := Label.new()
		detail.text = str(f["detail"])
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(detail)

		# A failed check shows what it rests on; a not_checked check shows what was
		# missing. A verdict without a reason teaches a verdict.
		var note := ""
		if str(f["severity"]) == "fail" and str(f["citation"]) != "":
			note = "Source: " + str(f["citation"])
		elif str(f["severity"]) == "not_checked" and str(f["basis"]) != "":
			note = "Missing: " + str(f["basis"])
		if note != "":
			var extra := Label.new()
			extra.text = note
			extra.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			extra.modulate = Color(1, 1, 1, 0.6)
			box.add_child(extra)
		_finding_list.add_child(box)


func _render_label() -> void:
	_label_view.text = "[code]%s[/code]" % "\n".join(
		_presenter.call("label_lines", _workflow))


func _render_audit() -> void:
	_audit_view.text = "[code]%s[/code]" % "\n".join(
		_presenter.call("audit_lines", _workflow))


func _render_actions() -> void:
	_clear(_action_row)
	var current := str(_workflow.get("current"))
	var decision := str(_workflow.get("decision"))

	if current == "STOPPED" or current == "DONE":
		var ended := Label.new()
		ended.text = ("Pathway: "
			+ _presenter.call("outcome_title", decision if decision != "" else "none"))
		ended.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_action_row.add_child(ended)
		_add_button("Close", close)
		return

	var req: Dictionary = _presenter.call("next_requirement", _workflow)
	var hint := Label.new()
	hint.text = "%s — %s" % [str(req["step"]), str(req["label"])]
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_action_row.add_child(hint)

	# The step cannot be performed by pressing Advance alone when it needs input the
	# workflow cannot invent; the caller supplies it through `perform`.
	_add_button("Advance", _on_advance)
	_add_button("Close", close)


func _add_button(title: String, handler: Callable) -> void:
	var b := Button.new()
	b.text = title
	b.pressed.connect(handler)
	_action_row.add_child(b)


## Perform the step the workflow is waiting for, with the payload it requires.
## Called by the scene that owns the panel; it is the only route into the workflow
## from the UI, so there is no second path that could skip a check.
func perform(payload: Dictionary) -> String:
	var req: Dictionary = _presenter.call("next_requirement", _workflow)
	var step := str(req["step"])
	var message := _dispatch(step, payload)
	_problem_line.text = message
	_refresh()
	# Refusals are taught with the reason text; the audio is a system-response
	# cue only. Dedicated step cues (stamp/scan/bag) already sound on success.
	if message != "":
		_play_ui("ui_error")
	step_requested.emit(step, payload)
	return message


func _dispatch(step: String, p: Dictionary) -> String:
	if not STEP_CALLS.has(step):
		return "no step to perform: the workflow is at %s" % step
	var spec: Array = STEP_CALLS[step]
	var args: Array = []
	for key in spec[1]:
		var value: Variant = p.get(key, _default_payload().get(key))
		if INT_KEYS.has(key):
			value = int(value)
		args.append(value)
	return str(_workflow.callv(str(spec[0]), args))


## Suggests the payload for a step from what is already known: the label fields
## from the request and the medicine record, the statutory required-field list from
## the legal reference. A suggestion, never a substitute — the student still has to
## look at the pack.
func suggest(medicine: Dictionary) -> Dictionary:
	var req: Dictionary = _presenter.call("next_requirement", _workflow)
	var step := str(req["step"])
	var ctx: Dictionary = _request.get("patient_context", {})
	match step:
		"DS-03":
			var presented: Dictionary = _request.get("presented", {})
			return {"service": str(presented.get("recognised_as", ""))}
		"DS-11":
			return _suggest_label(medicine, ctx)
		_:
			return {}


func _suggest_label(medicine: Dictionary, ctx: Dictionary) -> Dictionary:
	# The required list is read from the legal reference, so the label cannot
	# quietly diverge from the fields the documentation claims it has.
	var legal: Variant = _rules.call("legal_document")
	var required := PackedStringArray()
	if legal is Dictionary:
		for field in legal.get("label_fields", {}).get("required", []):
			required.append(str(field))
	var clinical: Dictionary = medicine.get("clinical", {})
	return {
		"required_fields": required,
		"label": {
			"patient_name": str(ctx.get("name", "")),
			"medicine_name": str(medicine.get("display_name", "")),
			"strength": str(medicine.get("strength_text", "")),
			"dosage_form": str(medicine.get("dosage_form", "")),
			"warnings": clinical.get("warnings", []),
		},
	}


## One-line passthrough to the project's audio router (PR #17). Optional: a
## missing router is a warning-free no-op, never an error.
func _play_ui(event_id: String) -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.call("play_ui", event_id)


func _on_advance() -> void:
	# Advance only performs steps that need no input. Anything else must come
	# through `perform`, so a student cannot clear DS-12 with an empty click.
	var req: Dictionary = _presenter.call("next_requirement", _workflow)
	if (req["fields"] as Array).size() > 0:
		_problem_line.text = ("%s needs %s before it can run: %s" % [
			str(req["step"]), ", ".join(req["fields"]), str(req["why"])])
		_play_ui("ui_error")
		return
	perform({})


func _on_step_completed(step_id: String, _next_step: String) -> void:
	_refresh()
	# Clinical workflow events are the source of truth here: no phantom scanner
	# mesh or unapproved clinical dialogue is introduced for audio purposes.
	var audio := get_node_or_null("/root/AudioManager")
	if audio == null:
		return
	if step_id == "DS-08" and str(_workflow.get("decision")) == "proceed":
		audio.call("play_ui", "prescription_stamp")
	elif step_id == "DS-09":
		audio.call("play_ui", "barcode_scan")
	elif step_id == "DS-14":
		audio.call("play_ui", "dispense_bag")


func _on_problem_raised(kind: String, detail: String) -> void:
	_problem_line.text = "%s: %s" % [kind, detail]


func _clear(node: Node) -> void:
	for child in node.get_children():
		child.queue_free()
