extends Control
## BUILD YOUR SHIFT — a career-ready shift hub that reads its rules from
## CareerProgression and profile identity from SaveManager; it owns no duplicate
## pharmacy gates, tier definitions, rank rules, or character records.

const BACK := "res://scenes/ui/save_slot_create.tscn"
const NEW_GAME := "res://scenes/ui/new_game_mode.tscn"
const SLOTS_PATH := "user://pps_career_slots.json"
const ENC_CFG := "user://pps_encounter.cfg"
const SHIFT_PATIENT_COUNT := 5
const VERIFIED_ORDER_BASE_XP := 150
const PROFILE_IDENTITY := preload("res://scripts/profile/profile_identity.gd")
const CHARACTER_CATALOG := preload("res://scripts/profile/pharmacist_character_catalog.gd")
const CAREER_PROGRESSION := preload("res://scripts/progression/career_progression.gd")
const UI_SETTINGS := preload("res://scripts/ui/ui_settings.gd")
const MENU_STYLE := preload("res://scripts/ui/cinematic_menu_style.gd")
const WIZARD_CHROME := preload("res://scripts/ui/career_wizard_chrome.gd")

const EMERALD := Color(0.27, 0.78, 0.56, 1.0)
const EMERALD_DARK := Color(0.08, 0.32, 0.23, 1.0)
const GOLD := Color(0.88, 0.73, 0.26, 1.0)
const PAPER := Color(0.94, 0.96, 0.92, 1.0)
const MUTED := Color(0.63, 0.73, 0.67, 1.0)
const CARD_COLOR := Color(0.04, 0.08, 0.07, 0.94)
const INK := Color(0.012, 0.028, 0.024, 0.96)


## Tiny custom-drawn components keep this screen renderer-light and avoid
## additional scripts/import UIDs for one-off iconography and telemetry.
class AccentBar extends Control:
	var from_color := Color(0.18, 0.70, 0.48, 1.0)
	var to_color := Color(0.88, 0.73, 0.26, 1.0)

	func _draw() -> void:
		var width_px := maxi(1, ceili(size.x))
		var height_px := maxf(2.0, size.y)
		for x in range(width_px):
			var amount := float(x) / float(maxi(width_px - 1, 1))
			draw_rect(Rect2(float(x), 0.0, 1.0, height_px), from_color.lerp(to_color, amount))


class CardGlyph extends Control:
	var glyph_id := "identity"
	var tint := Color(0.27, 0.78, 0.56, 1.0)

	func _draw() -> void:
		var center := size * 0.5
		var unit := minf(size.x, size.y) / 26.0
		var line_width := maxf(1.35, 1.8 * unit)
		match glyph_id:
			"identity":
				var card_rect := Rect2(center.x - 10.0 * unit, center.y - 7.0 * unit,
					20.0 * unit, 14.0 * unit)
				draw_rect(card_rect, tint, false, line_width, true)
				draw_circle(Vector2(center.x - 4.8 * unit, center.y - 1.4 * unit),
					2.0 * unit, tint)
				draw_line(Vector2(center.x - 7.0 * unit, center.y + 4.0 * unit),
				Vector2(center.x - 2.6 * unit, center.y + 4.0 * unit), tint, line_width, true)
				draw_line(Vector2(center.x + 1.0 * unit, center.y - 3.5 * unit),
				Vector2(center.x + 7.0 * unit, center.y - 3.5 * unit), tint, line_width, true)
				draw_line(Vector2(center.x + 1.0 * unit, center.y),
				Vector2(center.x + 7.0 * unit, center.y), tint, line_width, true)
			"shield":
				var points := PackedVector2Array([
					Vector2(center.x, center.y - 11.0 * unit),
					Vector2(center.x + 9.0 * unit, center.y - 7.0 * unit),
					Vector2(center.x + 7.0 * unit, center.y + 3.0 * unit),
					Vector2(center.x, center.y + 11.0 * unit),
					Vector2(center.x - 7.0 * unit, center.y + 3.0 * unit),
					Vector2(center.x - 9.0 * unit, center.y - 7.0 * unit),
				])
				draw_colored_polygon(points, Color(tint.r, tint.g, tint.b, 0.13))
				var outline := PackedVector2Array(points)
				outline.append(points[0])
				draw_polyline(outline, tint, line_width, true)
				draw_line(Vector2(center.x, center.y - 6.0 * unit),
					Vector2(center.x, center.y + 6.0 * unit), tint, line_width, true)
				draw_line(Vector2(center.x - 5.0 * unit, center.y),
					Vector2(center.x + 5.0 * unit, center.y), tint, line_width, true)
			"cross":
				draw_rect(Rect2(center.x - 3.0 * unit, center.y - 10.0 * unit,
					6.0 * unit, 20.0 * unit), tint, true)
				draw_rect(Rect2(center.x - 10.0 * unit, center.y - 3.0 * unit,
					20.0 * unit, 6.0 * unit), tint, true)
			"pulse":
				var pulse := PackedVector2Array([
					Vector2(center.x - 12.0 * unit, center.y),
					Vector2(center.x - 7.0 * unit, center.y),
					Vector2(center.x - 3.0 * unit, center.y - 6.0 * unit),
					Vector2(center.x + 1.0 * unit, center.y + 7.0 * unit),
					Vector2(center.x + 5.0 * unit, center.y - 3.0 * unit),
					Vector2(center.x + 8.0 * unit, center.y),
					Vector2(center.x + 12.0 * unit, center.y),
				])
				draw_polyline(pulse, tint, line_width, true)


class TierIntensityMeter extends Control:
	var intensity := 1

	func _draw() -> void:
		var total := 6
		var gap := 4.0
		var segment_width := maxf(1.0, (size.x - gap * float(total - 1)) / float(total))
		var bar_height := minf(10.0, maxf(6.0, size.y - 2.0))
		var y := (size.y - bar_height) * 0.5
		for index in range(total):
			var x := float(index) * (segment_width + gap)
			var color := Color(0.20, 0.66, 0.44, 1.0).lerp(
				Color(0.90, 0.68, 0.23, 1.0), float(index) / float(total - 1))
			if index >= intensity:
				color = Color(0.25, 0.34, 0.30, 0.72)
			draw_rect(Rect2(x, y, segment_width, bar_height), color, true)


class FocusMeter extends Control:
	const METER_EMERALD := Color(0.27, 0.78, 0.56, 1.0)
	const METER_GOLD := Color(0.88, 0.73, 0.26, 1.0)
	var value := 0.5

	func _draw() -> void:
		var bar_height := minf(7.0, maxf(4.0, size.y - 2.0))
		var y := (size.y - bar_height) * 0.5
		draw_rect(Rect2(0.0, y, size.x, bar_height), Color(0.16, 0.25, 0.21, 0.95), true)
		var fill_width := size.x * clampf(value, 0.0, 1.0)
		if fill_width <= 0.0:
			return
		var segment_count := 12
		var step := fill_width / float(segment_count)
		for index in range(segment_count):
			var left := float(index) * step
			var color := METER_EMERALD.lerp(METER_GOLD, float(index) / float(segment_count - 1))
			draw_rect(Rect2(left, y, step + 0.5, bar_height), color, true)


class ShowcaseArtwork extends Control:
	func _draw() -> void:
		var width_px := size.x
		var height_px := size.y
		if width_px <= 1.0 or height_px <= 1.0:
			return
		var grid_color := Color(0.34, 0.56, 0.45, 0.11)
		for column in range(1, 10):
			var x := width_px * float(column) / 10.0
			draw_line(Vector2(x, height_px * 0.06), Vector2(x, height_px * 0.89),
				grid_color, 1.0, true)
		for row in range(1, 7):
			var y := height_px * float(row) / 8.0
			draw_line(Vector2(width_px * 0.04, y), Vector2(width_px * 0.96, y),
				Color(0.34, 0.56, 0.45, 0.08), 1.0, true)
		var center := Vector2(width_px * 0.5, height_px * 0.88)
		var radius_x := width_px * 0.31
		var radius_y := height_px * 0.065
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		for point in range(65):
			var angle := TAU * float(point) / 64.0
			outer.append(center + Vector2(cos(angle) * radius_x, sin(angle) * radius_y))
			inner.append(center + Vector2(cos(angle) * radius_x * 0.72,
				sin(angle) * radius_y * 0.64))
		draw_polyline(outer, Color(0.89, 0.72, 0.27, 0.62), 2.0, true)
		draw_polyline(inner, Color(0.25, 0.78, 0.54, 0.38), 1.3, true)


var _career_progression: RefCounted
var _save_manager: Node
var _tiers: Array[Dictionary] = []
var _pharmacies: Array = []
var _characters: Array[Dictionary] = []
var _facility_statuses: Array[Dictionary] = []
var _facility_rows: Array[Dictionary] = []
var _cards: Array[Control] = []
var _tier_buttons: Dictionary = {}
var _character_buttons: Dictionary = {}
var _focus_meters: Array[FocusMeter] = []

var _profile_name := PROFILE_IDENTITY.DEFAULT_PHARMACIST_NAME
var _character_id := ""
var _active_tier_id := "student"
var _selected_facility_id := "dadmum_pharmacy"
var _mode_id := "career"
var _sandbox_active := false
var _starting := false
var _normalizing_name := false
var _active_card_index := 0

var _layout_root: VBoxContainer
var _header_row: HBoxContainer
var _header_cluster: HBoxContainer
var _header_avatar: TextureRect
var _career_status_label: Label
var _sandbox_button: Button
var _setup_grid: GridContainer
var _name_edit: LineEdit
var _character_caption: Label
var _tier_current_label: Label
var _tier_xp_pill_label: Label
var _tier_intensity: TierIntensityMeter
var _tier_slot_pill_label: Label
var _tier_rule_label: Label
var _facility_count_pill_label: Label
var _career_credit_pill_label: Label
var _projected_xp_label: Label
var _queue_summary_label: Label
var _preview_world: Node3D
var _preview_model: Node3D
var _preview_avatar: TextureRect
var _preview_name_label: Label
var _preview_meta_label: Label
var _preview_unavailable_label: Label
var _rotate_button: Button
var _start_button: Button
var _status_label: Label
var _rotate_tween: Tween

var _wizard_state: Node
var _wizard_step := 5
var _wizard_chrome: Control
var _wizard_page_host: VBoxContainer
var _wizard_profile_edit: LineEdit
var _wizard_profile_caption: Label
var _wizard_character_buttons: Dictionary = {}
var _wizard_tier_buttons: Dictionary = {}
var _wizard_facility_buttons: Dictionary = {}
var _wizard_review_values: Dictionary = {}
var _wizard_step_title: Label
var _wizard_step_copy: Label
var _wizard_rule_summary: Label
var _wizard_facility_note: Label
var _wizard_sandbox_button: Button
var _wizard_status_label: Label
var _wizard_continue_button: Button
var _wizard_review_portrait: TextureRect


func _ready() -> void:
	if _career_progression == null:
		_career_progression = CAREER_PROGRESSION.new()
	_save_manager = get_node_or_null("/root/SaveManager")
	_wizard_state = get_node_or_null("/root/CareerWizard")
	_tiers = _career_progression.call("get_difficulty_tiers")
	_pharmacies = _career_progression.call("get_registered_pharmacies")
	_characters = CHARACTER_CATALOG.characters()
	_load_user_state()
	_build_screen()
	_build_wizard_shell()
	_refresh_all()
	resized.connect(_on_screen_resized)
	UI_SETTINGS.apply_ui_scale(get_tree())
	MENU_STYLE.fade_in(self)
	call_deferred("_focus_default_control")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()
		return
	if event.is_action_pressed("ui_accept") and not _starting \
			and is_instance_valid(_start_button) and not _start_button.disabled:
		var focus_owner := get_viewport().gui_get_focus_owner()
		var wizard_overlay_active := is_instance_valid(_wizard_chrome) and _wizard_chrome.visible
		if focus_owner == null and not wizard_overlay_active:
			get_viewport().set_input_as_handled()
			_on_start_shift_pressed()


func _load_user_state() -> void:
	if _save_manager != null and _save_manager.has_method("get_profile"):
		var profile: Dictionary = _save_manager.call("get_profile")
		_profile_name = PROFILE_IDENTITY.normalize_pharmacist_name(
			str(profile.get("pharmacist_name", PROFILE_IDENTITY.DEFAULT_PHARMACIST_NAME)))
		_character_id = CHARACTER_CATALOG.resolve_character_id(
			str(profile.get("selected_character_id", CHARACTER_CATALOG.default_character_id())))
	else:
		_character_id = CHARACTER_CATALOG.resolve_character_id(CHARACTER_CATALOG.default_character_id())

	var slots := _load_slots()
	if not slots.is_empty() and slots.back() is Dictionary:
		_mode_id = str((slots.back() as Dictionary).get("mode", "career")).to_lower()
	if _mode_id not in ["career", "locum"]:
		_mode_id = "career"

	_active_tier_id = str(_career_progression.call("get_active_difficulty"))
	if _tier_index(_active_tier_id) < 0:
		_active_tier_id = "student"
		_career_progression.call("set_active_difficulty", _active_tier_id)

	var config := ConfigFile.new()
	var sandbox_requested := false
	if config.load(ENC_CFG) == OK:
		sandbox_requested = bool(config.get_value("encounter", "sandbox_override", false))
	_career_progression.call("set_sandbox_override", sandbox_requested)
	_sandbox_active = bool(_career_progression.call("is_sandbox_override_active"))

	var tier_state: Dictionary = _career_progression.call(
		"get_tier_save_state", _active_tier_id)
	var saved_index := int(tier_state.get("current_pharmacy_index", 0))
	var statuses: Array = _career_progression.call(
		"get_pharmacy_progression_status", _active_tier_id)
	if saved_index >= 0 and saved_index < statuses.size():
		_selected_facility_id = str((statuses[saved_index] as Dictionary).get("id", ""))
	if config.load(ENC_CFG) == OK:
		var configured_tier := str(config.get_value("encounter", "difficulty_tier", ""))
		var configured_facility := str(config.get_value("encounter", "pharmacy_id", ""))
		if configured_tier == _active_tier_id and not configured_facility.is_empty() \
				and _status_is_selectable(configured_facility, statuses):
			_selected_facility_id = configured_facility
	if not _status_is_selectable(_selected_facility_id, statuses):
		_selected_facility_id = _highest_unlocked_facility_id(statuses)
	if _selected_facility_id.is_empty() and not _pharmacies.is_empty():
		_selected_facility_id = str((_pharmacies[0] as Dictionary).get("id", "dadmum_pharmacy"))

	if _wizard_state != null and bool(_wizard_state.get("active")):
		_mode_id = str(_wizard_state.get("mode_id"))
		_profile_name = PROFILE_IDENTITY.normalize_pharmacist_name(
			str(_wizard_state.get("pharmacist_name")))
		_character_id = CHARACTER_CATALOG.resolve_character_id(
			str(_wizard_state.get("character_id")))
		var requested_tier := str(_wizard_state.get("difficulty_tier"))
		if _tier_index(requested_tier) >= 0:
			_active_tier_id = requested_tier
			if str(_career_progression.call("get_active_difficulty")) != requested_tier:
				_career_progression.call("set_active_difficulty", requested_tier)
		var wizard_statuses: Array = _career_progression.call(
			"get_pharmacy_progression_status", _active_tier_id)
		var requested_facility := str(_wizard_state.get("facility_id"))
		if _status_is_selectable(requested_facility, wizard_statuses):
			_selected_facility_id = requested_facility
		else:
			_selected_facility_id = _highest_unlocked_facility_id(wizard_statuses)
		_wizard_step = clampi(int(_wizard_state.get("current_step")), 2, 5)
	else:
		# Direct-to-shift callers keep the flagship command hub; the career wizard
		# begins at step 02 after the first page creates its named save slot.
		_wizard_step = 5
	if _wizard_state != null and _wizard_state.has_method("set_profile"):
		_wizard_state.call("set_profile", _profile_name, _character_id)
	if _wizard_state != null and _wizard_state.has_method("set_difficulty"):
		_wizard_state.call("set_difficulty", _active_tier_id)
	if _wizard_state != null and _wizard_state.has_method("set_facility"):
		_wizard_state.call("set_facility", _selected_facility_id)


