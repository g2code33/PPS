extends Control
class_name CareerCompetenciesOverlay
## Full-screen, GL-friendly career ladder and competency snapshot.

signal closed

const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const ProfileIdentity := preload("res://scripts/profile/profile_identity.gd")
const PharmacistCharacterCatalog := preload("res://scripts/profile/pharmacist_character_catalog.gd")
const CareerProgressionScript := preload("res://scripts/progression/career_progression.gd")
const RadialRingScript := preload("res://scripts/ui/career_radial_ring.gd")
const VectorIconScript := preload("res://scripts/ui/career_vector_icon.gd")

const COMPETENCY_CARDS := [
	{
		"tags": ["prescription_audit"],
		"icon": "rx",
		"title": "PRESCRIPTION VERIFICATION & LEGAL VALIDITY",
		"description": "Dosage, patient identity, prescriber credentials & Controlled Drug regulations",
	},
	{
		"tags": ["interactions", "patient_safety"],
		"icon": "shield",
		"title": "DRUG-DRUG & ALLERGY SAFETY SCREENING",
		"description": "Interaction screening, contraindications, and therapeutic duplication checks",
	},
	{
		"tags": ["formulary_alignment"],
		"icon": "book",
		"title": "GHANA STG & NHIS FORMULARY ALIGNMENT",
		"description": "Standard Treatment Guidelines compliance & National Health Insurance Scheme formulary",
	},
	{
		"tags": ["communication", "otc_counseling"],
		"icon": "counsel",
		"title": "PATIENT COUNSELING & ADHERENCE",
		"description": "Dosing advice, safety warnings, side-effect education & adherence support",
	},
]

const INK := Color(0.02, 0.04, 0.03, 0.86)
const PAPER := Color("#F2F4ED")
const MUTED := Color("#A8B8AF")
const EMERALD := Color("#21B873")
const GOLD := Color("#E0BA42")

var _profile_store: Node
var _career_progression: RefCounted
var _career_snapshot: Dictionary = {}
var _rank_definitions: Array[Dictionary] = []
var _rank_buttons: Array[Button] = []
var _selected_rank_index := 0
var _active_rank_index := 0
var _rank_preview: Label
var _profile_name: Label
var _profile_subtitle: Label
var _profile_avatar: TextureRect
var _kpi_values: Dictionary = {}
var _open_tween: Tween
var _closing := false


func configure(profile_store: Node, career_progression: RefCounted) -> void:
	_profile_store = profile_store
	_career_progression = career_progression


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	z_index = 100
	if _profile_store == null:
		_profile_store = get_node_or_null("/root/SaveManager")
	if _career_progression == null:
		_career_progression = CareerProgressionScript.new()
	_career_snapshot = _career_progression.call("snapshot")
	_rank_definitions = _career_progression.call("rank_definitions")
	_active_rank_index = _rank_index(str(_career_snapshot.get("rank_id", "pharmacy_student")))
	_selected_rank_index = _active_rank_index
	_build_overlay()
	_refresh_overlay()
	modulate.a = 0.0
	_open_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_open_tween.tween_property(self, "modulate:a", 1.0, 0.18)
	call_deferred("_focus_active_rank")


func _build_overlay() -> void:
	var scrim := ColorRect.new()
	scrim.name = "CareerDimmer"
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.color = INK
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(scrim)

	var frame := PanelContainer.new()
	frame.name = "CareerFrame"
	frame.anchor_left = 0.025
	frame.anchor_top = 0.025
	frame.anchor_right = 0.975
	frame.anchor_bottom = 0.975
	frame.add_theme_stylebox_override("panel", _frame_style())
	add_child(frame)

	var margin := MarginContainer.new()
	margin.name = "CareerMargin"
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 12)
	frame.add_child(margin)

	var content := VBoxContainer.new()
	content.name = "CareerContent"
	content.add_theme_constant_override("separation", 10)
	margin.add_child(content)
	content.add_child(_build_header())
	content.add_child(_divider())
	content.add_child(_build_body())
	content.add_child(_build_footer())


