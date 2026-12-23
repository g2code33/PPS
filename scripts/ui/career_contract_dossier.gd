extends PanelContainer
class_name CareerContractDossier
## Persistent, lightweight live summary for a career contract. No blur or shader
## work is used: all surfaces are StyleBoxFlat panels and a single custom accent.

const GOLD := Color("#E0BA42")
const EMERALD := Color("#21B873")
const PAPER := Color("#F1F4EF")
const MUTED := Color("#9AAFA4")
const INK := Color("#07140F")
const PROFILE_IDENTITY := preload("res://scripts/profile/profile_identity.gd")
const CHARACTER_CATALOG := preload("res://scripts/profile/pharmacist_character_catalog.gd")

var _contract := {
	"mode_id": "career",
	"slot_name": "My First Career",
	"pharmacist_name": PROFILE_IDENTITY.DEFAULT_PHARMACIST_NAME,
	"character_id": CHARACTER_CATALOG.default_character_id(),
	"difficulty_tier": "student",
	"tier_label": "STUDENT",
	"xp_multiplier": 0.8,
	"facility_id": "dadmum_pharmacy",
	"facility_name": "DADMUM PHARMACY",
	"facility_note": "STARTER FACILITY · OPEN",
	"step": 1,
	"insight": "A new career starts with a clean clinical record and a supported first shift.",
}
var _mode_value: Label
var _mode_detail: Label
var _profile_value: Label
var _profile_detail: Label
var _profile_portrait: TextureRect
var _tier_value: Label
var _tier_detail: Label
var _facility_value: Label
var _facility_detail: Label
var _insight_step: Label
var _insight_body: Label


func _ready() -> void:
	name = "CareerContractDossier"
	custom_minimum_size = Vector2(460.0, 410.0)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", _panel_style())
	_build_content()
	_refresh()
	resized.connect(queue_redraw)
	queue_redraw()


func set_contract(values: Dictionary) -> void:
	for key in values:
		_contract[key] = values[key]
	if is_inside_tree() and is_instance_valid(_mode_value):
		_refresh()


func contract_value(key: String, fallback: Variant = null) -> Variant:
	return _contract.get(key, fallback)