func _build_screen() -> void:
	var margin := MarginContainer.new()
	margin.name = "ScreenMargin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	_layout_root = VBoxContainer.new()
	_layout_root.name = "LayoutRoot"
	_layout_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_layout_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_layout_root.add_theme_constant_override("separation", 11)
	margin.add_child(_layout_root)

	_build_header()
	_build_main_zones()
	_build_footer()


func _build_header() -> void:
	_header_row = HBoxContainer.new()
	_header_row.name = "HeaderRow"
	_header_row.custom_minimum_size.y = 66.0
	_header_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_row.add_theme_constant_override("separation", 16)
	_layout_root.add_child(_header_row)

	var title_cluster := VBoxContainer.new()
	title_cluster.name = "TitleCluster"
	title_cluster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_cluster.custom_minimum_size.x = 300.0
	title_cluster.add_theme_constant_override("separation", 0)
	_header_row.add_child(title_cluster)
	var eyebrow := _make_label("NEW GAME  •  FINAL SHIFT CONFIGURATION", 11, EMERALD)
	eyebrow.name = "Eyebrow"
	eyebrow.custom_minimum_size = Vector2(320.0, 18.0)
	title_cluster.add_child(eyebrow)
	var title := _make_label("BUILD YOUR SHIFT", 28, PAPER)
	title.name = "Title"
	title.custom_minimum_size = Vector2(300.0, 36.0)
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color.WHITE)
	title_cluster.add_child(title)

	_header_cluster = HBoxContainer.new()
	_header_cluster.name = "HeaderCluster"
	_header_cluster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_cluster.alignment = BoxContainer.ALIGNMENT_END
	_header_cluster.add_theme_constant_override("separation", 12)
	_header_row.add_child(_header_cluster)

	var status_pill := PanelContainer.new()
	status_pill.name = "CareerStatusPill"
	status_pill.custom_minimum_size = Vector2(374.0, 46.0)
	status_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status_pill.add_theme_stylebox_override("panel", _style_box(
		Color(0.025, 0.075, 0.058, 0.96), Color(0.31, 0.62, 0.46, 0.48), 1, 8, 8.0, 8.0, 4.0, 4.0))
	var status_row := HBoxContainer.new()
	status_row.name = "StatusRow"
	status_row.add_theme_constant_override("separation", 9)
	status_pill.add_child(status_row)
	var avatar_frame := PanelContainer.new()
	avatar_frame.name = "HeaderAvatarFrame"
	avatar_frame.custom_minimum_size = Vector2(38.0, 38.0)
	avatar_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	avatar_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var avatar_style := _style_box(Color(0.07, 0.14, 0.11, 1.0), GOLD, 1, 5)
	avatar_frame.add_theme_stylebox_override("panel", avatar_style)
	status_row.add_child(avatar_frame)
	_header_avatar = TextureRect.new()
	_header_avatar.name = "ProfileAvatar"
	_header_avatar.custom_minimum_size = Vector2(34.0, 34.0)
	_header_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_header_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_header_avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar_frame.add_child(_header_avatar)
	_career_status_label = _make_label("CAREER MODE  •  PHARMACY STUDENT  •  0 XP", 10, PAPER)
	_career_status_label.name = "CareerStatusText"
	_career_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_career_status_label.custom_minimum_size.x = 250.0
	_career_status_label.clip_text = false
	status_row.add_child(_career_status_label)
	_header_cluster.add_child(status_pill)

	var wordmark := _make_label("PPS", 18, PAPER)
	wordmark.name = "PPSWordmark"
	wordmark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wordmark.custom_minimum_size = Vector2(86.0, 42.0)
	wordmark.size_flags_horizontal = Control.SIZE_SHRINK_END
	wordmark.add_theme_font_size_override("font_size", 18)
	_header_cluster.add_child(wordmark)


func _build_main_zones() -> void:
	var main_row := HBoxContainer.new()
	main_row.name = "MainZones"
	main_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_row.add_theme_constant_override("separation", 16)
	_layout_root.add_child(main_row)

	var left_zone := VBoxContainer.new()
	left_zone.name = "ConfigurationZone"
	left_zone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_zone.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_zone.size_flags_stretch_ratio = 1.78
	main_row.add_child(left_zone)
	_setup_grid = GridContainer.new()
	_setup_grid.name = "SetupGrid"
	_setup_grid.columns = 2
	_setup_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_setup_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_setup_grid.add_theme_constant_override("h_separation", 12)
	_setup_grid.add_theme_constant_override("v_separation", 12)
	left_zone.add_child(_setup_grid)

	var identity := _create_card("IdentityCard", 0, 258.0)
	_build_identity_card(identity.get_node("Content") as VBoxContainer)
	_setup_grid.add_child(identity)
	_cards.append(identity)

	var difficulty := _create_card("DifficultyCard", 1, 258.0)
	_build_difficulty_card(difficulty.get_node("Content") as VBoxContainer)
	_setup_grid.add_child(difficulty)
	_cards.append(difficulty)

	var facility := _create_card("FacilityCard", 2, 258.0)
	_build_facility_card(facility.get_node("Content") as VBoxContainer)
	_setup_grid.add_child(facility)
	_cards.append(facility)

	var dispatch := _create_card("DispatchCard", 3, 258.0)
	_build_dispatch_card(dispatch.get_node("Content") as VBoxContainer)
	_setup_grid.add_child(dispatch)
	_cards.append(dispatch)

	var right_zone := VBoxContainer.new()
	right_zone.name = "ShowcaseZone"
	right_zone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_zone.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_zone.size_flags_stretch_ratio = 1.0
	right_zone.add_theme_constant_override("separation", 10)
	main_row.add_child(right_zone)
	var preview := _create_card("PreviewFrame", 4, 0.0)
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_preview_card(preview.get_node("Content") as VBoxContainer)
	right_zone.add_child(preview)
	_start_button = _make_button("StartShift", "▶  START SHIFT  •  +%d XP" % _projected_shift_xp(),
		Vector2(0.0, 54.0), 14)
	_start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_button.add_theme_stylebox_override("normal", _style_box(
			Color(0.08, 0.32, 0.23, 0.98), GOLD, 2, 10))
	_start_button.add_theme_stylebox_override("hover", _style_box(
			Color(0.12, 0.48, 0.32, 1.0), Color(0.97, 0.82, 0.36, 1.0), 2, 10))
	_start_button.add_theme_stylebox_override("pressed", _style_box(
			Color(0.06, 0.25, 0.18, 1.0), GOLD, 2, 10))
	_start_button.add_theme_stylebox_override("focus", _style_box(
			Color(0.10, 0.39, 0.28, 1.0), GOLD, 3, 10))
	_start_button.add_theme_stylebox_override("disabled", _style_box(
			Color(0.07, 0.13, 0.10, 0.80), Color(0.34, 0.41, 0.34, 0.45), 1, 10))
	_start_button.pressed.connect(_on_start_shift_pressed)
	_start_button.focus_entered.connect(_set_active_card.bind(3))
	_start_button.add_child(_make_button_keycap())
	var start_accent := AccentBar.new()
	start_accent.name = "StartShiftAccent"
	start_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	start_accent.anchor_left = 0.0
	start_accent.anchor_right = 1.0
	start_accent.anchor_top = 0.0
	start_accent.anchor_bottom = 0.0
	start_accent.offset_left = 10.0
	start_accent.offset_right = -10.0
	start_accent.offset_top = 1.0
	start_accent.offset_bottom = 4.0
	_start_button.add_child(start_accent)
	right_zone.add_child(_start_button)
	_status_label = _make_label("READY TO DISPATCH", 9, EMERALD)
	_status_label.name = "LaunchStatus"
	_status_label.custom_minimum_size = Vector2(1.0, 18.0)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right_zone.add_child(_status_label)


func _build_footer() -> void:
	var footer := HBoxContainer.new()
	footer.name = "Footer"
	footer.custom_minimum_size.y = 42.0
	footer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_theme_constant_override("separation", 10)
	_layout_root.add_child(footer)
	var back := _make_button("Back", "‹  BACK", Vector2(104.0, 44.0), 11)
	back.add_theme_stylebox_override("normal", _style_box(
		Color(0.03, 0.07, 0.06, 0.90), Color(0.42, 0.57, 0.47, 0.46), 1, 8))
	back.add_theme_stylebox_override("hover", _style_box(
		Color(0.07, 0.14, 0.10, 0.98), GOLD, 1, 8))
	back.add_theme_stylebox_override("pressed", _style_box(
		Color(0.04, 0.09, 0.07, 1.0), GOLD, 1, 8))
	back.add_theme_stylebox_override("focus", _style_box(
		Color(0.04, 0.09, 0.07, 1.0), GOLD, 2, 8))
	back.add_theme_stylebox_override("disabled", _style_box(
		Color(0.03, 0.05, 0.04, 0.80), Color(0.30, 0.37, 0.32, 0.40), 1, 8))
	back.pressed.connect(_on_back_pressed)
	footer.add_child(back)
	footer.add_child(_make_keycap("[ARROWS]  NAVIGATE"))
	footer.add_child(_make_keycap("[ENTER]  START SHIFT"))
	footer.add_child(_make_keycap("[ESC]  BACK"))
	var footer_spacer := Control.new()
	footer_spacer.name = "FooterSpacer"
	footer_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(footer_spacer)


func _build_wizard_shell() -> void:
	_refresh_facility_statuses()
	var wizard_active := _wizard_state != null and bool(_wizard_state.get("wizard_open"))
	# Career creation uses a focused five-step contract surface over the hub;
	# direct Continue/results routes retain the live command hub and its preview.
	_layout_root.modulate = Color.WHITE
	_layout_root.mouse_filter = Control.MOUSE_FILTER_PASS
	var preview_viewport := find_child("PreviewViewport", true, false) as SubViewport
	if preview_viewport != null:
		preview_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED \
			if wizard_active else SubViewport.UPDATE_ALWAYS
	if wizard_active:
		_wizard_step = clampi(int(_wizard_state.get("current_step")), 2, 5)
	else:
		_wizard_step = 5

	_wizard_chrome = WIZARD_CHROME.new()
	_wizard_chrome.active_step = _wizard_step
	_wizard_chrome.dim_backdrop = 0.72 if wizard_active else 0.0
	_wizard_chrome.contract_data = _wizard_contract_values()
	add_child(_wizard_chrome)
	_wizard_chrome.z_index = 20
	_wizard_chrome.visible = wizard_active
	_wizard_page_host = _wizard_chrome.get("page_content") as VBoxContainer
	_build_wizard_page(false)
	if _wizard_state != null and _wizard_state.has_method("set_step"):
		_wizard_state.call("set_step", _wizard_step)


func _build_wizard_page(animate: bool = true) -> void:
	if not is_instance_valid(_wizard_page_host):
		return
	for child in _wizard_page_host.get_children():
		_wizard_page_host.remove_child(child)
		child.queue_free()
	_wizard_character_buttons.clear()
	_wizard_tier_buttons.clear()
	_wizard_facility_buttons.clear()
	_wizard_review_values.clear()
	_wizard_profile_edit = null
	_wizard_profile_caption = null
	_wizard_rule_summary = null
	_wizard_facility_note = null
	_wizard_sandbox_button = null
	_wizard_status_label = null
	_wizard_continue_button = null
	_wizard_review_portrait = null

	var step_titles := [
		"Name your career",
		"Set pharmacist identity",
		"Choose clinical difficulty",
		"Select a dispensary",
		"Review your career contract",
	]
	var step_copies := [
		"Choose Career Mode and name this independent save slot.",
		"Set the pharmacist name and portrait shown throughout your career.",
		"Every tier changes guidance and experience earned per shift.",
		"Choose an unlocked community pharmacy for the next shift.",
		"Confirm the live contract details before entering the pharmacy.",
	]
	var kicker := _make_wizard_label("STEP %02d OF 05  ·  CAREER SETUP" % _wizard_step, 8, EMERALD, 220.0, 14.0)
	kicker.name = "WizardStepKicker"
	_wizard_page_host.add_child(kicker)
	_wizard_step_title = _make_wizard_label(str(step_titles[_wizard_step - 1]), 21, PAPER, 320.0, 29.0)
	_wizard_step_title.name = "WizardStepTitle"
	_wizard_step_title.add_theme_font_size_override("font_size", 21)
	_wizard_page_host.add_child(_wizard_step_title)
	_wizard_step_copy = _make_wizard_label(str(step_copies[_wizard_step - 1]), 9, MUTED, 320.0, 28.0)
	_wizard_step_copy.name = "WizardStepDescription"
	_wizard_step_copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wizard_step_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wizard_page_host.add_child(_wizard_step_copy)

	var page_body := VBoxContainer.new()
	page_body.name = "WizardStepBody"
	page_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_body.add_theme_constant_override("separation", 8)
	page_body.mouse_filter = Control.MOUSE_FILTER_PASS
	_wizard_page_host.add_child(page_body)
	match _wizard_step:
		2:
			_build_wizard_identity_step(page_body)
		3:
			_build_wizard_difficulty_step(page_body)
		4:
			_build_wizard_facility_step(page_body)
		5:
			_build_wizard_review_step(page_body)
	_build_wizard_navigation()
	_refresh_wizard_contract_and_controls()
	if animate and not UI_SETTINGS.reduced_motion():
		_wizard_page_host.modulate.a = 0.0
		var tween := create_tween()
		tween.tween_property(_wizard_page_host, "modulate:a", 1.0, 0.16) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_wizard_page_host.modulate.a = 1.0