func _build_header() -> HBoxContainer:
	var header := HBoxContainer.new()
	header.name = "CareerHeader"
	header.custom_minimum_size.y = 62.0
	header.add_theme_constant_override("separation", 18)
	var title_block := VBoxContainer.new()
	title_block.name = "CareerTitleBlock"
	title_block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_block.alignment = BoxContainer.ALIGNMENT_CENTER
	title_block.add_theme_constant_override("separation", 2)
	header.add_child(title_block)
	var eyebrow := _make_label("CareerEyebrow", "GHANAIAN PHARMACY COUNCIL PROGRESSION",
		9, EMERALD)
	title_block.add_child(eyebrow)
	var title := _make_label("CareerTitle", "CAREER & COMPETENCIES", 28, PAPER)
	title.add_theme_font_size_override("font_size", 26)
	title_block.add_child(title)

	var profile_pill := PanelContainer.new()
	profile_pill.name = "LiveProfilePill"
	profile_pill.custom_minimum_size = Vector2(250, 48)
	profile_pill.add_theme_stylebox_override("panel", _surface_style(GOLD, 0.28))
	header.add_child(profile_pill)
	var profile_row := HBoxContainer.new()
	profile_row.add_theme_constant_override("separation", 8)
	profile_row.alignment = BoxContainer.ALIGNMENT_CENTER
	profile_pill.add_child(profile_row)
	var avatar_frame := PanelContainer.new()
	avatar_frame.name = "HeaderAvatarFrame"
	avatar_frame.custom_minimum_size = Vector2(34, 34)
	avatar_frame.add_theme_stylebox_override("panel", _avatar_frame_style())
	profile_row.add_child(avatar_frame)
	_profile_avatar = TextureRect.new()
	_profile_avatar.name = "HeaderAvatar"
	_profile_avatar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_profile_avatar.offset_left = 2.0
	_profile_avatar.offset_top = 2.0
	_profile_avatar.offset_right = -2.0
	_profile_avatar.offset_bottom = -2.0
	_profile_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_profile_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_profile_avatar.clip_contents = true
	_profile_avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar_frame.add_child(_profile_avatar)
	var identity := VBoxContainer.new()
	identity.alignment = BoxContainer.ALIGNMENT_CENTER
	identity.add_theme_constant_override("separation", 1)
	profile_row.add_child(identity)
	_profile_name = _make_label("HeaderProfileName", "DR. PHARMACIST", 10, PAPER)
	identity.add_child(_profile_name)
	_profile_subtitle = _make_label("HeaderProfileRank", "PHARMACY STUDENT • 0 XP", 8, GOLD)
	identity.add_child(_profile_subtitle)

	var back := Button.new()
	back.name = "BackButton"
	back.text = "[ESC] BACK"
	back.custom_minimum_size = Vector2(100, 42)
	back.focus_mode = Control.FOCUS_ALL
	back.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back.add_theme_font_size_override("font_size", 9)
	back.add_theme_stylebox_override("normal", _button_style(false))
	back.add_theme_stylebox_override("hover", _button_style(true))
	back.add_theme_stylebox_override("focus", _button_style(true))
	back.add_theme_stylebox_override("pressed", _button_style(true))
	back.add_theme_color_override("font_color", PAPER)
	back.pressed.connect(close_overlay)
	header.add_child(back)
	return header