func _build_content() -> void:
	var margins := MarginContainer.new()
	margins.name = "DossierMargins"
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margins.add_theme_constant_override("margin_left", 17)
	margins.add_theme_constant_override("margin_right", 17)
	margins.add_theme_constant_override("margin_top", 17)
	margins.add_theme_constant_override("margin_bottom", 14)
	margins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margins)

	var content := VBoxContainer.new()
	content.name = "DossierContent"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 9)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margins.add_child(content)

	var heading := HBoxContainer.new()
	heading.name = "DossierHeading"
	heading.custom_minimum_size.y = 28.0
	heading.add_theme_constant_override("separation", 8)
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(heading)
	var heading_copy := VBoxContainer.new()
	heading_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading_copy.add_theme_constant_override("separation", 1)
	heading_copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_child(heading_copy)
	var title := _label("CAREER CONTRACT DOSSIER", 11, PAPER)
	title.name = "DossierTitle"
	title.custom_minimum_size = Vector2(180.0, 15.0)
	heading_copy.add_child(title)
	var subhead := _label("LIVE SETUP TELEMETRY", 7, MUTED)
	subhead.name = "DossierSubhead"
	subhead.custom_minimum_size = Vector2(160.0, 12.0)
	heading_copy.add_child(subhead)
	var live := PanelContainer.new()
	live.name = "LiveBadge"
	live.custom_minimum_size = Vector2(50.0, 23.0)
	live.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	live.add_theme_stylebox_override("panel", _tile_style(Color(0.025, 0.11, 0.07, 0.92),
		Color(EMERALD.r, EMERALD.g, EMERALD.b, 0.48), 7, 5.0, 3.0))
	heading.add_child(live)
	var live_label := _label("LIVE", 8, EMERALD)
	live_label.custom_minimum_size = Vector2(38.0, 13.0)
	live_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	live.add_child(live_label)

	var grid := GridContainer.new()
	grid.name = "TelemetryGrid"
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(grid)

	var mode_tile := _make_tile(grid, "ModeTile", "01 · MODE")
	_mode_value = _label("CAREER MODE", 11, GOLD)
	_mode_value.name = "ModeValue"
	_mode_value.custom_minimum_size = Vector2(174.0, 19.0)
	_mode_value.clip_text = true
	mode_tile.add_child(_tile_spacer(3.0))
	mode_tile.add_child(_mode_value)
	_mode_detail = _label("SLOT · MY FIRST CAREER", 7, MUTED)
	_mode_detail.name = "ModeDetail"
	_mode_detail.custom_minimum_size = Vector2(174.0, 14.0)
	_mode_detail.clip_text = true
	mode_tile.add_child(_mode_detail)

	var identity_tile := _make_tile(grid, "IdentityTile", "02 · PHARMACIST")
	var identity_row := HBoxContainer.new()
	identity_row.name = "IdentityRow"
	identity_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	identity_row.add_theme_constant_override("separation", 8)
	identity_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity_tile.add_child(identity_row)
	var portrait_frame := PanelContainer.new()
	portrait_frame.name = "PortraitFrame"
	portrait_frame.custom_minimum_size = Vector2(48.0, 54.0)
	portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_frame.add_theme_stylebox_override("panel", _tile_style(
		Color(0.015, 0.035, 0.028, 1.0), Color(GOLD.r, GOLD.g, GOLD.b, 0.48), 8, 2.0, 2.0))

	_profile_portrait = TextureRect.new()
	_profile_portrait.name = "PharmacistPortrait"
	_profile_portrait.custom_minimum_size = Vector2(44.0, 50.0)
	_profile_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_profile_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_profile_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_frame.add_child(_profile_portrait)
	identity_row.add_child(portrait_frame)
	var identity_copy := VBoxContainer.new()
	identity_copy.name = "IdentityCopy"
	identity_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity_copy.alignment = BoxContainer.ALIGNMENT_CENTER
	identity_copy.add_theme_constant_override("separation", 2)
	identity_copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity_row.add_child(identity_copy)
	_profile_value = _label("DR. PHARMACIST", 9, PAPER)
	_profile_value.name = "PharmacistValue"
	_profile_value.custom_minimum_size = Vector2(120.0, 17.0)
	_profile_value.clip_text = true
	identity_copy.add_child(_profile_value)
	_profile_detail = _label("GHANAIAN PHARMACIST", 7, MUTED)
	_profile_detail.name = "PharmacistDetail"
	_profile_detail.custom_minimum_size = Vector2(120.0, 14.0)
	_profile_detail.clip_text = true
	identity_copy.add_child(_profile_detail)

	var tier_tile := _make_tile(grid, "DifficultyTile", "03 · CLINICAL TIER")
	_tier_value = _label("STUDENT", 11, PAPER)
	_tier_value.name = "DifficultyValue"
	_tier_value.custom_minimum_size = Vector2(174.0, 19.0)
	_tier_value.clip_text = true
	tier_tile.add_child(_tile_spacer(3.0))
	tier_tile.add_child(_tier_value)
	_tier_detail = _label("0.8× XP MULTIPLIER", 8, GOLD)
	_tier_detail.name = "DifficultyDetail"
	_tier_detail.custom_minimum_size = Vector2(174.0, 15.0)
	tier_tile.add_child(_tier_detail)

	var facility_tile := _make_tile(grid, "FacilityTile", "04 · FACILITY")
	_facility_value = _label("DADMUM PHARMACY", 9, PAPER)
	_facility_value.name = "FacilityValue"
	_facility_value.custom_minimum_size = Vector2(174.0, 19.0)
	_facility_value.clip_text = true
	facility_tile.add_child(_tile_spacer(3.0))
	facility_tile.add_child(_facility_value)
	_facility_detail = _label("STARTER FACILITY · OPEN", 7, EMERALD)
	_facility_detail.name = "FacilityDetail"
	_facility_detail.custom_minimum_size = Vector2(174.0, 15.0)
	_facility_detail.clip_text = true
	facility_tile.add_child(_facility_detail)

	var insight_card := PanelContainer.new()
	insight_card.name = "StepInsight"
	insight_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insight_card.custom_minimum_size.y = 76.0
	insight_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	insight_card.add_theme_stylebox_override("panel", _tile_style(
		Color(0.025, 0.075, 0.055, 0.96), Color(EMERALD.r, EMERALD.g, EMERALD.b, 0.25), 9, 10.0, 8.0))
	content.add_child(insight_card)
	var insight_content := VBoxContainer.new()
	insight_content.add_theme_constant_override("separation", 3)
	insight_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	insight_card.add_child(insight_content)
	_insight_step = _label("STEP 01 INSIGHT", 7, EMERALD)
	_insight_step.name = "InsightStep"
	_insight_step.custom_minimum_size = Vector2(180.0, 12.0)
	insight_content.add_child(_insight_step)
	_insight_body = _label("A new career starts with a clean clinical record and a supported first shift.", 9, PAPER)
	_insight_body.name = "InsightText"
	_insight_body.custom_minimum_size = Vector2(385.0, 36.0)
	_insight_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_insight_body.clip_text = true
	insight_content.add_child(_insight_body)

	var footer := _label("PPS  ·  CONTRACT VALUES UPDATE AS YOU BUILD", 7, MUTED)
	footer.name = "DossierFooter"
	footer.custom_minimum_size = Vector2(360.0, 12.0)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	content.add_child(footer)