func _build_wizard_identity_step(body: VBoxContainer) -> void:
	var name_row := HBoxContainer.new()
	name_row.name = "WizardNameRow"
	name_row.custom_minimum_size.y = 48.0
	name_row.add_theme_constant_override("separation", 8)
	body.add_child(name_row)
	var prefix := PanelContainer.new()
	prefix.name = "WizardDoctorPrefix"
	prefix.custom_minimum_size = Vector2(64.0, 44.0)
	prefix.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prefix.add_theme_stylebox_override("panel", _style_box(
		Color(0.025, 0.10, 0.07, 0.96), Color(EMERALD.r, EMERALD.g, EMERALD.b, 0.45), 1, 8, 8.0, 8.0, 4.0, 4.0))
	name_row.add_child(prefix)
	var prefix_label := _make_wizard_label("DR.", 10, EMERALD, 42.0, 18.0)
	prefix_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prefix.add_child(prefix_label)
	_wizard_profile_edit = LineEdit.new()
	_wizard_profile_edit.name = "WizardPharmacistName"
	_wizard_profile_edit.placeholder_text = "Pharmacist name"
	_wizard_profile_edit.max_length = PROFILE_IDENTITY.MAX_PHARMACIST_NAME_LENGTH
	_wizard_profile_edit.text = _profile_name
	_wizard_profile_edit.custom_minimum_size = Vector2(250.0, 44.0)
	_wizard_profile_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wizard_profile_edit.clear_button_enabled = true
	_wizard_profile_edit.add_theme_font_size_override("font_size", 14)
	_wizard_profile_edit.add_theme_color_override("font_color", PAPER)
	_wizard_profile_edit.add_theme_color_override("font_placeholder_color", MUTED)
	_wizard_profile_edit.add_theme_color_override("caret_color", EMERALD)
	_wizard_profile_edit.add_theme_color_override("selection_color", Color(GOLD.r, GOLD.g, GOLD.b, 0.25))
	_wizard_profile_edit.add_theme_stylebox_override("normal", _style_box(
		Color(0.012, 0.032, 0.024, 0.98), Color(0.43, 0.58, 0.47, 0.54), 1, 8, 12.0, 12.0, 8.0, 8.0))
	_wizard_profile_edit.add_theme_stylebox_override("focus", _style_box(
		Color(0.016, 0.042, 0.03, 1.0), Color(EMERALD.r, EMERALD.g, EMERALD.b, 0.88), 1, 8, 12.0, 12.0, 8.0, 8.0))
	_wizard_profile_edit.add_theme_stylebox_override("read_only", _style_box(
		Color(0.012, 0.032, 0.024, 0.98), Color(0.43, 0.58, 0.47, 0.54), 1, 8, 12.0, 12.0, 8.0, 8.0))
	_wizard_profile_edit.text_changed.connect(_on_wizard_profile_name_changed)
	_wizard_profile_edit.focus_entered.connect(_set_active_card.bind(0))
	name_row.add_child(_wizard_profile_edit)

	var portrait_heading := _make_wizard_label("AVAILABLE GHANAIAN PHARMACISTS", 8, MUTED, 220.0, 14.0)
	portrait_heading.name = "WizardPortraitHeading"
	body.add_child(portrait_heading)
	var portraits := HBoxContainer.new()
	portraits.name = "WizardCharacterChoices"
	portraits.custom_minimum_size.y = 96.0
	portraits.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	portraits.add_theme_constant_override("separation", 10)
	body.add_child(portraits)
	for character in _characters:
		var character_id := str(character.get("character_id", ""))
		var choice := VBoxContainer.new()
		choice.name = "WizardCharacterChoice_%s" % character_id
		choice.custom_minimum_size = Vector2(86.0, 94.0)
		choice.add_theme_constant_override("separation", 2)
		portraits.add_child(choice)
		var portrait := Button.new()
		portrait.name = "WizardCharacter_%s" % character_id
		portrait.custom_minimum_size = Vector2(80.0, 72.0)
		portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		portrait.tooltip_text = str(character.get("display_name", character_id))
		portrait.pressed.connect(_on_character_pressed.bind(character_id))
		portrait.focus_entered.connect(_set_active_card.bind(0))
		portrait.add_theme_stylebox_override("normal", _style_box(
			Color(0.015, 0.035, 0.026, 0.96), Color(0.34, 0.51, 0.39, 0.46), 1, 9, 3.0, 3.0, 3.0, 3.0))
		portrait.add_theme_stylebox_override("hover", _style_box(
			Color(0.04, 0.12, 0.075, 1.0), Color(EMERALD.r, EMERALD.g, EMERALD.b, 0.75), 1, 9, 3.0, 3.0, 3.0, 3.0))
		portrait.add_theme_stylebox_override("pressed", _style_box(
			Color(0.05, 0.14, 0.09, 1.0), GOLD, 1, 9, 3.0, 3.0, 3.0, 3.0))
		portrait.add_theme_stylebox_override("focus", _style_box(
			Color(0.04, 0.12, 0.075, 1.0), Color(EMERALD.r, EMERALD.g, EMERALD.b, 0.75), 1, 9, 3.0, 3.0, 3.0, 3.0))
		portrait.add_theme_stylebox_override("disabled", _style_box(
			Color(0.015, 0.03, 0.025, 0.70), Color(0.26, 0.36, 0.29, 0.30), 1, 9, 3.0, 3.0, 3.0, 3.0))
		var image := TextureRect.new()
		image.name = "PortraitImage"
		image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		image.offset_left = 4.0
		image.offset_top = 4.0
		image.offset_right = -4.0
		image.offset_bottom = -4.0
		image.texture = CHARACTER_CATALOG.portrait_texture_for_id(character_id)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.add_child(image)
		var selection_pill := _make_wizard_selection_pill("SelectionPill")
		selection_pill.anchor_left = 0.0
		selection_pill.anchor_right = 0.0
		selection_pill.anchor_top = 0.5
		selection_pill.anchor_bottom = 0.5
		selection_pill.offset_left = 3.0
		selection_pill.offset_right = 7.0
		selection_pill.offset_top = -17.0
		selection_pill.offset_bottom = 17.0
		portrait.add_child(selection_pill)
		choice.add_child(portrait)
		var caption := _make_wizard_label(str(character.get("display_name", character_id)).to_upper(),
			7, MUTED, 84.0, 14.0)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.clip_text = true
		choice.add_child(caption)
		_wizard_character_buttons[character_id] = portrait
	_wizard_profile_caption = _make_wizard_label("", 9, EMERALD, 200.0, 16.0)
	_wizard_profile_caption.name = "WizardProfileCaption"
	body.add_child(_wizard_profile_caption)


func _build_wizard_difficulty_step(body: VBoxContainer) -> void:
	var current := _make_wizard_info_panel("CurrentClinicalTier", "CURRENT CONTRACT TIER")
	current.custom_minimum_size.y = 54.0
	var current_row := HBoxContainer.new()
	current_row.add_theme_constant_override("separation", 8)
	(current.get_node("InfoContent") as VBoxContainer).add_child(current_row)
	var current_value := _make_wizard_label("", 11, PAPER, 180.0, 18.0)
	current_value.name = "CurrentTierValue"
	current_value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	current_row.add_child(current_value)
	var current_xp := _make_wizard_label("", 9, GOLD, 88.0, 18.0)
	current_xp.name = "CurrentTierXP"
	current_xp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	current_row.add_child(current_xp)
	_wizard_review_values["current_tier"] = current_value
	_wizard_review_values["current_xp"] = current_xp
	body.add_child(current)

	var grid := GridContainer.new()
	grid.name = "WizardTierChoices"
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	body.add_child(grid)
	for tier in _tiers:
		var tier_id := str(tier.get("id", ""))
		var tier_label := str(tier.get("label", tier_id)).to_upper()
		var multiplier := float(tier.get("xp_multiplier", tier.get("xp_mult", 1.0)))
		var option := _make_wizard_selector_button("WizardTier_%s" % tier_id,
			tier_label, "%.1f× XP" % multiplier, Vector2(0.0, 70.0))
		option.tooltip_text = str(tier.get("rule_summary", tier_label))
		option.pressed.connect(_on_tier_pressed.bind(tier_id))
		option.focus_entered.connect(_set_active_card.bind(1))
		_wizard_tier_buttons[tier_id] = option
		grid.add_child(option)
	var rule_panel := _make_wizard_info_panel("TierInsightPanel", "TIER RULE SUMMARY")
	rule_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_wizard_rule_summary = _make_wizard_label("", 8, MUTED, 240.0, 34.0)
	_wizard_rule_summary.name = "WizardTierRuleSummary"
	_wizard_rule_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wizard_rule_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wizard_rule_summary.size_flags_vertical = Control.SIZE_EXPAND_FILL
	(rule_panel.get_node("InfoContent") as VBoxContainer).add_child(_wizard_rule_summary)
	body.add_child(rule_panel)


func _build_wizard_facility_step(body: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.name = "WizardFacilityChoices"
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	body.add_child(grid)
	for status in _facility_statuses:
		var facility_id := str(status.get("id", ""))
		var facility_name := str(status.get("name", facility_id)).to_upper()
		var unlocked := bool(status.get("unlocked", false)) and bool(status.get("scene_available", false))
		var gate_copy := str(status.get("subtitle", "LOCKED UNTIL CAREER GATE"))
		if unlocked:
			gate_copy = "UNLOCKED  ·  SCENE READY"
		var option := _make_wizard_selector_button("WizardFacility_%s" % facility_id,
			facility_name, gate_copy, Vector2(0.0, 80.0))
		option.tooltip_text = str(status.get("scene_path", ""))
		option.pressed.connect(_on_wizard_facility_selected.bind(facility_id))
		option.focus_entered.connect(_set_active_card.bind(2))
		_wizard_facility_buttons[facility_id] = option
		grid.add_child(option)
	if OS.is_debug_build():
		_wizard_sandbox_button = _make_wizard_button("WizardSandboxOverride",
			"SANDBOX OVERRIDE: OFF", Vector2(250.0, 44.0), 9)
		_wizard_sandbox_button.toggle_mode = true
		_wizard_sandbox_button.visible = true
		_wizard_sandbox_button.disabled = false
		_wizard_sandbox_button.pressed.connect(_on_wizard_sandbox_pressed)
		_wizard_sandbox_button.focus_entered.connect(_set_active_card.bind(2))
		body.add_child(_wizard_sandbox_button)
	_wizard_facility_note = _make_wizard_label("", 8, MUTED, 240.0, 28.0)
	_wizard_facility_note.name = "WizardFacilityGuidance"
	_wizard_facility_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wizard_facility_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_wizard_facility_note)