func _build_body() -> HBoxContainer:
	var body := HBoxContainer.new()
	body.name = "CareerBody"
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)

	var ladder_panel := PanelContainer.new()
	ladder_panel.name = "RankLadderPanel"
	ladder_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ladder_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ladder_panel.size_flags_stretch_ratio = 0.34
	ladder_panel.add_theme_stylebox_override("panel", _surface_style(EMERALD, 0.18))
	body.add_child(ladder_panel)
	var ladder_content := VBoxContainer.new()
	ladder_content.name = "RankLadderContent"
	ladder_content.add_theme_constant_override("separation", 6)
	ladder_panel.add_child(ladder_content)
	ladder_content.add_child(_make_label("RankLadderTitle", "PHARMACY RANK LADDER", 12, GOLD))
	ladder_content.add_child(_make_label("RankLadderSubtitle", "COUNCIL ACCREDITATION TIERS", 8, MUTED))
	var rank_scroll := ScrollContainer.new()
	rank_scroll.name = "RankScroll"
	rank_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rank_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rank_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ladder_content.add_child(rank_scroll)
	var rank_list := VBoxContainer.new()
	rank_list.name = "RankCards"
	rank_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rank_list.add_theme_constant_override("separation", 7)
	rank_scroll.add_child(rank_list)
	for index in _rank_definitions.size():
		var card := _make_rank_card(index, _rank_definitions[index])
		_rank_buttons.append(card)
		rank_list.add_child(card)
	_rank_preview = _make_label("RankPreview", "", 8, MUTED)
	_rank_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rank_preview.custom_minimum_size.y = 34
	ladder_content.add_child(_rank_preview)

	var performance := VBoxContainer.new()
	performance.name = "PerformanceColumn"
	performance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	performance.size_flags_vertical = Control.SIZE_EXPAND_FILL
	performance.size_flags_stretch_ratio = 0.66
	performance.add_theme_constant_override("separation", 8)
	body.add_child(performance)
	performance.add_child(_make_kpi_row())
	performance.add_child(_make_label("CompetenciesHeading", "CORE CLINICAL COMPETENCIES", 12, GOLD))
	var competency_grid := GridContainer.new()
	competency_grid.name = "CompetencyGrid"
	competency_grid.columns = 2
	competency_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	competency_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	competency_grid.add_theme_constant_override("h_separation", 8)
	competency_grid.add_theme_constant_override("v_separation", 8)
	performance.add_child(competency_grid)
	for definition in COMPETENCY_CARDS:
		competency_grid.add_child(_make_competency_card(definition))
	return body


func _make_rank_card(index: int, rank: Dictionary) -> Button:
	var button := Button.new()
	button.name = "RankCard_%02d" % (index + 1)
	button.custom_minimum_size = Vector2(0.0, 86.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 1)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, Color(0, 0, 0, 0))
	var row := HBoxContainer.new()
	row.name = "RankCardContent"
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 8.0
	row.offset_right = -8.0
	row.offset_top = 6.0
	row.offset_bottom = -6.0
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	var index_label := _make_label("RankNumber", "%02d" % (index + 1), 10, GOLD)
	index_label.custom_minimum_size.x = 24
	index_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(index_label)
	var icon := VectorIconScript.new() as Control
	icon.name = "RankIcon"
	icon.custom_minimum_size = Vector2(38, 38)
	icon.set("icon_kind", "council" if index == 0 else "lock")
	icon.set("accent_color", GOLD if index == _active_rank_index else EMERALD)
	row.add_child(icon)
	var copy := VBoxContainer.new()
	copy.name = "RankCopy"
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.add_theme_constant_override("separation", 2)
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(copy)
	var title := _make_label("RankName", str(rank.get("label", "" )).to_upper(), 10, PAPER)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_child(title)
	var requirement := _make_label("RankRequirement", _rank_requirement(index, rank), 8,
		GOLD if index == _active_rank_index else MUTED)
	requirement.name = "RankRequirement"
	requirement.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	requirement.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_child(requirement)
	if index == _active_rank_index:
		var progression := _rank_progress_text()
		var progress_label := _make_label("RankXPProgress", progression, 8, PAPER)
		copy.add_child(progress_label)
		var bar := _make_progress_bar("RankXPBar", _current_xp_progress())
		bar.custom_minimum_size.y = 4
		copy.add_child(bar)
	elif index > _active_rank_index:
		var lock_pill := PanelContainer.new()
		lock_pill.name = "RankLockBadge"
		lock_pill.add_theme_stylebox_override("panel", _badge_style())
		var lock_label := _make_label("LockText", "LOCKED", 7, MUTED)
		lock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lock_pill.add_child(lock_label)
		row.add_child(lock_pill)
	button.pressed.connect(_on_rank_selected.bind(index))
	button.focus_entered.connect(_on_rank_selected.bind(index))
	return button