func _make_tile(parent: Control, tile_name: String, title_text: String) -> VBoxContainer:
	var tile := PanelContainer.new()
	tile.name = tile_name
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tile.custom_minimum_size = Vector2(0.0, 102.0)
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_theme_stylebox_override("panel", _tile_style(
		Color(0.015, 0.045, 0.034, 0.97), Color(0.30, 0.48, 0.38, 0.42), 9, 10.0, 8.0))
	parent.add_child(tile)
	var copy := VBoxContainer.new()
	copy.name = "%sContent" % tile_name
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.size_flags_vertical = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 1)
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(copy)
	var heading := _label(title_text, 7, MUTED)
	heading.name = "TileHeading"
	heading.custom_minimum_size = Vector2(164.0, 12.0)
	copy.add_child(heading)
	return copy


func _refresh() -> void:
	var mode_id := str(_contract.get("mode_id", "career"))
	var mode_label := "LOCUM MODE" if mode_id == "locum" else "CAREER MODE"
	_mode_value.text = mode_label
	var slot := str(_contract.get("slot_name", "My First Career")).strip_edges()
	_mode_detail.text = ("SLOT · %s" % (slot if not slot.is_empty() else "NEW CAREER")).to_upper()
	var bare_name := PROFILE_IDENTITY.normalize_pharmacist_name(
		str(_contract.get("pharmacist_name", PROFILE_IDENTITY.DEFAULT_PHARMACIST_NAME)))
	_profile_value.text = PROFILE_IDENTITY.display_pharmacist_name(bare_name)
	var character := CHARACTER_CATALOG.character_for_id(str(_contract.get("character_id", "")))
	_profile_detail.text = str(character.get("display_name", "GHANAIAN PHARMACIST")).to_upper()
	_profile_portrait.texture = CHARACTER_CATALOG.portrait_texture_for_id(
		str(_contract.get("character_id", "")))
	_tier_value.text = str(_contract.get("tier_label", "STUDENT")).to_upper()
	var multiplier := float(_contract.get("xp_multiplier", 0.8))
	_tier_detail.text = "%.1f× XP MULTIPLIER" % multiplier
	_facility_value.text = str(_contract.get("facility_name", "DADMUM PHARMACY")).to_upper()
	_facility_detail.text = str(_contract.get("facility_note", "STARTER FACILITY · OPEN")).to_upper()
	_insight_step.text = "STEP %02d INSIGHT" % int(_contract.get("step", 1))
	_insight_body.text = str(_contract.get("insight", ""))
	_insight_body.tooltip_text = _insight_body.text
	queue_redraw()


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.08, 0.07, 0.94)
	style.border_color = Color("#A98D43")
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	style.anti_aliasing = true
	return style


func _tile_style(background: Color, border: Color, radius: int,
		margin_h: float, margin_v: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin_h
	style.content_margin_right = margin_h
	style.content_margin_top = margin_v
	style.content_margin_bottom = margin_v
	style.anti_aliasing = true
	return style


func _label(text_value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _tile_spacer(height: float) -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size.y = height
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return spacer


func _draw() -> void:
	var usable_width := maxf(0.0, size.x - 24.0)
	if usable_width <= 0.0:
		return
	var sections := maxi(1, ceili(usable_width / 4.0))
	for index in range(sections):
		var from_x := 12.0 + usable_width * float(index) / float(sections)
		var to_x := 12.0 + usable_width * float(index + 1) / float(sections)
		var blend := (float(index) + 0.5) / float(sections)
		var tint := EMERALD.lerp(GOLD, blend)
		draw_line(Vector2(from_x, 1.5), Vector2(to_x, 1.5), tint, 3.0, true)