func _build_wizard_review_step(body: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.name = "CareerContractReviewGrid"
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	for item in [
		["mode", "01 · PRACTICE MODE"],
		["identity", "02 · PHARMACIST"],
		["difficulty", "03 · CLINICAL TIER"],
		["facility", "04 · DISPENSARY"],
	]:
		var card := _make_wizard_info_panel("Review_%s" % str(item[0]), str(item[1]))
		card.custom_minimum_size = Vector2(0.0, 72.0)
		var value := _make_wizard_label("", 10, PAPER, 170.0, 20.0)
		value.name = "ReviewValue_%s" % str(item[0])
		value.clip_text = true
		(card.get_node("InfoContent") as VBoxContainer).add_child(value)
		_wizard_review_values[str(item[0])] = value
		grid.add_child(card)
	var scene_copy := _make_wizard_label("", 8, MUTED, 240.0, 20.0)
	scene_copy.name = "ReviewScenePath"
	scene_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scene_copy.clip_text = true
	_wizard_review_values["scene_path"] = scene_copy
	body.add_child(scene_copy)
	var assurance := _make_wizard_label(
		"BLIND FIVE-PATIENT QUEUE  ·  CAREER CREDIT  ·  LIVE CONTRACT SAVED BEFORE LAUNCH",
		8, EMERALD, 300.0, 18.0)
	assurance.name = "ReviewAssurance"
	assurance.clip_text = true
	body.add_child(assurance)


func _build_wizard_navigation() -> void:
	var navigation := HBoxContainer.new()
	navigation.name = "WizardNavigation"
	navigation.custom_minimum_size.y = 50.0
	navigation.add_theme_constant_override("separation", 10)
	var back := _make_wizard_button("WizardBack", "‹  BACK", Vector2(112.0, 46.0), 10)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(_on_wizard_back_pressed)
	navigation.add_child(back)
	var spacer := Control.new()
	spacer.name = "WizardNavSpacer"
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	navigation.add_child(spacer)
	_wizard_status_label = _make_wizard_label("", 8, MUTED, 110.0, 18.0)
	_wizard_status_label.name = "WizardLaunchStatus"
	_wizard_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wizard_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	navigation.add_child(_wizard_status_label)
	var is_launch_step := _wizard_step == 5
	_wizard_continue_button = _make_wizard_button(
		"WizardStartShift" if is_launch_step else "WizardContinue",
		"START CAREER SHIFT  ›" if is_launch_step else "CONTINUE  ›",
		Vector2(222.0, 48.0), 10)
	_wizard_continue_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	if is_launch_step:
		_wizard_continue_button.pressed.connect(_on_start_shift_pressed)
	else:
		_wizard_continue_button.pressed.connect(_on_wizard_continue_pressed)
	if is_launch_step:
		_wizard_continue_button.add_theme_stylebox_override("normal", _style_box(
			Color(0.06, 0.26, 0.18, 0.98), GOLD, 1, 10, 12.0, 12.0, 7.0, 7.0))
		_wizard_continue_button.add_theme_stylebox_override("hover", _style_box(
			Color(0.09, 0.38, 0.25, 1.0), GOLD, 2, 10, 12.0, 12.0, 7.0, 7.0))
		_wizard_continue_button.add_theme_stylebox_override("pressed", _style_box(
			Color(0.04, 0.20, 0.14, 1.0), GOLD, 2, 10, 12.0, 12.0, 7.0, 7.0))
		_wizard_continue_button.add_theme_stylebox_override("focus", _style_box(
			Color(0.08, 0.32, 0.22, 1.0), GOLD, 2, 10, 12.0, 12.0, 7.0, 7.0))
	navigation.add_child(_wizard_continue_button)
	_wizard_page_host.add_child(navigation)


func _make_wizard_selector_button(node_name: String, title: String, detail: String,
		minimum_size: Vector2) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = ""
	button.custom_minimum_size = minimum_size
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_stylebox_override("normal", _style_box(
		Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 0, 0, 14.0, 30.0, 5.0, 5.0))
	button.add_theme_stylebox_override("hover", _style_box(
		Color(0.025, 0.075, 0.05, 0.48), Color(0.0, 0.0, 0.0, 0.0), 0, 0, 14.0, 30.0, 5.0, 5.0))
	button.add_theme_stylebox_override("pressed", _style_box(
		Color(0.04, 0.11, 0.07, 0.58), Color(0.0, 0.0, 0.0, 0.0), 0, 0, 14.0, 30.0, 5.0, 5.0))
	button.add_theme_stylebox_override("focus", _style_box(
		Color(0.025, 0.075, 0.05, 0.48), Color(0.0, 0.0, 0.0, 0.0), 0, 0, 14.0, 30.0, 5.0, 5.0))
	button.add_theme_stylebox_override("disabled", _style_box(
		Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 0, 0, 14.0, 30.0, 5.0, 5.0))
	var copy := VBoxContainer.new()
	copy.name = "OptionCopy"
	copy.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	copy.offset_left = 18.0
	copy.offset_right = -32.0
	copy.offset_top = 8.0
	copy.offset_bottom = -8.0
	copy.add_theme_constant_override("separation", 2)
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title_label := _make_wizard_label(title, 10, PAPER, 130.0, 18.0)
	title_label.name = "OptionTitle"
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.clip_text = true
	copy.add_child(title_label)
	var detail_label := _make_wizard_label(detail, 7, MUTED, 130.0, 15.0)
	detail_label.name = "OptionDetail"
	detail_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_label.clip_text = true
	copy.add_child(detail_label)
	button.add_child(copy)
	var pill := _make_wizard_selection_pill("SelectionPill")
	pill.anchor_left = 0.0
	pill.anchor_right = 0.0
	pill.anchor_top = 0.5
	pill.anchor_bottom = 0.5
	pill.offset_left = 7.0
	pill.offset_right = 11.0
	pill.offset_top = -17.0
	pill.offset_bottom = 17.0
	button.add_child(pill)
	var chevron := _make_wizard_label("›", 18, MUTED, 14.0, 24.0)
	chevron.name = "Chevron"
	chevron.anchor_left = 1.0
	chevron.anchor_right = 1.0
	chevron.anchor_top = 0.5
	chevron.anchor_bottom = 0.5
	chevron.offset_left = -25.0
	chevron.offset_right = -8.0
	chevron.offset_top = -13.0
	chevron.offset_bottom = 13.0
	chevron.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_child(chevron)
	return button


func _make_wizard_selection_pill(pill_name: String) -> Panel:
	var pill := Panel.new()
	pill.name = pill_name
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#E0BA42")
	style.set_border_width_all(0)
	style.set_corner_radius_all(2)
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	pill.add_theme_stylebox_override("panel", style)
	return pill


func _make_wizard_info_panel(panel_name: String, heading: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = panel_name
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _style_box(
		Color(0.016, 0.05, 0.037, 0.94), Color(0.29, 0.47, 0.36, 0.42), 1, 9, 10.0, 10.0, 7.0, 7.0))
	var content := VBoxContainer.new()
	content.name = "InfoContent"
	content.add_theme_constant_override("separation", 3)
	panel.add_child(content)
	var heading_label := _make_wizard_label(heading, 7, MUTED, 160.0, 12.0)
	heading_label.name = "InfoHeading"
	content.add_child(heading_label)
	# The primary value label is added by the caller after this heading.
	return panel


func _make_wizard_button(node_name: String, text: String, minimum_size: Vector2,
		font_size: int) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = minimum_size
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.clip_text = true
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", PAPER)
	button.add_theme_color_override("font_hover_color", GOLD)
	button.add_theme_color_override("font_pressed_color", GOLD)
	button.add_theme_color_override("font_focus_color", GOLD)
	button.add_theme_color_override("font_disabled_color", MUTED)
	button.add_theme_stylebox_override("normal", _style_box(
		Color(0.025, 0.075, 0.052, 0.94), Color(0.31, 0.50, 0.38, 0.52), 1, 8, 9.0, 9.0, 5.0, 5.0))
	button.add_theme_stylebox_override("hover", _style_box(
		Color(0.05, 0.14, 0.09, 0.98), Color(0.32, 0.63, 0.43, 0.76), 1, 8, 9.0, 9.0, 5.0, 5.0))
	button.add_theme_stylebox_override("pressed", _style_box(
		Color(0.06, 0.18, 0.12, 1.0), EMERALD, 1, 8, 9.0, 9.0, 5.0, 5.0))
	button.add_theme_stylebox_override("focus", _style_box(
		Color(0.05, 0.14, 0.09, 0.98), EMERALD, 1, 8, 9.0, 9.0, 5.0, 5.0))
	button.add_theme_stylebox_override("disabled", _style_box(
		Color(0.02, 0.04, 0.032, 0.72), Color(0.28, 0.37, 0.31, 0.32), 1, 8, 9.0, 9.0, 5.0, 5.0))
	return button


func _make_wizard_label(text: String, font_size: int, color: Color,
		minimum_width: float = 1.0, minimum_height: float = 16.0) -> Label:
	var label := _make_label(text, font_size, color)
	label.custom_minimum_size = Vector2(minimum_width, minimum_height)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	return label


func _set_wizard_option_selected(button: Button, selected: bool) -> void:
	if not is_instance_valid(button):
		return
	var title_label := button.find_child("OptionTitle", true, false) as Label
	var detail_label := button.find_child("OptionDetail", true, false) as Label
	var pill := button.find_child("SelectionPill", true, false) as Control
	var chevron := button.find_child("Chevron", true, false) as Label
	if is_instance_valid(title_label):
		title_label.add_theme_color_override("font_color", GOLD if selected else PAPER)
	if is_instance_valid(detail_label):
		detail_label.add_theme_color_override("font_color", EMERALD if selected else MUTED)
	if is_instance_valid(pill):
		pill.visible = selected
	if is_instance_valid(chevron):
		chevron.add_theme_color_override("font_color", GOLD if selected else MUTED)
	button.set_meta("wizard_selected", selected)


func _refresh_wizard_contract_and_controls() -> void:
	if not is_instance_valid(_wizard_chrome):
		return
	var tier: Dictionary = _career_progression.call("get_tier_definition", _active_tier_id)
	var tier_label := str(tier.get("label", _active_tier_id)).to_upper()
	var multiplier := float(tier.get("xp_multiplier", tier.get("xp_mult", 1.0)))
	var facility := _selected_facility_status()
	var facility_name := str(facility.get("name", "DADMUM PHARMACY")).to_upper()
	var facility_note := "STARTER FACILITY · OPEN" if _selected_facility_id == "dadmum_pharmacy" \
		else ("UNLOCKED · SCENE READY" if bool(facility.get("unlocked", false)) else "CAREER GATE REQUIRED")
	if _sandbox_active:
		facility_note = "DEBUG SANDBOX · UNLOCKED"
	var slots := _load_slots()
	var slot_name := "My First Career"
	if _wizard_state != null and bool(_wizard_state.get("active")):
		slot_name = str(_wizard_state.get("slot_name"))
		if slot_name.strip_edges().is_empty():
			slot_name = "My First Career"
	elif not slots.is_empty() and slots.back() is Dictionary:
		slot_name = str((slots.back() as Dictionary).get("name", slot_name))
	var insight := ""
	match _wizard_step:
		2:
			insight = "Choose a pharmacist portrait and name. The live dossier and saved profile update together."
		3:
			insight = "%s  ·  %.1f× XP. Higher tiers reduce prompts and expand the clinical challenge." % [
				str(tier.get("rule_summary", "Select the tier that fits your practice.")), multiplier]
		4:
			insight = "%s. Later pharmacies unlock through qualifying shifts and tier progression." % \
				str(facility.get("subtitle", "Dadmum Pharmacy is the always-open starter facility."))
		5:
			insight = "Your contract launches a blind five-patient shift at the selected pharmacy. Career tier and facility are saved before entry."
		_:
			insight = "Build a focused pharmacy career contract one choice at a time."
	var contract := {
		"mode_id": _mode_id,
		"slot_name": slot_name,
		"pharmacist_name": _profile_name,
		"character_id": _character_id,
		"difficulty_tier": _active_tier_id,
		"tier_label": tier_label,
		"xp_multiplier": multiplier,
		"facility_id": _selected_facility_id,
		"facility_name": facility_name,
		"facility_note": facility_note,
		"step": _wizard_step,
		"insight": insight,
	}
	if _wizard_state != null:
		if _wizard_state.has_method("set_profile"):
			_wizard_state.call("set_profile", _profile_name, _character_id)
		if _wizard_state.has_method("set_difficulty"):
			_wizard_state.call("set_difficulty", _active_tier_id)
		if _wizard_state.has_method("set_facility"):
			_wizard_state.call("set_facility", _selected_facility_id)
	_wizard_chrome.call("set_active_step", _wizard_step)
	_wizard_chrome.call("set_contract", contract)
	if is_instance_valid(_wizard_profile_edit) and not _wizard_profile_edit.has_focus():
		_wizard_profile_edit.text = _profile_name
	if is_instance_valid(_wizard_profile_caption):
		var character := CHARACTER_CATALOG.character_for_id(_character_id)
		_wizard_profile_caption.text = str(character.get("display_name", "PHARMACIST")).to_upper()
	for character_id in _wizard_character_buttons:
		var portrait := _wizard_character_buttons[character_id] as Button
		var selected := str(character_id) == _character_id
		portrait.set_pressed_no_signal(selected)
		portrait.add_theme_stylebox_override("normal", _style_box(
			Color(0.035, 0.12, 0.075, 1.0) if selected else Color(0.015, 0.035, 0.026, 0.96),
			GOLD if selected else Color(0.34, 0.51, 0.39, 0.46), 1 if not selected else 2, 9, 3.0, 3.0, 3.0, 3.0))
		var selection_pill := portrait.find_child("SelectionPill", true, false) as Control
		if selection_pill != null:
			selection_pill.visible = selected
	for tier_id in _wizard_tier_buttons:
		_set_wizard_option_selected(_wizard_tier_buttons[tier_id] as Button,
			str(tier_id) == _active_tier_id)
	if _wizard_review_values.has("current_tier"):
		(_wizard_review_values["current_tier"] as Label).text = tier_label
		(_wizard_review_values["current_xp"] as Label).text = "%.1f× XP" % multiplier
	if is_instance_valid(_wizard_rule_summary):
		_wizard_rule_summary.text = _clip_summary(str(tier.get("rule_summary", "")), 130)
	for facility_id in _wizard_facility_buttons:
		var option := _wizard_facility_buttons[facility_id] as Button
		var status := _facility_status_for_id(str(facility_id))
		var unlocked := bool(status.get("unlocked", false)) and bool(status.get("scene_available", false))
		option.disabled = not unlocked
		option.focus_mode = Control.FOCUS_ALL if unlocked else Control.FOCUS_NONE
		var detail := option.find_child("OptionDetail", true, false) as Label
		if detail != null:
			detail.text = "DEBUG SANDBOX · UNLOCKED" if _sandbox_active and unlocked else (
				"UNLOCKED · SCENE READY" if unlocked else str(status.get("subtitle", "LOCKED")))
			detail.add_theme_color_override("font_color", MUTED if not unlocked else EMERALD)
		_set_wizard_option_selected(option, str(facility_id) == _selected_facility_id)
	if is_instance_valid(_wizard_facility_note):
		_wizard_facility_note.text = "SANDBOX IS A DEBUG-ONLY OVERRIDE." if _sandbox_active else \
			"Choose an unlocked pharmacy now; locked facilities open through tier and shift progression."
	if is_instance_valid(_wizard_sandbox_button):
		_wizard_sandbox_button.set_pressed_no_signal(_sandbox_active)
		_wizard_sandbox_button.text = "SANDBOX OVERRIDE: ON" if _sandbox_active else "SANDBOX OVERRIDE: OFF"
	if _wizard_review_values.has("mode"):
		(_wizard_review_values["mode"] as Label).text = "CAREER MODE" if _mode_id == "career" else "LOCUM MODE"
		(_wizard_review_values["identity"] as Label).text = PROFILE_IDENTITY.display_pharmacist_name(_profile_name)
		(_wizard_review_values["difficulty"] as Label).text = "%s  ·  %.1f× XP" % [tier_label, multiplier]
		(_wizard_review_values["facility"] as Label).text = facility_name
		var scene_copy := _wizard_review_values["scene_path"] as Label
		scene_copy.text = "ENTRY SCENE  ·  %s" % str(facility.get("scene_path", ""))
		scene_copy.tooltip_text = str(facility.get("scene_path", ""))
	if is_instance_valid(_wizard_review_portrait):
		_wizard_review_portrait.texture = CHARACTER_CATALOG.portrait_texture_for_id(_character_id)
	if is_instance_valid(_wizard_continue_button):
		var is_launch_step := _wizard_step == 5
		_wizard_continue_button.disabled = is_launch_step and (
			_start_button == null or _start_button.disabled or _starting)
		if not is_launch_step:
			_wizard_continue_button.text = "CONTINUE  ›"
		if _wizard_status_label != null:
			_wizard_status_label.text = "READY TO DISPATCH" if is_launch_step and not _wizard_continue_button.disabled else (
				"SELECT AN AVAILABLE PHARMACY" if is_launch_step else "CONTRACT UPDATES LIVE")
			_wizard_status_label.add_theme_color_override("font_color",
				EMERALD if not _wizard_continue_button.disabled else GOLD)


func _wizard_contract_values() -> Dictionary:
	var tier: Dictionary = _career_progression.call("get_tier_definition", _active_tier_id)
	var facility := _selected_facility_status()
	var slot_name := "My First Career"
	if _wizard_state != null and bool(_wizard_state.get("active")):
		slot_name = str(_wizard_state.get("slot_name"))
	return {
		"mode_id": _mode_id,
		"slot_name": slot_name,
		"pharmacist_name": _profile_name,
		"character_id": _character_id,
		"difficulty_tier": _active_tier_id,
		"tier_label": str(tier.get("label", _active_tier_id)).to_upper(),
		"xp_multiplier": float(tier.get("xp_multiplier", tier.get("xp_mult", 1.0))),
		"facility_id": _selected_facility_id,
		"facility_name": str(facility.get("name", "DADMUM PHARMACY")),
		"facility_note": "STARTER FACILITY · OPEN",
		"step": _wizard_step,
		"insight": "Build a focused pharmacy career contract one choice at a time.",
	}


func _facility_status_for_id(facility_id: String) -> Dictionary:
	for status in _facility_statuses:
		if str(status.get("id", "")) == facility_id:
			return status
	return {}


func _on_wizard_profile_name_changed(value: String) -> void:
	if _normalizing_name:
		return
	var cleaned := _strip_name_title(value)
	if cleaned.length() > PROFILE_IDENTITY.MAX_PHARMACIST_NAME_LENGTH:
		cleaned = cleaned.substr(0, PROFILE_IDENTITY.MAX_PHARMACIST_NAME_LENGTH)
	if cleaned != value:
		_normalizing_name = true
		_wizard_profile_edit.text = cleaned
		_wizard_profile_edit.caret_column = mini(cleaned.length(), _wizard_profile_edit.caret_column)
		_normalizing_name = false
	_profile_name = PROFILE_IDENTITY.normalize_pharmacist_name(cleaned)
	if is_instance_valid(_name_edit):
		_name_edit.text = cleaned
		_name_edit.caret_column = mini(cleaned.length(), _name_edit.caret_column)
	if _wizard_state != null and _wizard_state.has_method("set_profile"):
		_wizard_state.call("set_profile", _profile_name, _character_id)
	_refresh_identity()
	_save_profile_identity()
	_refresh_wizard_contract_and_controls()


func _on_wizard_facility_selected(facility_id: String) -> void:
	for index in range(_facility_statuses.size()):
		if str(_facility_statuses[index].get("id", "")) == facility_id:
			_on_pharmacy_pressed(index)
			return


func _on_wizard_sandbox_pressed() -> void:
	if is_instance_valid(_wizard_sandbox_button):
		_on_sandbox_toggled(_wizard_sandbox_button.button_pressed)


func _on_wizard_continue_pressed() -> void:
	if _wizard_step >= 5:
		_on_start_shift_pressed()
		return
	if _wizard_step == 2:
		if not _save_profile_identity():
			return
	if _wizard_step == 4:
		var status := _selected_facility_status()
		if status.is_empty() or not bool(status.get("unlocked", false)) \
				or not bool(status.get("scene_available", false)):
			_set_status("SELECT AN UNLOCKED PHARMACY BEFORE CONTINUING", false)
			_refresh_wizard_contract_and_controls()
			return
	_set_wizard_step(_wizard_step + 1, true)


func _set_wizard_step(step_number: int, animate: bool = true) -> void:
	_wizard_step = clampi(step_number, 2, 5)
	if _wizard_state != null and _wizard_state.has_method("set_step"):
		_wizard_state.call("set_step", _wizard_step)
	_build_wizard_page(animate)
	_refresh_all()
	if _wizard_step == 2 and is_instance_valid(_wizard_profile_edit):
		_wizard_profile_edit.grab_focus()
	elif _wizard_step == 3 and _wizard_tier_buttons.has(_active_tier_id):
		(_wizard_tier_buttons[_active_tier_id] as Button).grab_focus()
	elif _wizard_step == 4 and _wizard_facility_buttons.has(_selected_facility_id):
		var selected := _wizard_facility_buttons[_selected_facility_id] as Button
		if not selected.disabled:
			selected.grab_focus()
	elif _wizard_step == 5 and is_instance_valid(_wizard_continue_button) \
				and not _wizard_continue_button.disabled:
		_wizard_continue_button.grab_focus()


func _on_wizard_back_pressed() -> void:
	if _starting:
		return
	if _wizard_step > 2:
		_set_wizard_step(_wizard_step - 1, true)
		return
	if _wizard_state != null and bool(_wizard_state.get("wizard_open")) \
			and _wizard_state.has_method("set_step"):
		_wizard_state.call("set_step", 1)
	await MENU_STYLE.transition_to(get_tree(), NEW_GAME)


func _create_card(card_name: String, card_index: int, minimum_height: float) -> Control:
	var card := Control.new()
	card.name = card_name
	card.custom_minimum_size = Vector2(0.0, minimum_height)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	if card_index >= 0 and card_index < 4:
		card.mouse_entered.connect(_set_active_card.bind(card_index))
	card.set_meta("card_index", card_index)

	var plate := Panel.new()
	plate.name = "Plate"
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", _style_box(
		CARD_COLOR, Color(0.48, 0.64, 0.53, 0.34), 1, 12))
	card.add_child(plate)

	var content := VBoxContainer.new()
	content.name = "Content"
	content.anchor_left = 0.0
	content.anchor_right = 1.0
	content.anchor_top = 0.0
	content.anchor_bottom = 1.0
	content.offset_left = 15.0
	content.offset_right = -15.0
	content.offset_top = 12.0
	content.offset_bottom = -12.0
	content.add_theme_constant_override("separation", 5)
	card.add_child(content)

	var accent := AccentBar.new()
	accent.name = "TopAccent"
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	accent.anchor_left = 0.0
	accent.anchor_right = 1.0
	accent.anchor_top = 0.0
	accent.anchor_bottom = 0.0
	accent.offset_top = 0.0
	accent.offset_bottom = 3.0
	card.add_child(accent)

	var focus_accent := ColorRect.new()
	focus_accent.name = "FocusAccent"
	focus_accent.color = GOLD
	focus_accent.anchor_left = 0.0
	focus_accent.anchor_right = 0.0
	focus_accent.anchor_top = 0.30
	focus_accent.anchor_bottom = 0.70
	focus_accent.offset_left = 0.0
	focus_accent.offset_right = 4.0
	focus_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_accent.visible = card_index == _active_card_index
	card.add_child(focus_accent)

	return card