func _make_kpi_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "KpiRow"
	row.custom_minimum_size.y = 112
	row.add_theme_constant_override("separation", 8)
	row.add_child(_make_kpi_card("ClinicalXPCard", "CLINICAL XP", "0 / 1,000 XP",
		"LEVEL 1", "xp"))
	row.add_child(_make_kpi_card("SafetyCard", "PATIENT SAFETY RATING", "100% READY",
		"0 CRITICAL ERRORS", "safety"))
	row.add_child(_make_kpi_card("AccuracyCard", "DISPENSING ACCURACY", "—",
		"PENDING SHIFT", "accuracy"))
	return row


func _make_kpi_card(node_name: String, title_text: String, value_text: String,
		subtitle_text: String, key: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = node_name
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0.0, 108.0)
	card.add_theme_stylebox_override("panel", _surface_style(
		GOLD if key == "xp" else EMERALD, 0.22))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(row)
	var ring := RadialRingScript.new() as Control
	ring.name = "Ring"
	ring.custom_minimum_size = Vector2(62, 62)
	ring.set("ring_color", GOLD if key == "xp" else EMERALD)
	ring.set("center_text", "0" if key == "xp" else "100" if key == "safety" else "—")
	row.add_child(ring)
	_kpi_values[key] = {
		"card": card,
		"ring": ring,
		"value": null,
		"subtitle": null,
		"pill": null,
	}
	var copy := VBoxContainer.new()
	copy.name = "KpiCopy"
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.add_theme_constant_override("separation", 3)
	row.add_child(copy)
	var title := _make_label("KpiTitle", title_text, 7, MUTED)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_child(title)
	var value := _make_label("KpiValue", value_text, 11, PAPER)
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_child(value)
	var subtitle := _make_label("KpiSubtitle", subtitle_text, 7, GOLD)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_child(subtitle)
	var pill := PanelContainer.new()
	pill.name = "KpiBadge"
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pill.add_theme_stylebox_override("panel", _badge_style())
	var badge_label := _make_label("BadgeLabel", "EXCELLENT" if key == "safety" else "LEVEL 1",
		7, EMERALD if key == "safety" else GOLD)
	pill.add_child(badge_label)
	copy.add_child(pill)
	var telemetry := _make_telemetry_bars() if key == "xp" else null
	if telemetry != null:
		row.add_child(telemetry)
	(_kpi_values[key] as Dictionary)["value"] = value
	(_kpi_values[key] as Dictionary)["subtitle"] = subtitle
	(_kpi_values[key] as Dictionary)["pill"] = pill
	return card


func _make_telemetry_bars() -> HBoxContainer:
	var bars := HBoxContainer.new()
	bars.name = "TelemetryBars"
	bars.custom_minimum_size = Vector2(28, 36)
	bars.alignment = BoxContainer.ALIGNMENT_END
	bars.add_theme_constant_override("separation", 2)
	var heights := [8, 13, 19, 11, 25, 17, 29]
	for index in heights.size():
		var bar := ColorRect.new()
		bar.name = "Telemetry_%02d" % index
		bar.custom_minimum_size = Vector2(2.0, float(heights[index]))
		bar.color = Color(GOLD.r, GOLD.g, GOLD.b, 0.20 + float(index) * 0.07)
		bar.size_flags_vertical = Control.SIZE_SHRINK_END
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bars.add_child(bar)
	return bars


