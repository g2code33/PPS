extends Control
## Progress & milestones.
##
## Reads the local, pseudonymous progress record — exactly the schema the
## Python progress store writes (schema_version 1). If the file is missing or
## unreadable, the screen says so; it never invents numbers.

const BACK := "res://scenes/ui/main_menu.tscn"
const PROGRESS_PATH := "user://progress.json"
const MILESTONES_PATH := "res://data/learning/milestones.json"
const RECENT_ROWS := 8

const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")

const COMPETENCY_AREAS := [
	"information_gathering", "communication", "clinical_reasoning", "medicine_knowledge",
	"prescription_assessment", "dispensing_accuracy", "counselling", "referral_decisions",
	"professional_behaviour", "patient_safety",
]

@onready var _kit: Node = $AudioKit
@onready var _summary: HBoxContainer = $SafeArea/Column/Scroll/Body/Summary
@onready var _empty: Label = $SafeArea/Column/Scroll/Body/EmptyState
@onready var _milestones: GridContainer = $SafeArea/Column/Scroll/Body/Milestones
@onready var _recent: VBoxContainer = $SafeArea/Column/Scroll/Body/Recent


func _ready() -> void:
	UiSettings.apply_ui_scale(get_tree())
	MenuStyle.apply(self)
	$SafeArea/Column/Header/Back.grab_focus()
	var record := _load_json(PROGRESS_PATH)
	var attempts: Array = record.get("attempts", [])
	_empty.visible = attempts.is_empty()
	_build_summary(attempts, record)
	_build_milestones(attempts)
	_build_recent(attempts)
	MenuStyle.fade_in(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if _kit != null:
			_kit.call("play", "ui_back")
		_on_back_pressed()


func _load_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func _clear(container: Container) -> void:
	for child in container.get_children():
		child.queue_free()


func _stat_card(title: String, value: String, caption: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MenuStyle.style_panel(card)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	card.add_child(vbox)

	var heading := Label.new()
	heading.text = title.to_upper()
	heading.add_theme_font_size_override("font_size", 11)
	heading.add_theme_color_override("font_color", MenuStyle.MUTED)
	vbox.add_child(heading)

	var body := Label.new()
	body.text = value
	body.add_theme_font_size_override("font_size", 26)
	body.add_theme_color_override("font_color", MenuStyle.GOLD)
	vbox.add_child(body)

	var foot := Label.new()
	foot.text = caption
	foot.add_theme_font_size_override("font_size", 11)
	foot.add_theme_color_override("font_color", MenuStyle.MUTED)
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(foot)
	return card


func _build_summary(attempts: Array, record: Dictionary) -> void:
	_clear(_summary)
	if attempts.is_empty():
		return
	_summary.add_child(_stat_card("Encounters", str(attempts.size()), "completed in both modes"))
	var total := 0.0
	for attempt in attempts:
		total += float(attempt.get("score", 0.0))
	var avg_score := str(int(round(total / attempts.size())))
	_summary.add_child(_stat_card("Average score", avg_score, "across completed encounters"))
	var capped := 0
	for attempt in attempts:
		if bool(attempt.get("safety_capped", false)):
			capped += 1
	_summary.add_child(_stat_card("Safety-capped", str(capped), "encounters with a critical failure"))
	var level := str(record.get("current_level", "")).capitalize()
	var level_label := level if level != "" else "—"
	_summary.add_child(_stat_card("Level", level_label, "change it any time; nothing is locked"))


func _build_milestones(attempts: Array) -> void:
	_clear(_milestones)
	var doc := _load_json(MILESTONES_PATH)
	var milestones: Array = doc.get("milestones", [])
	var achieved_ids := _achieved_milestone_ids(attempts, milestones)
	for milestone in milestones:
		var id := str(milestone.get("id", ""))
		var achieved := id in achieved_ids
		_milestones.add_child(_milestone_card(milestone, achieved))


func _milestone_card(milestone: Dictionary, achieved: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(250, 120)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MenuStyle.style_panel(card)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	card.add_child(vbox)

	var badge := Label.new()
	badge.text = "EARNED" if achieved else "NOT YET"
	badge.add_theme_font_size_override("font_size", 10)
	badge.add_theme_color_override("font_color",
		MenuStyle.GOLD if achieved else MenuStyle.MUTED)
	vbox.add_child(badge)

	var title := Label.new()
	title.text = str(milestone.get("label", "Milestone"))
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", MenuStyle.PAPER)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(title)

	var desc := Label.new()
	desc.text = str(milestone.get("description", ""))
	desc.add_theme_font_size_override("font_size", 11)
	desc.add_theme_color_override("font_color", MenuStyle.MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(desc)
	return card


## A critical failure is stored as null (none) or a string (the failing criterion).
## str(null) is "<null>", so an empty-string check would convict every clean run.
func _has_critical(attempt: Dictionary) -> bool:
	if bool(attempt.get("safety_capped", false)):
		return true
	var failure = attempt.get("critical_failure", null)
	return failure != null and str(failure) != ""


## Mirrors tools/learning/progress_store.py milestone_states() on the fields the
## local record carries. Recognition only — no accreditation, ever.
func _achieved_milestone_ids(attempts: Array, milestones: Array) -> Array:
	var achieved: Array = []
	var total := attempts.size()
	var streak := 0
	var best_streak := 0
	for attempt in attempts:
		if _has_critical(attempt):
			streak = 0
		else:
			streak += 1
			best_streak = max(best_streak, streak)
	var dispensing_completions := 0
	for attempt in attempts:
		if bool(attempt.get("dispensing_complete", attempt.get("dispensing_completed", false))):
			dispensing_completions += 1

	for milestone in milestones:
		var rule: Dictionary = milestone.get("rule", {})
		var rule_type := str(rule.get("type", ""))
		var ok := false
		match rule_type:
			"completed_count_at_least":
				ok = total >= int(rule.get("count", 1))
			"max_consecutive_without_critical":
				ok = best_streak >= int(rule.get("count", 5))
			"dispensing_pathway_completed":
				ok = dispensing_completions >= int(rule.get("count", 1))
			"competency_at_least_over_attempts":
				var area := str(rule.get("area", ""))
				var need := int(rule.get("attempts", 3))
				var threshold := float(rule.get("threshold", 80.0))
				var series: Array = []
				for attempt in attempts:
					var value = (attempt.get("competency", {}) as Dictionary).get(area)
					if value != null:
						series.append(float(value))
				if series.size() >= need:
					var window := series.slice(series.size() - need, series.size())
					var sum := 0.0
					for v in window:
						sum += float(v)
					ok = sum / window.size() >= threshold
			"average_score_at_least":
				var ns := int(rule.get("attempts", 3))
				var ts := float(rule.get("threshold", 70.0))
				var require_no_critical := bool(rule.get("require_no_critical", false))
				var level_filter := str(rule.get("level", ""))
				var pool: Array = []
				for attempt in attempts:
					if level_filter == "" or str(attempt.get("level", "")) == level_filter:
						pool.append(attempt)
				if pool.size() >= ns:
					var window2 := pool.slice(pool.size() - ns, pool.size())
					var sum2 := 0.0
					var critical_free := true
					for attempt in window2:
						sum2 += float(attempt.get("score", 0.0))
						if _has_critical(attempt):
							critical_free = false
					ok = sum2 / window2.size() >= ts and (not require_no_critical or critical_free)
			_:
				push_warning("progress_screen: unknown milestone rule type '%s'" % rule_type)
		if ok:
			achieved.append(str(milestone.get("id", "")))
	return achieved


func _build_recent(attempts: Array) -> void:
	_clear(_recent)
	if attempts.is_empty():
		var line := Label.new()
		line.text = "Complete any encounter to see it here."
		line.add_theme_font_size_override("font_size", 13)
		line.add_theme_color_override("font_color", MenuStyle.MUTED)
		_recent.add_child(line)
		return
	var shown := 0
	for i in range(attempts.size() - 1, -1, -1):
		if shown >= RECENT_ROWS:
			break
		_recent.add_child(_attempt_row(attempts[i]))
		shown += 1


func _attempt_row(attempt: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	MenuStyle.style_panel(card)
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	card.add_child(hbox)

	var score := float(attempt.get("score", 0.0))
	var capped := bool(attempt.get("safety_capped", false))

	var score_label := Label.new()
	score_label.text = "%d" % int(round(score))
	score_label.custom_minimum_size = Vector2(56, 0)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label.add_theme_font_size_override("font_size", 22)
	score_label.add_theme_color_override("font_color",
		Color(1.0, 0.42, 0.36, 1) if capped else MenuStyle.GOLD)
	hbox.add_child(score_label)

	var meta := VBoxContainer.new()
	meta.add_theme_constant_override("separation", 2)
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(meta)

	var title := Label.new()
	title.text = str(attempt.get("scenario_id", "encounter"))
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", MenuStyle.PAPER)
	meta.add_child(title)

	var caption := Label.new()
	var mode := str(attempt.get("mode", "")).capitalize()
	var level := str(attempt.get("level", "")).capitalize()
	var flag := "  ·  SAFETY-CAPPED" if capped else ""
	var when := str(attempt.get("timestamp", "")).replace("T", " ").replace("Z", " UTC")
	caption.text = "%s · %s · %s%s" % [mode, level, when, flag]
	caption.add_theme_font_size_override("font_size", 11)
	caption.add_theme_color_override("font_color",
		Color(1.0, 0.42, 0.36, 1) if capped else MenuStyle.MUTED)
	meta.add_child(caption)
	return card


func _on_back_pressed() -> void:
	await MenuStyle.transition_to(get_tree(), BACK)