func _build_identity_card(content: VBoxContainer) -> void:
	_build_card_header(content, 1, "PHARMACIST IDENTITY", "identity",
		"SYNCED WITH PROFILE", EMERALD, 112.0)
	var name_row := HBoxContainer.new()
	name_row.name = "NameRow"
	name_row.add_theme_constant_override("separation", 7)
	content.add_child(name_row)
	var prefix := _make_pill("DoctorPrefix", "Dr.", PAPER,
		Color(0.04, 0.19, 0.13, 0.98), Color(0.34, 0.72, 0.51, 0.82), 45.0)
	prefix.custom_minimum_size.y = 44.0
	name_row.add_child(prefix)
	_name_edit = LineEdit.new()
	_name_edit.name = "PharmacistName"
	_name_edit.placeholder_text = "Enter pharmacist name"
	_name_edit.max_length = PROFILE_IDENTITY.MAX_PHARMACIST_NAME_LENGTH
	_name_edit.custom_minimum_size = Vector2(120.0, 44.0)
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.text = _profile_name
	_name_edit.clear_button_enabled = true
	_name_edit.add_theme_font_size_override("font_size", 14)
	_name_edit.add_theme_color_override("font_color", PAPER)
	_name_edit.add_theme_color_override("font_placeholder_color", MUTED)
	_name_edit.add_theme_color_override("caret_color", EMERALD)
	_name_edit.add_theme_color_override("selection_color", Color(GOLD.r, GOLD.g, GOLD.b, 0.28))
	_name_edit.add_theme_stylebox_override("normal", _style_box(
		Color(0.015, 0.035, 0.030, 1.0), Color(0.80, 0.68, 0.32, 0.75), 1, 7))
	_name_edit.add_theme_stylebox_override("focus", _style_box(
		Color(0.02, 0.05, 0.04, 1.0), GOLD, 2, 7))
	_name_edit.add_theme_stylebox_override("read_only", _style_box(
		Color(0.015, 0.035, 0.030, 1.0), Color(0.80, 0.68, 0.32, 0.75), 1, 7))
	_name_edit.text_changed.connect(_on_name_changed)
	_name_edit.focus_entered.connect(_set_active_card.bind(0))
	_name_edit.focus_exited.connect(_save_profile_identity)
	_name_edit.text_submitted.connect(_on_name_submitted)
	name_row.add_child(_name_edit)

	var portrait_heading := _make_label("AVAILABLE GHANAIAN PHARMACISTS", 8, MUTED)
	portrait_heading.name = "PortraitHeading"
	portrait_heading.custom_minimum_size = Vector2(180.0, 14.0)
	content.add_child(portrait_heading)
	var portrait_scroll := ScrollContainer.new()
	portrait_scroll.name = "CharacterPortraitScroll"
	portrait_scroll.custom_minimum_size = Vector2(0.0, 72.0)
	portrait_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	portrait_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	portrait_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	portrait_scroll.add_theme_stylebox_override("panel", _style_box(
		Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 0, 0))
	content.add_child(portrait_scroll)
	var portraits := HBoxContainer.new()
	portraits.name = "CharacterPortraits"
	portraits.add_theme_constant_override("separation", 8)
	portrait_scroll.add_child(portraits)
	for character in _characters:
		var character_id := str(character.get("character_id", ""))
		var portrait := _make_button("Character_%s" % character_id, "",
			Vector2(68.0, 64.0), 9)
		portrait.toggle_mode = true
		portrait.tooltip_text = str(character.get("display_name", character_id))
		portrait.pressed.connect(_on_character_pressed.bind(character_id))
		portrait.focus_entered.connect(_set_active_card.bind(0))
		var portrait_texture := CHARACTER_CATALOG.portrait_texture_for_id(character_id)
		if portrait_texture != null:
			var image := TextureRect.new()
			image.name = "PortraitImage"
			image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			image.offset_left = 4.0
			image.offset_top = 4.0
			image.offset_right = -4.0
			image.offset_bottom = -4.0
			image.texture = portrait_texture
			image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			image.mouse_filter = Control.MOUSE_FILTER_IGNORE
			portrait.add_child(image)
		_character_buttons[character_id] = portrait
		portraits.add_child(portrait)
	_character_caption = _make_label("", 9, MUTED)
	_character_caption.name = "CharacterCaption"
	_character_caption.custom_minimum_size = Vector2(150.0, 16.0)
	content.add_child(_character_caption)


func _build_difficulty_card(content: VBoxContainer) -> void:
	var header := _build_card_header(content, 2, "CLINICAL DIFFICULTY", "shield",
		"", GOLD, 0.0)
	var xp_pill := _make_pill("TierXPMultiplier", "0.8x XP", GOLD,
		Color(0.15, 0.12, 0.05, 0.94), Color(0.77, 0.63, 0.25, 0.65), 68.0)
	xp_pill.custom_minimum_size.y = 24.0
	header.add_child(xp_pill)
	_tier_xp_pill_label = xp_pill.get_node("PillText") as Label

	var stepper := HBoxContainer.new()
	stepper.name = "TierStepper"
	stepper.add_theme_constant_override("separation", 6)
	content.add_child(stepper)
	var previous := _make_button("TierPrevious", "‹", Vector2(44.0, 44.0), 15)
	previous.pressed.connect(_on_tier_step.bind(-1))
	previous.focus_entered.connect(_set_active_card.bind(1))
	stepper.add_child(previous)
	var current_pill := _make_pill("TierCurrent", "STUDENT", PAPER,
		Color(0.025, 0.07, 0.05, 0.98), Color(0.33, 0.66, 0.46, 0.62), 112.0)
	current_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	current_pill.custom_minimum_size.y = 44.0
	_tier_current_label = current_pill.get_node("PillText") as Label
	_tier_current_label.add_theme_font_size_override("font_size", 11)
	stepper.add_child(current_pill)
	var next := _make_button("TierNext", "›", Vector2(44.0, 44.0), 15)
	next.pressed.connect(_on_tier_step.bind(1))
	next.focus_entered.connect(_set_active_card.bind(1))
	stepper.add_child(next)

	var selector := HBoxContainer.new()
	selector.name = "TierButtons"
	selector.add_theme_constant_override("separation", 4)
	content.add_child(selector)
	for tier in _tiers:
		var tier_id := str(tier.get("id", ""))
		var tier_label := str(tier.get("label", tier_id)).to_upper()
		var button := _make_button("Tier_%s" % tier_id, tier_label,
			Vector2(42.0, 44.0), 7)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.tooltip_text = str(tier.get("rule_summary", tier_label))
		button.pressed.connect(_on_tier_pressed.bind(tier_id))
		button.focus_entered.connect(_set_active_card.bind(1))
		_tier_buttons[tier_id] = button
		selector.add_child(button)

	_tier_intensity = TierIntensityMeter.new()
	_tier_intensity.name = "TierIntensity"
	_tier_intensity.custom_minimum_size = Vector2(80.0, 14.0)
	_tier_intensity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tier_intensity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_tier_intensity)

	var slot_pill := _make_pill("TierSaveSlot", "NEW CAREER TIER", EMERALD,
		Color(0.02, 0.08, 0.055, 0.97), Color(0.25, 0.66, 0.43, 0.52), 142.0)
	slot_pill.custom_minimum_size.y = 22.0
	_tier_slot_pill_label = slot_pill.get_node("PillText") as Label
	content.add_child(slot_pill)
	_tier_rule_label = _make_label("", 9, MUTED)
	_tier_rule_label.name = "TierRuleSummary"
	_tier_rule_label.custom_minimum_size = Vector2(170.0, 26.0)
	_tier_rule_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tier_rule_label.clip_text = true
	content.add_child(_tier_rule_label)