func _make_competency_card(definition: Dictionary) -> PanelContainer:
	var title_text := str(definition.get("title", ""))
	var card := PanelContainer.new()
	card.name = "Competency_" + title_text.to_pascal_case().replace(" ", "")
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0.0, 132.0)
	card.add_theme_stylebox_override("panel", _surface_style(EMERALD, 0.16))
	var row := HBoxContainer.new()
	row.name = "CompetencyRow"
	row.add_theme_constant_override("separation", 9)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(row)
	var icon := VectorIconScript.new() as Control
	icon.name = "CompetencyIcon"
	icon.custom_minimum_size = Vector2(40, 40)
	icon.set("icon_kind", str(definition.get("icon", "rx")))
	icon.set("accent_color", GOLD)
	row.add_child(icon)
	var copy := VBoxContainer.new()
	copy.name = "CompetencyCopy"
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.size_flags_vertical = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 4)
	row.add_child(copy)
	var heading_row := HBoxContainer.new()
	heading_row.name = "CompetencyHeading"
	heading_row.add_theme_constant_override("separation", 6)
	copy.add_child(heading_row)
	var heading := _make_label("CompetencyTitle", title_text, 9, PAPER)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.custom_minimum_size.x = 0.0
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading_row.add_child(heading)
	var badge := PanelContainer.new()
	badge.name = "CompetencyLevelBadge"
	badge.add_theme_stylebox_override("panel", _badge_style())
	var badge_text := _make_label("LevelText", "LEVEL 1", 7, GOLD)
	badge.add_child(badge_text)
	heading_row.add_child(badge)
	var segments := HBoxContainer.new()
	segments.name = "MasterySegments"
	segments.add_theme_constant_override("separation", 3)
	segments.custom_minimum_size.y = 6
	copy.add_child(segments)
	var description := _make_label("CompetencyDescription",
		str(definition.get("description", "")), 8, MUTED)
	description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	description.custom_minimum_size.x = 0.0
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_child(description)
	var tag_values: Array = definition.get("tags", [])
	var mastery := _competency_mastery(tag_values)
	var display_level := clampi(mastery + 1, 1, 4)
	badge_text.text = "LEVEL %d" % display_level
	for segment_index in range(4):
		var segment := ColorRect.new()
		segment.name = "MasterySegment_%d" % (segment_index + 1)
		segment.custom_minimum_size.y = 5
		segment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		segment.color = EMERALD if segment_index < mastery else Color(1.0, 1.0, 1.0, 0.12)
		segment.mouse_filter = Control.MOUSE_FILTER_IGNORE
		segments.add_child(segment)
	return card


func _build_footer() -> HBoxContainer:
	var footer := HBoxContainer.new()
	footer.name = "CareerFooter"
	footer.custom_minimum_size.y = 28
	var left := _make_keycap("↑↓", "INSPECT RANK")
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(left)
	var right := _make_keycap("ESC", "RETURN TO HUB")
	right.alignment = BoxContainer.ALIGNMENT_END
	footer.add_child(right)
	return footer


func _make_keycap(key_text: String, action_text: String) -> HBoxContainer:
	var group := HBoxContainer.new()
	group.name = "Keycap_" + action_text.to_pascal_case()
	group.add_theme_constant_override("separation", 6)
	var key := PanelContainer.new()
	key.add_theme_stylebox_override("panel", _keycap_style())
	var key_label := _make_label("KeyLabel", "[" + key_text + "]", 8, GOLD)
	key.add_child(key_label)
	group.add_child(key)
	var action := _make_label("ActionLabel", action_text, 8, MUTED)
	action.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	group.add_child(action)
	return group