func _build_facility_card(content: VBoxContainer) -> void:
	var header := _build_card_header(content, 3, "DISPENSARY FACILITY", "cross",
		"", EMERALD, 0.0)
	var count_pill := _make_pill("FacilityCount", "0 / 4 UNLOCKED", EMERALD,
		Color(0.025, 0.09, 0.06, 0.96), Color(0.27, 0.63, 0.43, 0.54), 104.0)
	count_pill.custom_minimum_size.y = 24.0
	header.add_child(count_pill)
	_facility_count_pill_label = count_pill.get_node("PillText") as Label

	var rows := VBoxContainer.new()
	rows.name = "FacilityRows"
	rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 3)
	content.add_child(rows)
	for index in range(_pharmacies.size()):
		var pharmacy: Dictionary = _pharmacies[index] as Dictionary
		var pharmacy_id := str(pharmacy.get("id", ""))
		var row := _make_button("Facility_%02d" % (index + 1), "",
			Vector2(0.0, 44.0), 9)
		row.toggle_mode = true
		row.tooltip_text = str(pharmacy.get("display_name", pharmacy_id))
		row.pressed.connect(_on_pharmacy_pressed.bind(index))
		row.focus_entered.connect(_set_active_card.bind(2))
		var row_content := VBoxContainer.new()
		row_content.name = "RowContent"
		row_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row_content.offset_left = 7.0
		row_content.offset_right = -7.0
		row_content.offset_top = 3.0
		row_content.offset_bottom = -3.0
		row_content.add_theme_constant_override("separation", 0)
		row_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var top := HBoxContainer.new()
		top.name = "TitleRow"
		top.add_theme_constant_override("separation", 6)
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var number := _make_label("%02d" % (index + 1), 9, GOLD)
		number.name = "FacilityNumber"
		number.custom_minimum_size = Vector2(23.0, 14.0)
		number.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		top.add_child(number)
		var facility_name := _make_label(str(pharmacy.get("display_name", "")).to_upper(), 9, PAPER)
		facility_name.name = "FacilityName"
		facility_name.custom_minimum_size.x = 86.0
		facility_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		facility_name.clip_text = true
		top.add_child(facility_name)
		var gate_pill := _make_pill("FacilityGate", "LOCKED", GOLD,
			Color(0.12, 0.10, 0.05, 0.88), Color(0.72, 0.59, 0.26, 0.42), 98.0)
		gate_pill.custom_minimum_size.y = 19.0
		gate_pill.name = "FacilityGatePill"
		top.add_child(gate_pill)
		var gate_label := gate_pill.get_node("PillText") as Label
		gate_label.add_theme_font_size_override("font_size", 7)
		var subline := _make_label("", 8, MUTED)
		subline.name = "FacilityProgress"
		subline.custom_minimum_size = Vector2(120.0, 13.0)
		subline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		subline.clip_text = true
		row_content.add_child(top)
		row_content.add_child(subline)
		row.add_child(row_content)
		rows.add_child(row)
		_facility_rows.append({
			"button": row,
			"id": pharmacy_id,
			"name": facility_name,
			"gate": gate_label,
			"gate_pill": gate_pill,
			"progress": subline,
		})


func _build_dispatch_card(content: VBoxContainer) -> void:
	var header := _build_card_header(content, 4, "SHIFT DISPATCH BRIEFING", "pulse",
		"", EMERALD, 0.0)
	var credit_pill := _make_pill("CareerCredit", "RANKED CAREER CREDIT • 0.80x XP",
		GOLD, Color(0.13, 0.10, 0.04, 0.97), Color(0.76, 0.61, 0.22, 0.58), 154.0)
	credit_pill.custom_minimum_size.y = 24.0
	header.add_child(credit_pill)
	_career_credit_pill_label = credit_pill.get_node("PillText") as Label
	_career_credit_pill_label.add_theme_font_size_override("font_size", 7)

	var payout_row := HBoxContainer.new()
	payout_row.name = "ProjectedPayoutRow"
	payout_row.custom_minimum_size.y = 22.0
	payout_row.add_theme_constant_override("separation", 8)
	var payout_heading := _make_label("PROJECTED RANKED PAYOUT", 8, MUTED)
	payout_heading.name = "ProjectedPayoutHeading"
	payout_heading.custom_minimum_size = Vector2(145.0, 17.0)
	payout_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	payout_row.add_child(payout_heading)
	_projected_xp_label = _make_label("+750 XP", 11, PAPER)
	_projected_xp_label.name = "ProjectedXP"
	_projected_xp_label.custom_minimum_size = Vector2(92.0, 18.0)
	_projected_xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	payout_row.add_child(_projected_xp_label)
	content.add_child(payout_row)

	var axis_heading := _make_label("CLINICAL FOCUS TELEMETRY", 8, EMERALD)
	axis_heading.name = "TelemetryHeading"
	axis_heading.custom_minimum_size = Vector2(150.0, 13.0)
	content.add_child(axis_heading)
	_focus_meters.clear()
	var axes := [
		"ALLERGY SCREENING",
		"DRUG INTERACTIONS",
		"DOSING PRECISION",
		"PATIENT COUNSELING",
	]
	for axis in axes:
		var line := HBoxContainer.new()
		line.name = str(axis).replace(" ", "")
		line.custom_minimum_size.y = 22.0
		line.add_theme_constant_override("separation", 6)
		var label := _make_label(str(axis), 8, MUTED)
		label.custom_minimum_size = Vector2(120.0, 16.0)
		line.add_child(label)
		var meter := FocusMeter.new()
		meter.name = "FocusBar"
		meter.value = 0.5
		meter.custom_minimum_size = Vector2(60.0, 12.0)
		meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(meter)
		_focus_meters.append(meter)
		content.add_child(line)
	_queue_summary_label = _make_label(
		"BLIND UNSCRIPTED PATIENT QUEUE • %d PATIENTS" % SHIFT_PATIENT_COUNT, 9, PAPER)
	_queue_summary_label.name = "BlindQueueSummary"
	_queue_summary_label.custom_minimum_size = Vector2(220.0, 19.0)
	_queue_summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_queue_summary_label.clip_text = true
	_queue_summary_label.add_theme_color_override("font_color", PAPER)
	content.add_child(_queue_summary_label)


func _build_preview_card(content: VBoxContainer) -> void:
	var header := HBoxContainer.new()
	header.name = "PreviewHeader"
	header.add_theme_constant_override("separation", 8)
	content.add_child(header)
	var live_pill := _make_pill("LivePreview", "LIVE PREVIEW", EMERALD,
		Color(0.02, 0.12, 0.08, 0.98), Color(0.27, 0.70, 0.48, 0.62), 98.0)
	live_pill.custom_minimum_size.y = 24.0
	header.add_child(live_pill)
	var header_spacer := Control.new()
	header_spacer.name = "PreviewHeaderSpacer"
	header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(header_spacer)
	_rotate_button = _make_button("RotatePreview", "↺  ROTATE",
		Vector2(104.0, 44.0), 9)
	_rotate_button.pressed.connect(_on_rotate_pressed)
	_rotate_button.focus_entered.connect(_set_active_card.bind(3))
	header.add_child(_rotate_button)

	var stage := Control.new()
	stage.name = "PreviewStage"
	stage.custom_minimum_size = Vector2(0.0, 280.0)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.clip_contents = true
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(stage)
	var viewport_container := SubViewportContainer.new()
	viewport_container.name = "PreviewViewportContainer"
	viewport_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewport_container.stretch = true
	viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(viewport_container)
	var viewport := SubViewport.new()
	viewport.name = "PreviewViewport"
	viewport.size = Vector2i(420, 330)
	viewport.transparent_bg = true
	viewport.handle_input_locally = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport_container.add_child(viewport)
	_preview_world = Node3D.new()
	_preview_world.name = "PreviewWorld"
	viewport.add_child(_preview_world)
	var key_light := DirectionalLight3D.new()
	key_light.name = "KeyLight"
	key_light.rotation_degrees = Vector3(-25.0, -35.0, 0.0)
	key_light.light_color = Color(1.0, 0.90, 0.71, 1.0)
	key_light.light_energy = 1.5
	key_light.shadow_enabled = false
	_preview_world.add_child(key_light)
	var fill_light := OmniLight3D.new()
	fill_light.name = "FillLight"
	fill_light.position = Vector3(-1.2, 1.6, 2.2)
	fill_light.light_color = Color(0.35, 0.75, 0.59, 1.0)
	fill_light.light_energy = 2.8
	fill_light.omni_range = 5.0
	_preview_world.add_child(fill_light)
	var camera := Camera3D.new()
	camera.name = "Camera3D"
	camera.position = Vector3(0.0, 1.35, 3.15)
	camera.fov = 36.0
	camera.near = 0.05
	camera.far = 20.0
	camera.current = true
	camera.look_at_from_position(camera.position, Vector3(0.0, 1.05, 0.0))
	_preview_world.add_child(camera)
	var stage_graphic := ShowcaseArtwork.new()
	stage_graphic.name = "StageArtwork"
	stage_graphic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_graphic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(stage_graphic)
	_preview_unavailable_label = _make_label("PHARMACIST PREVIEW", 10, MUTED)
	_preview_unavailable_label.name = "PreviewUnavailable"
	_preview_unavailable_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_preview_unavailable_label.custom_minimum_size = Vector2(210.0, 24.0)
	_preview_unavailable_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_unavailable_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_unavailable_label.visible = false
	stage.add_child(_preview_unavailable_label)

	var plaque := PanelContainer.new()
	plaque.name = "IdentityPlaque"
	plaque.custom_minimum_size.y = 56.0
	plaque.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plaque.add_theme_stylebox_override("panel", _style_box(
		Color(0.015, 0.035, 0.03, 0.96), Color(0.50, 0.66, 0.52, 0.40), 1, 8))
	content.add_child(plaque)
	var plaque_content := VBoxContainer.new()
	plaque_content.name = "PlaqueContent"
	plaque_content.add_theme_constant_override("separation", 0)
	plaque.add_child(plaque_content)
	_preview_name_label = _make_label("DR. PHARMACIST", 18, PAPER)
	_preview_name_label.name = "PreviewName"
	_preview_name_label.custom_minimum_size = Vector2(170.0, 25.0)
	_preview_name_label.add_theme_font_size_override("font_size", 18)
	plaque_content.add_child(_preview_name_label)
	_preview_meta_label = _make_label("DADMUM PHARMACY  •  STUDENT", 9, GOLD)
	_preview_meta_label.name = "PreviewMeta"
	_preview_meta_label.custom_minimum_size = Vector2(190.0, 16.0)
	_preview_meta_label.add_theme_font_size_override("font_size", 9)
	plaque_content.add_child(_preview_meta_label)


func _build_card_header(content: VBoxContainer, number: int, title_text: String,
		glyph_id: String, badge_text: String, badge_color: Color,
		badge_min_width: float) -> HBoxContainer:
	var header := HBoxContainer.new()
	header.name = "Header"
	header.custom_minimum_size.y = 26.0
	header.add_theme_constant_override("separation", 5)
	content.add_child(header)
	var glyph := CardGlyph.new()
	glyph.name = "Glyph"
	glyph.glyph_id = glyph_id
	glyph.tint = badge_color
	glyph.custom_minimum_size = Vector2(22.0, 22.0)
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(glyph)
	var number_label := _make_label("%02d" % number, 9, GOLD)
	number_label.name = "CardNumber"
	number_label.custom_minimum_size = Vector2(19.0, 16.0)
	number_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	header.add_child(number_label)
	var title := _make_label(title_text, 10, PAPER)
	title.name = "CardTitle"
	title.custom_minimum_size.x = 92.0
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	header.add_child(title)
	if not badge_text.is_empty():
		var badge := _make_pill("HeaderBadge", badge_text, badge_color,
			Color(0.02, 0.07, 0.05, 0.95), Color(badge_color.r, badge_color.g, badge_color.b, 0.48),
			badge_min_width)
		badge.custom_minimum_size.y = 23.0
		header.add_child(badge)
	return header


func _make_pill(pill_name: String, text: String, text_color: Color,
		background: Color, border: Color, minimum_width: float) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.name = pill_name
	pill.custom_minimum_size = Vector2(minimum_width, 22.0)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", _style_box(background, border, 1, 8, 7.0, 5.0, 1.0, 1.0))
	var label := _make_label(text, 8, text_color)
	label.name = "PillText"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(minimum_width - 14.0, 15.0)
	label.clip_text = true
	pill.add_child(label)
	return pill


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.custom_minimum_size.x = 1.0
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.40))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _make_button(node_name: String, text: String, minimum_size: Vector2,
		font_size: int) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = minimum_size
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", PAPER)
	button.add_theme_color_override("font_hover_color", PAPER)
	button.add_theme_color_override("font_pressed_color", PAPER)
	button.add_theme_color_override("font_focus_color", PAPER)
	button.add_theme_color_override("font_disabled_color", MUTED)
	button.add_theme_stylebox_override("normal", _style_box(
		Color(0.025, 0.06, 0.047, 0.96), Color(0.39, 0.57, 0.45, 0.48), 1, 7))
	button.add_theme_stylebox_override("hover", _style_box(
		Color(0.06, 0.15, 0.10, 1.0), Color(0.77, 0.66, 0.30, 0.90), 1, 7))
	button.add_theme_stylebox_override("pressed", _style_box(
		Color(0.08, 0.18, 0.12, 1.0), GOLD, 2, 7))
	button.add_theme_stylebox_override("focus", _style_box(
		Color(0.06, 0.14, 0.095, 1.0), GOLD, 2, 7))
	button.add_theme_stylebox_override("disabled", _style_box(
		Color(0.025, 0.045, 0.04, 0.84), Color(0.30, 0.39, 0.32, 0.34), 1, 7))
	return button


func _style_box(background: Color, border: Color, border_width: int,
		corner_radius: int, margin_left: float = 8.0, margin_right: float = 8.0,
		margin_top: float = 5.0, margin_bottom: float = 5.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(corner_radius)
	style.content_margin_left = margin_left
	style.content_margin_right = margin_right
	style.content_margin_top = margin_top
	style.content_margin_bottom = margin_bottom
	style.anti_aliasing = true
	style.shadow_size = 0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.0)
	return style


func _make_keycap(text: String) -> PanelContainer:
	var keycap := _make_pill("Keycap_%s" % text.replace(" ", ""), text,
		MUTED, Color(0.02, 0.045, 0.037, 0.75), Color(0.39, 0.50, 0.43, 0.30), 112.0)
	keycap.custom_minimum_size = Vector2(112.0, 24.0)
	var label := keycap.get_node("PillText") as Label
	label.add_theme_font_size_override("font_size", 8)
	return keycap


func _make_button_keycap() -> PanelContainer:
	var keycap := _make_pill("EnterKeycap", "[ENTER]", GOLD,
		Color(0.015, 0.06, 0.04, 0.96), Color(0.88, 0.73, 0.26, 0.78), 58.0)
	keycap.custom_minimum_size = Vector2(58.0, 24.0)
	keycap.anchor_left = 1.0
	keycap.anchor_right = 1.0
	keycap.anchor_top = 0.5
	keycap.anchor_bottom = 0.5
	keycap.offset_left = -72.0
	keycap.offset_right = -12.0
	keycap.offset_top = -12.0
	keycap.offset_bottom = 12.0
	keycap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return keycap