func _refresh_overlay() -> void:
	var profile: Dictionary = _profile_store.call("get_profile") if _profile_store != null \
		and _profile_store.has_method("get_profile") else {}
	var display_name := ProfileIdentity.display_pharmacist_name(
		str(profile.get("pharmacist_name", ProfileIdentity.DEFAULT_PHARMACIST_NAME)))
	var character_id := PharmacistCharacterCatalog.resolve_character_id(
		str(profile.get("selected_character_id", PharmacistCharacterCatalog.default_character_id())))
	_profile_name.text = display_name
	var texture := PharmacistCharacterCatalog.portrait_texture_for_id(character_id)
	if texture != null:
		_profile_avatar.texture = texture
	var xp := maxi(0, int(_career_snapshot.get("clinical_xp", 0)))
	var current_rank := _rank_definition(_active_rank_index)
	_profile_subtitle.text = "%s • %s XP" % [
		str(current_rank.get("label", "Pharmacy Student")).to_upper(), _format_integer(xp)]
	_refresh_kpis()
	for index in _rank_buttons.size():
		_apply_rank_style(index)
	if _rank_preview != null:
		_update_rank_preview(_selected_rank_index)


func _refresh_kpis() -> void:
	var xp := maxi(0, int(_career_snapshot.get("clinical_xp", 0)))
	var next_rank: Dictionary = _career_progression.call("next_rank_definition")
	var next_threshold := maxi(xp, int(next_rank.get("minimum_xp", xp)))
	var xp_progress := 1.0 if next_threshold <= 0 else clampf(float(xp) / float(next_threshold), 0.0, 1.0)
	_set_ring("xp", xp_progress, str(xp))
	var xp_display := "%s CLINICAL XP" % _format_integer(xp) if next_rank.is_empty() \
		else "%s / %s XP" % [_format_integer(xp), _format_integer(next_threshold)]
	_set_kpi("xp", xp_display, "MAX RANK" if next_rank.is_empty() else "NEXT RANK")

	var safety_attempts := maxi(0, int(_career_snapshot.get("safety_attempts", 0)))
	var safety_rating := clampf(float(_career_snapshot.get("safety_rating", 0.0)), 0.0, 100.0)
	var safety_ratio := safety_rating / 100.0 if safety_attempts > 0 else 0.0
	var critical_errors := maxi(0, int(_career_snapshot.get("critical_errors", 0)))
	var safety_text := "—" if safety_attempts == 0 else "%d" % roundi(safety_rating)
	_set_ring("safety", safety_ratio, safety_text)
	var safety_value := "—" if safety_attempts == 0 else "%d%% SAFETY" % roundi(safety_rating)
	var safety_grade := "NO CASES" if safety_attempts == 0 else \
		"EXCELLENT" if safety_rating >= 90.0 else "ON TRACK" if safety_rating >= 75.0 else "REVIEW"
	_set_kpi("safety", safety_value, "%d CRITICAL ERRORS" % critical_errors, safety_grade)

	var accuracy_attempts := maxi(0, int(_career_snapshot.get("accuracy_attempts", 0)))
	var accuracy_value := "—"
	var accuracy_text := "PENDING SHIFT"
	var accuracy_progress := 0.0
	if accuracy_attempts > 0:
		accuracy_progress = clampf(float(_career_snapshot.get("accuracy_total", 0.0))
			/ float(accuracy_attempts) / 100.0, 0.0, 1.0)
		accuracy_value = "%d%%" % roundi(accuracy_progress * 100.0)
		accuracy_text = "SAVED SHIFT AVERAGE"
	_set_ring("accuracy", accuracy_progress, accuracy_value)
	_set_kpi("accuracy", accuracy_value, accuracy_text)


func _set_ring(key: String, progress: float, center_text: String) -> void:
	var values: Dictionary = _kpi_values.get(key, {})
	var ring := values.get("ring") as Control
	if ring != null:
		ring.set("progress", progress)
		ring.set("center_text", center_text)