func _on_screen_resized() -> void:
	if _layout_root == null:
		return
	var compact := size.x < 1120.0 or size.y < 650.0
	_setup_grid.add_theme_constant_override("h_separation", 8 if compact else 12)
	_setup_grid.add_theme_constant_override("v_separation", 8 if compact else 12)
	for card in _cards:
		card.custom_minimum_size.y = 238.0 if compact else 258.0


func _focus_default_control() -> void:
	if not is_instance_valid(_wizard_chrome) or not _wizard_chrome.visible:
		if is_instance_valid(_name_edit):
			_name_edit.grab_focus()
			_set_active_card(0)
		elif is_instance_valid(_start_button) and not _start_button.disabled:
			_start_button.grab_focus()
		return
	match _wizard_step:
		2:
			if is_instance_valid(_wizard_profile_edit):
				_wizard_profile_edit.grab_focus()
				_set_active_card(0)
		3:
			if _wizard_tier_buttons.has(_active_tier_id):
				(_wizard_tier_buttons[_active_tier_id] as Button).grab_focus()
		4:
			if _wizard_facility_buttons.has(_selected_facility_id):
				var selected := _wizard_facility_buttons[_selected_facility_id] as Button
				if not selected.disabled:
					selected.grab_focus()
		5:
			if is_instance_valid(_wizard_continue_button) and not _wizard_continue_button.disabled:
				_wizard_continue_button.grab_focus()


func _set_active_card(index: int) -> void:
	_active_card_index = clampi(index, 0, 3)
	for card in _cards:
		var accent := card.get_node_or_null("FocusAccent") as ColorRect
		if accent != null:
			accent.visible = int(card.get_meta("card_index", -1)) == _active_card_index


func _on_name_changed(new_text: String) -> void:
	if _normalizing_name:
		return
	var bare_name := _strip_name_title(new_text)
	if bare_name.length() > PROFILE_IDENTITY.MAX_PHARMACIST_NAME_LENGTH:
		bare_name = bare_name.substr(0, PROFILE_IDENTITY.MAX_PHARMACIST_NAME_LENGTH)
	if bare_name != new_text:
		var caret := _name_edit.caret_column
		_normalizing_name = true
		_name_edit.text = bare_name
		_name_edit.caret_column = mini(caret, bare_name.length())
		_normalizing_name = false
	_profile_name = PROFILE_IDENTITY.normalize_pharmacist_name(bare_name)
	_refresh_identity()
	_save_profile_identity()


func _strip_name_title(value: String) -> String:
	var normalized := value.strip_edges()
	while true:
		var lower := normalized.to_lower()
		if lower.begins_with("dr."):
			normalized = normalized.substr(3).strip_edges()
		elif lower.begins_with("dr "):
			normalized = normalized.substr(3).strip_edges()
		else:
			break
	return normalized


func _on_name_submitted(_value: String) -> void:
	_save_profile_identity()
	if is_instance_valid(_start_button) and not _start_button.disabled:
		_start_button.grab_focus()


func _save_profile_identity() -> bool:
	if _save_manager == null or not _save_manager.has_method("update_profile_identity"):
		return true
	var result: int = int(_save_manager.call("update_profile_identity", _profile_name, _character_id))
	if result != OK:
		_set_status("PROFILE CHANGES COULD NOT BE SAVED", false)
		return false
	return true


func _refresh_identity() -> void:
	var display_name := PROFILE_IDENTITY.display_pharmacist_name(_profile_name)
	if is_instance_valid(_preview_name_label):
		_preview_name_label.text = display_name
	if is_instance_valid(_character_caption):
		var character := CHARACTER_CATALOG.character_for_id(_character_id)
		_character_caption.text = str(character.get("display_name", "PHARMACIST")).to_upper()
	if is_instance_valid(_header_avatar):
		_header_avatar.texture = CHARACTER_CATALOG.portrait_texture_for_id(_character_id)
	if is_instance_valid(_preview_avatar):
		_preview_avatar.texture = CHARACTER_CATALOG.portrait_texture_for_id(_character_id)
	for character_id in _character_buttons:
		var button := _character_buttons[character_id] as Button
		var selected := str(character_id) == _character_id
		button.button_pressed = selected
		var style := _style_box(
			Color(0.06, 0.12, 0.09, 0.98) if selected else Color(0.025, 0.06, 0.047, 0.96),
			GOLD if selected else Color(0.39, 0.57, 0.45, 0.48), 2 if selected else 1, 8)
		button.add_theme_stylebox_override("normal", style)
		button.add_theme_stylebox_override("hover", _style_box(
			Color(0.08, 0.16, 0.11, 1.0), GOLD, 2, 8))
		button.add_theme_stylebox_override("pressed", _style_box(
			Color(0.08, 0.18, 0.12, 1.0), GOLD, 2, 8))
		button.add_theme_stylebox_override("focus", _style_box(
			Color(0.08, 0.16, 0.11, 1.0), GOLD, 2, 8))
	_refresh_preview_model()
	if _wizard_state != null and _wizard_state.has_method("set_profile"):
		_wizard_state.call("set_profile", _profile_name, _character_id)
	_refresh_wizard_contract_and_controls()


func _on_character_pressed(character_id: String) -> void:
	_character_id = CHARACTER_CATALOG.resolve_character_id(character_id)
	_refresh_identity()
	_save_profile_identity()
	_set_active_card(0)


func _refresh_preview_model() -> void:
	if _preview_world == null:
		return
	if is_instance_valid(_preview_model):
		if _preview_model.get_parent() != null:
			_preview_model.get_parent().remove_child(_preview_model)
		_preview_model.queue_free()
		_preview_model = null
	var model_path := CHARACTER_CATALOG.model_path_for_id(_character_id)
	var packed := ResourceLoader.load(model_path) as PackedScene if not model_path.is_empty() else null
	if packed == null:
		_preview_unavailable_label.visible = true
		return
	var character_root := packed.instantiate()
	if not character_root is Node3D:
		character_root.queue_free()
		_preview_unavailable_label.visible = true
		return
	_preview_model = character_root as Node3D
	_preview_model.rotation.y = PI
	_preview_model.scale = Vector3.ONE * 0.2
	_preview_world.add_child(_preview_model)
	_preview_model.name = "Model"
	_preview_unavailable_label.visible = false
	_play_preview_idle(_preview_model)


func _play_preview_idle(node: Node) -> void:
	if node is AnimationPlayer:
		var animation_player := node as AnimationPlayer
		for animation_name in ["PPS_CHAR_ANIM_IDLE", "idle", "Idle"]:
			if animation_player.has_animation(animation_name):
				var animation := animation_player.get_animation(animation_name)
				animation.loop_mode = Animation.LOOP_LINEAR
				animation_player.play(animation_name)
				return
	for child in node.get_children():
		_play_preview_idle(child)


func _on_rotate_pressed() -> void:
	if not is_instance_valid(_preview_model):
		return
	if _rotate_tween != null and _rotate_tween.is_running():
		_rotate_tween.kill()
	if UI_SETTINGS.reduced_motion():
		_preview_model.rotation.y += PI * 0.5
		return
	_rotate_tween = create_tween()
	_rotate_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_rotate_tween.tween_property(_preview_model, "rotation:y",
		_preview_model.rotation.y + TAU, 1.35)


func _on_tier_pressed(tier_id: String) -> void:
	if _tier_index(tier_id) < 0:
		return
	var old_index := _tier_index(_active_tier_id)
	if not bool(_career_progression.call("set_active_difficulty", tier_id)):
		_set_status("THE SELECTED TIER COULD NOT BE SAVED", false)
		return
	_active_tier_id = tier_id
	if _wizard_state != null and _wizard_state.has_method("set_difficulty"):
		_wizard_state.call("set_difficulty", tier_id)
	_refresh_facility_statuses(old_index > _tier_index(tier_id) and not _sandbox_active)
	_refresh_all()
	_set_active_card(1)


func _on_tier_step(delta: int) -> void:
	if _tiers.is_empty():
		return
	var index := clampi(_tier_index(_active_tier_id) + delta, 0, _tiers.size() - 1)
	_on_tier_pressed(str(_tiers[index].get("id", "student")))


func _on_pharmacy_pressed(index: int) -> void:
	if index < 0 or index >= _facility_statuses.size():
		return
	var status := _facility_statuses[index]
	if not bool(status.get("unlocked", false)) or not bool(status.get("scene_available", false)):
		_set_status("THAT PHARMACY IS LOCKED OR UNAVAILABLE FOR THIS TIER", false)
		return
	if not bool(_career_progression.call("can_enter_pharmacy",
			str(status.get("id", "")), _active_tier_id)):
		_set_status("THE CAREER SERVICE DENIED THIS PHARMACY GATE", false)
		return
	_selected_facility_id = str(status.get("id", ""))
	if _wizard_state != null and _wizard_state.has_method("set_facility"):
		_wizard_state.call("set_facility", _selected_facility_id)
	_refresh_all()
	_set_active_card(2)
	_set_status("%s SELECTED" % str(status.get("name", "PHARMACY")).to_upper(), true)


func _on_sandbox_pressed() -> void:
	if _sandbox_button != null:
		_on_sandbox_toggled(_sandbox_button.button_pressed)


func _on_sandbox_toggled(enabled: bool) -> void:
	if _career_progression != null:
		_career_progression.call("set_sandbox_override", enabled)
	_sandbox_active = OS.is_debug_build() and bool(
		_career_progression.call("is_sandbox_override_active"))
	if is_instance_valid(_sandbox_button):
		_sandbox_button.set_pressed_no_signal(_sandbox_active)
		_sandbox_button.text = "SANDBOX OVERRIDE: ON" if _sandbox_active else "SANDBOX OVERRIDE: OFF"
		_sandbox_button.visible = OS.is_debug_build()
		_sandbox_button.disabled = not OS.is_debug_build()
	if _sandbox_active:
		var statuses: Array = _career_progression.call(
			"get_pharmacy_progression_status", _active_tier_id)
		_selected_facility_id = _highest_unlocked_facility_id(statuses)
	else:
		_refresh_facility_statuses(true)
	_refresh_all()
	_set_active_card(2)
	_set_status("DEBUG SANDBOX ENABLED — FACILITY GATES BYPASSED" if _sandbox_active
		else "SANDBOX OVERRIDE OFF", not _sandbox_active)


func _refresh_facility_statuses(select_highest_if_locked: bool = false) -> void:
	_facility_statuses = _career_progression.call(
		"get_pharmacy_progression_status", _active_tier_id)
	if select_highest_if_locked or not _status_is_selectable(_selected_facility_id, _facility_statuses):
		_selected_facility_id = _highest_unlocked_facility_id(_facility_statuses)
	if not _selected_facility_id.is_empty() and _career_progression.has_method("select_pharmacy"):
		_career_progression.call("select_pharmacy", _selected_facility_id, _active_tier_id)


func _refresh_all() -> void:
	if _career_progression == null:
		return
	_refresh_facility_statuses()
	_refresh_header()
	_refresh_identity()
	_refresh_difficulty_card()
	_refresh_facility_card()
	_refresh_dispatch_card()
	_refresh_preview_meta()
	_refresh_launch_button()
	_refresh_wizard_contract_and_controls()


func _refresh_header() -> void:
	var tier_state: Dictionary = _career_progression.call(
		"get_tier_save_state", _active_tier_id)
	var rank: Dictionary = _career_progression.call("current_rank_definition")
	var mode_label := "LOCUM MODE" if _mode_id == "locum" else "CAREER MODE"
	var rank_label := str(rank.get("label", "Pharmacy Student")).to_upper()
	var xp := int(tier_state.get("clinical_xp", 0))
	_career_status_label.text = "%s  •  %s  •  %d XP" % [mode_label, rank_label, xp]


func _refresh_difficulty_card() -> void:
	var index := _tier_index(_active_tier_id)
	if index < 0 or index >= _tiers.size():
		return
	var tier: Dictionary = _tiers[index]
	var label := str(tier.get("label", _active_tier_id)).to_upper()
	var xp_multiplier := float(tier.get("xp_multiplier", tier.get("xp_mult", 1.0)))
	_tier_current_label.text = "%s  ·  %02d / %02d" % [label, index + 1, _tiers.size()]
	_tier_xp_pill_label.text = "%.1fx XP" % xp_multiplier
	_tier_intensity.intensity = index + 1
	_tier_intensity.queue_redraw()
	for tier_id in _tier_buttons:
		var button := _tier_buttons[tier_id] as Button
		var selected := str(tier_id) == _active_tier_id
		button.button_pressed = selected
		var fill := Color(0.08, 0.24, 0.16, 1.0) if selected else Color(0.025, 0.06, 0.047, 0.96)
		var edge := GOLD if selected else Color(0.39, 0.57, 0.45, 0.48)
		button.add_theme_stylebox_override("normal", _style_box(fill, edge, 1 if not selected else 2, 7, 2.0, 2.0, 2.0, 2.0))
		button.add_theme_stylebox_override("hover", _style_box(
			Color(0.07, 0.18, 0.12, 1.0), GOLD, 2, 7, 2.0, 2.0, 2.0, 2.0))
		button.add_theme_stylebox_override("pressed", _style_box(
			Color(0.08, 0.22, 0.15, 1.0), GOLD, 2, 7, 2.0, 2.0, 2.0, 2.0))
		button.add_theme_stylebox_override("focus", _style_box(
			Color(0.07, 0.18, 0.12, 1.0), GOLD, 2, 7, 2.0, 2.0, 2.0, 2.0))
		button.add_theme_color_override("font_color", GOLD if selected else PAPER)
	var profile: Dictionary = _career_progression.call(
		"get_tier_save_state", _active_tier_id)
	if bool(profile.get("has_started", false)):
		var current_facility := _selected_facility_index() + 1
		_tier_slot_pill_label.text = "DAY %02d  •  FAC %02d" % [
			maxi(1, int(profile.get("shift_day", 1))), maxi(1, current_facility)]
		_tier_slot_pill_label.add_theme_color_override("font_color", GOLD)
	else:
		_tier_slot_pill_label.text = "NEW CAREER TIER"
		_tier_slot_pill_label.add_theme_color_override("font_color", EMERALD)
	var hint := str(tier.get("hint_mode", "off")).to_upper().replace("_", " ")
	var summary := str(tier.get("rule_summary", "")).strip_edges()
	if hint == "OFF" or hint == "MANUAL LOOKUP":
		summary = "NO AUTO-HINTS • MANUAL INTERVIEW & FORMULARY • %.2fx XP" % xp_multiplier
	else:
		summary = "%s • %.2fx XP" % [summary, xp_multiplier]
	_tier_rule_label.text = _clip_summary(summary, 74)


func _refresh_facility_card() -> void:
	var unlocked_count := 0
	for index in range(_facility_rows.size()):
		if index >= _facility_statuses.size():
			continue
		var status := _facility_statuses[index]
		var row: Dictionary = _facility_rows[index]
		var unlocked := bool(status.get("unlocked", false)) \
			and bool(status.get("scene_available", false))
		if unlocked:
			unlocked_count += 1
		var selected := str(status.get("id", "")) == _selected_facility_id
		var button := row.get("button") as Button
		button.disabled = not unlocked
		button.button_pressed = selected
		button.tooltip_text = str(status.get("name", "")) + "  •  " \
			+ str(status.get("scene_path", ""))
		var locked_text := "UNLOCKED" if unlocked else "REQUIRES " + str(
			status.get("required_difficulty_label", "CAREER GATE"))
		if _sandbox_active and unlocked:
			locked_text = "UNLOCKED · DEBUG"
		var gate_label := row.get("gate") as Label
		gate_label.text = locked_text
		gate_label.add_theme_color_override("font_color", EMERALD if unlocked else GOLD)
		var gate_pill := row.get("gate_pill") as PanelContainer
		gate_pill.add_theme_stylebox_override("panel", _style_box(
			Color(0.025, 0.10, 0.065, 0.96) if unlocked else Color(0.12, 0.10, 0.05, 0.88),
			Color(EMERALD.r, EMERALD.g, EMERALD.b, 0.44) if unlocked else Color(GOLD.r, GOLD.g, GOLD.b, 0.40),
			1, 7, 4.0, 4.0, 1.0, 1.0))
		var name_label := row.get("name") as Label
		name_label.add_theme_color_override("font_color", GOLD if selected else PAPER)
		var progress_label := row.get("progress") as Label
		progress_label.text = _facility_progress_summary(index, status)
		progress_label.add_theme_color_override("font_color", MUTED if not selected else EMERALD)
		var fill := Color(0.07, 0.18, 0.12, 0.98) if selected else Color(0.02, 0.05, 0.04, 0.88)
		var edge := GOLD if selected else Color(0.34, 0.50, 0.40, 0.38)
		button.add_theme_stylebox_override("normal", _style_box(fill, edge, 2 if selected else 1, 7, 4.0, 4.0, 2.0, 2.0))
		button.add_theme_stylebox_override("hover", _style_box(
			Color(0.07, 0.16, 0.11, 1.0), GOLD, 2, 7, 4.0, 4.0, 2.0, 2.0))
		button.add_theme_stylebox_override("pressed", _style_box(
			Color(0.08, 0.20, 0.13, 1.0), GOLD, 2, 7, 4.0, 4.0, 2.0, 2.0))
		button.add_theme_stylebox_override("focus", _style_box(
			Color(0.07, 0.16, 0.11, 1.0), GOLD, 2, 7, 4.0, 4.0, 2.0, 2.0))
	_facility_count_pill_label.text = "%d / %d UNLOCKED" % [unlocked_count, _facility_rows.size()]


func _facility_progress_summary(index: int, status: Dictionary) -> String:
	if index == 0:
		var next_gate: Dictionary = _facility_statuses[1] if _facility_statuses.size() > 1 else {}
		var required := int(next_gate.get("shifts_required", 3))
		var count := int(status.get("facility_shifts_completed", 0))
		return "STARTER DISPENSARY • %d/%d SHIFTS" % [mini(count, required), required]
	var origin_id := str(_pharmacies[index].get("unlock_gate", {}).get("previous_pharmacy_id", "")) \
		if index < _pharmacies.size() else ""
	var origin_name := "PREVIOUS FACILITY"
	for pharmacy in _pharmacies:
		if str(pharmacy.get("id", "")) == origin_id:
			origin_name = str(pharmacy.get("display_name", origin_name)).to_upper()
			break
	var required_shifts := int(status.get("shifts_required", 0))
	var completed := int(status.get("shifts_completed", 0))
	var required_tier := str(status.get("required_difficulty_label", ""))
	return "%s • %d/%d SHIFTS ON %s" % [
		origin_name, mini(completed, required_shifts), required_shifts, required_tier]


func _refresh_dispatch_card() -> void:
	var tier: Dictionary = _career_progression.call("get_tier_definition", _active_tier_id)
	var multiplier := float(tier.get("xp_multiplier", tier.get("xp_mult", 1.0)))
	_career_credit_pill_label.text = ("DEBUG PREVIEW • %.2fx XP" if _sandbox_active
		else "RANKED CAREER CREDIT • %.2fx XP") % multiplier
	_projected_xp_label.text = "+%d XP" % _projected_shift_xp()
	var guidance := int(tier.get("guidance_level", 0))
	var strictness := int(tier.get("strictness_level", 0))
	var complexity := int(tier.get("complexity_level", 0))
	var values := [
		clampf(0.42 + float(strictness) * 0.085, 0.0, 1.0),
		clampf(0.36 + float(complexity) * 0.11, 0.0, 1.0),
		clampf(0.34 + float(complexity) * 0.12, 0.0, 1.0),
		clampf(0.38 + float(guidance) * 0.10, 0.0, 1.0),
	]
	for index in range(mini(_focus_meters.size(), values.size())):
		_focus_meters[index].value = float(values[index])
		_focus_meters[index].queue_redraw()
	_queue_summary_label.text = "BLIND UNSCRIPTED PATIENT QUEUE • %d PATIENTS" % SHIFT_PATIENT_COUNT


func _refresh_preview_meta() -> void:
	var pharmacy_name := "DADMUM PHARMACY"
	for status in _facility_statuses:
		if str(status.get("id", "")) == _selected_facility_id:
			pharmacy_name = str(status.get("name", pharmacy_name)).to_upper()
			break
	var tier: Dictionary = _career_progression.call("get_tier_definition", _active_tier_id)
	var tier_name := str(tier.get("label", _active_tier_id)).to_upper()
	_preview_meta_label.text = "%s  •  %s" % [pharmacy_name, tier_name]


func _refresh_launch_button() -> void:
	_start_button.text = "▶  START SHIFT  •  +%d XP" % _projected_shift_xp()
	var status := _selected_facility_status()
	var available := not status.is_empty() \
		and bool(status.get("unlocked", false)) \
		and bool(status.get("scene_available", false)) \
		and bool(_career_progression.call("can_enter_pharmacy",
			_selected_facility_id, _active_tier_id))
	_start_button.disabled = not available or _starting
	if not available:
		_set_status("SELECT AN UNLOCKED PHARMACY WITH AN AVAILABLE SCENE", false)
	elif not _starting:
		_set_status("READY TO DISPATCH", true)


func _base_shift_xp() -> int:
	return SHIFT_PATIENT_COUNT * VERIFIED_ORDER_BASE_XP


func _projected_shift_xp() -> int:
	if _career_progression == null:
		return _base_shift_xp()
	var tier: Dictionary = _career_progression.call("get_tier_definition", _active_tier_id)
	var multiplier := float(tier.get("xp_multiplier", tier.get("xp_mult", 1.0)))
	return roundi(float(_base_shift_xp()) * multiplier)


func _selected_facility_status() -> Dictionary:
	for status in _facility_statuses:
		if str(status.get("id", "")) == _selected_facility_id:
			return status
	return {}


func _selected_facility_index() -> int:
	for index in range(_facility_statuses.size()):
		if str(_facility_statuses[index].get("id", "")) == _selected_facility_id:
			return index
	return 0


func _status_is_selectable(pharmacy_id: String, statuses: Array) -> bool:
	for value in statuses:
		if value is Dictionary and str(value.get("id", "")) == pharmacy_id:
			return bool(value.get("unlocked", false)) and bool(value.get("scene_available", false))
	return false


func _highest_unlocked_facility_id(statuses: Array) -> String:
	var result := ""
	for value in statuses:
		if value is Dictionary and bool(value.get("unlocked", false)) \
				and bool(value.get("scene_available", false)):
			result = str(value.get("id", ""))
	return result


func _tier_index(tier_id: String) -> int:
	for index in range(_tiers.size()):
		if str(_tiers[index].get("id", "")) == tier_id:
			return index
	return -1


func _clip_summary(value: String, max_chars: int) -> String:
	if value.length() <= max_chars:
		return value
	return value.substr(0, maxi(1, max_chars - 1)).strip_edges() + "…"


func _set_status(message: String, success: bool) -> void:
	if _status_label != null:
		_status_label.text = message
		_status_label.add_theme_color_override("font_color", EMERALD if success else GOLD)
	if is_instance_valid(_wizard_status_label) and _wizard_step == 5:
		_wizard_status_label.text = message
		_wizard_status_label.add_theme_color_override("font_color", EMERALD if success else GOLD)


func _on_start_shift_pressed() -> void:
	if _starting:
		return
	var status := _selected_facility_status()
	if status.is_empty() or not bool(status.get("unlocked", false)) \
			or not bool(status.get("scene_available", false)) \
			or not bool(_career_progression.call("can_enter_pharmacy",
				_selected_facility_id, _active_tier_id)):
		_set_status("THE SELECTED PHARMACY IS NOT AVAILABLE FOR THIS TIER", false)
		return
	if not _save_profile_identity():
		return
	var scene_path := str(status.get("scene_path", ""))
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		_set_status("THE SELECTED PHARMACY SCENE IS NOT AVAILABLE", false)
		return

	var config := ConfigFile.new()
	var config_error := config.load(ENC_CFG)
	if config_error != OK and config_error != ERR_FILE_NOT_FOUND:
		_set_status("SHIFT CONFIGURATION COULD NOT BE READ", false)
		return
	for key in ["scenario_id", "rotation_id", "rotation_kind", "rotation_patient_scenario_ids",
			"shift_modifier", "projected_multiplier", "pre_duty_options"]:
		if config.has_section_key("encounter", key):
			config.erase_section_key("encounter", key)
	config.set_value("encounter", "scenario_id", "")
	config.set_value("encounter", "mode", "")
	config.set_value("encounter", "level", "")
	config.set_value("encounter", "difficulty_tier", _active_tier_id)
	config.set_value("encounter", "pharmacy_id", _selected_facility_id)
	config.set_value("encounter", "pharmacy_scene_path", scene_path)
	config.set_value("encounter", "career_shift", true)
	config.set_value("encounter", "blind_shift", true)
	config.set_value("encounter", "patient_queue_count", SHIFT_PATIENT_COUNT)
	config.set_value("encounter", "career_mode", _mode_id)
	config.set_value("encounter", "sandbox_override", _sandbox_active and OS.is_debug_build())
	if config.save(ENC_CFG) != OK:
		_set_status("SHIFT CONFIGURATION COULD NOT BE SAVED", false)
		return

	var slots := _load_slots()
	var slot_index := _career_slot_index(slots,
		str(_wizard_state.get("slot_id")) if _wizard_state != null else "")
	if slot_index < 0 and not slots.is_empty():
		slot_index = slots.size() - 1
	if slot_index >= 0 and slots[slot_index] is Dictionary:
		var slot := (slots[slot_index] as Dictionary).duplicate(true)
		slot["mode"] = _mode_id
		slot["character_id"] = _character_id
		slot["pharmacist_name"] = _profile_name
		slot["difficulty_tier"] = _active_tier_id
		slot["pharmacy_id"] = _selected_facility_id
		slot["pharmacy_scene_path"] = scene_path
		slot["updated_at"] = Time.get_datetime_string_from_system(true)
		slots[slot_index] = slot
		if not _save_slots(slots):
			_set_status("CAREER SLOT COULD NOT BE SAVED", false)
			return

	var start_result: Dictionary = _career_progression.call(
		"start_or_continue_tier", _active_tier_id, _selected_facility_index())
	if not bool(start_result.get("ok", false)):
		_set_status("CAREER TIER COULD NOT BE PREPARED", false)
		return
	_starting = true
	_start_button.disabled = true
	_set_status("STARTING SHIFT", true)
	# Every pharmacy record owns its entry scene. Route ranked and sandbox shifts
	# to that exact destination so the facility plaque and the loaded 3D pharmacy
	# cannot diverge; Dadmum's configured destination is the production gameplay
	# scene with the PrescriptionStation. Close only the setup overlay here; keep
	# the active career slot available to results and direct-to-shift callers.
	var wizard_was_open := _wizard_state != null and bool(_wizard_state.get("wizard_open"))
	if wizard_was_open and _wizard_state.has_method("complete_setup"):
		_wizard_state.call("complete_setup")
	var opened: bool = await MENU_STYLE.transition_to(get_tree(), scene_path)
	if is_instance_valid(self) and not opened:
		_starting = false
		_start_button.disabled = false
		if wizard_was_open and _wizard_state != null and _wizard_state.has_method("reopen_setup"):
			_wizard_state.call("reopen_setup")
		_set_status("THE SELECTED SCENE COULD NOT BE OPENED", false)


func _on_confirm_pressed() -> void:
	_on_start_shift_pressed()


func _on_back_pressed() -> void:
	if _starting:
		return
	if is_instance_valid(_wizard_chrome) and _wizard_chrome.visible:
		await _on_wizard_back_pressed()
		return
	if _wizard_state != null and bool(_wizard_state.get("active")) \
			and _wizard_state.has_method("set_step"):
		_wizard_state.call("set_step", 2)
	await MENU_STYLE.transition_to(get_tree(), BACK)


func _load_slots() -> Array:
	if not FileAccess.file_exists(SLOTS_PATH):
		return []
	var file := FileAccess.open(SLOTS_PATH, FileAccess.READ)
	if file == null:
		return []
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed as Array if parsed is Array else []


func _career_slot_index(slots: Array, slot_id: String) -> int:
	if slot_id.is_empty():
		return -1
	for index in range(slots.size()):
		if slots[index] is Dictionary and str((slots[index] as Dictionary).get("id", "")) == slot_id:
			return index
	return -1


func _save_slots(slots: Array) -> bool:
	var absolute := ProjectSettings.globalize_path(SLOTS_PATH)
	if DirAccess.make_dir_recursive_absolute(absolute.get_base_dir()) != OK:
		return false
	var temporary := absolute + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(slots))
	file.close()
	if FileAccess.file_exists(absolute):
		DirAccess.remove_absolute(absolute)
	return DirAccess.rename_absolute(temporary, absolute) == OK


func _make_keycap_label(text: String, min_width: float) -> Label:
	var label := _make_label(text, 8, MUTED)
	label.custom_minimum_size = Vector2(min_width, 18.0)
	return label