func _set_kpi(key: String, value_text: String, subtitle_text: String,
		badge_text: String = "") -> void:
	var values: Dictionary = _kpi_values.get(key, {})
	var value := values.get("value") as Label
	var subtitle := values.get("subtitle") as Label
	if value != null:
		value.text = value_text
	if subtitle != null:
		subtitle.text = subtitle_text
	var pill := values.get("pill") as PanelContainer
	if pill != null and not badge_text.is_empty():
		var badge := pill.get_node_or_null("BadgeLabel") as Label
		if badge != null:
			badge.text = badge_text
			badge.add_theme_color_override("font_color",
				EMERALD if key == "safety" else GOLD)


func _rank_index(rank_id: String) -> int:
	for index in _rank_definitions.size():
		if str(_rank_definitions[index].get("rank_id", "")) == rank_id:
			return index
	return 0


func _rank_definition(index: int) -> Dictionary:
	if index < 0 or index >= _rank_definitions.size():
		return {}
	return _rank_definitions[index]


func _rank_requirement(index: int, rank: Dictionary) -> String:
	if index == _active_rank_index:
		return "CURRENT RANK  •  ACTIVE"
	if index < _active_rank_index:
		return "RANK ACHIEVED"
	var minimum_xp := maxi(0, int(rank.get("minimum_xp", 0)))
	var minimum_safety := clampi(int(rank.get("minimum_safety", 0)), 0, 100)
	var minimum_mastery := maxi(0, int(rank.get("minimum_competency_level", 2)))
	if minimum_mastery >= 4:
		return "UNLOCKS AT %s XP • FULL MASTERY" % _format_integer(minimum_xp)
	return "UNLOCKS AT %s XP • ≥%d%% SAFETY" % [
		_format_integer(minimum_xp), minimum_safety]


func _rank_progress_text() -> String:
	var xp := maxi(0, int(_career_snapshot.get("clinical_xp", 0)))
	var next_rank: Dictionary = _career_progression.call("next_rank_definition")
	var threshold := maxi(xp, int(next_rank.get("minimum_xp", xp)))
	return "%s / %s CLINICAL XP" % [_format_integer(xp), _format_integer(threshold)]


func _current_xp_progress() -> float:
	var xp := maxi(0, int(_career_snapshot.get("clinical_xp", 0)))
	var next_rank: Dictionary = _career_progression.call("next_rank_definition")
	var threshold := maxi(xp, int(next_rank.get("minimum_xp", xp)))
	return 1.0 if threshold <= 0 else clampf(float(xp) / float(threshold), 0.0, 1.0)


func _competency_mastery(tags: Array) -> int:
	var competencies: Dictionary = _career_snapshot.get("competencies", {})
	var mastery := 0
	for tag in tags:
		mastery = maxi(mastery, int(competencies.get(str(tag), 0)))
	return clampi(mastery, 0, 4)


func _on_rank_selected(index: int) -> void:
	if index < 0 or index >= _rank_buttons.size():
		return
	_selected_rank_index = index
	for card_index in _rank_buttons.size():
		_apply_rank_style(card_index)
	_update_rank_preview(index)


func _apply_rank_style(index: int) -> void:
	var button := _rank_buttons[index]
	var selected := index == _selected_rank_index
	var active := index == _active_rank_index
	button.add_theme_stylebox_override("normal", _rank_style(active, selected, false))
	button.add_theme_stylebox_override("hover", _rank_style(active, selected, true))
	button.add_theme_stylebox_override("focus", _rank_style(active, true, true))
	button.add_theme_stylebox_override("pressed", _rank_style(active, true, true))


func _rank_style(active: bool, selected: bool, hovered: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.055, 0.044, 0.95 if selected else 0.78)
	style.border_color = GOLD if selected or active else Color(EMERALD.r, EMERALD.g, EMERALD.b, 0.28)
	style.set_border_width_all(2 if active or selected else 1)
	style.border_width_left = 3 if active else 2 if selected else 1
	style.set_corner_radius_all(8)
	style.content_margin_left = 4.0
	style.content_margin_right = 4.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	if active:
		style.shadow_color = Color(EMERALD.r, EMERALD.g, EMERALD.b, 0.28)
		style.shadow_size = 5
		style.shadow_offset = Vector2.ZERO
	if hovered:
		style.bg_color = Color(0.03, 0.085, 0.064, 0.98)
	return style


func _update_rank_preview(index: int) -> void:
	var rank := _rank_definition(index)
	if rank.is_empty():
		return
	var context := str(rank.get("context", "")).strip_edges()
	if index == _active_rank_index:
		context = "ACTIVE TIER  •  " + context
	elif index < _active_rank_index:
		context = "UNLOCKED  •  " + context
	else:
		context = _rank_requirement(index, rank) + "\n" + context
	_rank_preview.text = context


func _focus_active_rank() -> void:
	if _rank_buttons.is_empty():
		return
	_rank_buttons[_active_rank_index].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		close_overlay()
		get_viewport().set_input_as_handled()
		return
	var direction := 0
	if event.is_action_pressed("ui_down"):
		direction = 1
	elif event.is_action_pressed("ui_up"):
		direction = -1
	if direction != 0 and not _rank_buttons.is_empty():
		_selected_rank_index = wrapi(_selected_rank_index + direction, 0, _rank_buttons.size())
		_on_rank_selected(_selected_rank_index)
		_rank_buttons[_selected_rank_index].grab_focus()
		get_viewport().set_input_as_handled()


func close_overlay() -> void:
	if _closing:
		return
	_closing = true
	if _open_tween != null and _open_tween.is_running():
		_open_tween.kill()
	var tween := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "modulate:a", 0.0, 0.14)
	tween.tween_callback(func() -> void:
		closed.emit()
		queue_free()
	)


func _divider() -> ColorRect:
	var line := ColorRect.new()
	line.name = "SectionRule"
	line.custom_minimum_size.y = 1.0
	line.color = Color(1.0, 1.0, 1.0, 0.12)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


func _make_progress_bar(node_name: String, value: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.name = node_name
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.value = clampf(value, 0.0, 1.0)
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", _progress_style(false))
	bar.add_theme_stylebox_override("fill", _progress_style(true))
	return bar


func _make_label(node_name: String, text_value: String, font_size: int,
		color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _frame_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.006, 0.022, 0.017, 0.96)
	style.border_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.42)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	style.shadow_size = 0
	return style


func _surface_style(accent: Color, alpha: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.01, 0.033, 0.026, 0.94)
	style.border_color = Color(accent.r, accent.g, accent.b, alpha)
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	style.shadow_size = 0
	return style


func _avatar_frame_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.05, 0.04, 1.0)
	style.border_color = GOLD
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	return style


func _button_style(active: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(EMERALD.r, EMERALD.g, EMERALD.b, 0.22 if active else 0.10)
	style.border_color = GOLD if active else Color(EMERALD.r, EMERALD.g, EMERALD.b, 0.55)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	return style


func _badge_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.12)
	style.border_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.38)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 5.0
	style.content_margin_right = 5.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	return style


func _keycap_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 1.0, 1.0, 0.055)
	style.border_color = Color(1.0, 1.0, 1.0, 0.18)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 7.0
	style.content_margin_right = 7.0
	style.content_margin_top = 3.0
	style.content_margin_bottom = 3.0
	return style


func _progress_style(filled: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = GOLD if filled else Color(1.0, 1.0, 1.0, 0.12)
	style.set_border_width_all(0)
	style.set_corner_radius_all(3)
	return style


func _format_integer(value: int) -> String:
	var digits := str(maxi(0, value))
	var result := ""
	while digits.length() > 3:
		result = "," + digits.substr(digits.length() - 3) + result
		digits = digits.substr(0, digits.length() - 3)
	return digits + result
