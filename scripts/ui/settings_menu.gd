extends Control
## Four-tab settings command center. User-facing changes are applied live and
## persisted through the existing SaveManager, AudioKit, UiSettings and graphics
## services; this screen is deliberately a scene node, not another autoload.

const BACK := "res://scenes/ui/main_menu.tscn"
const DISPLAY_CONFIG := "user://pps_ui_settings.cfg"
const PLAYER_SETTINGS_CONFIG := "user://player_settings.cfg"
const CAMERA_SETTINGS_SCHEMA := 1
const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")
const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const GraphicsQuality := preload("res://scripts/graphics/graphics_quality.gd")

const QUALITY_LABELS := [
	"PERFORMANCE · HD 520",
	"BALANCED · 1080p",
	"HIGH CLARITY · 1440p",
]
const DISPLAY_MODES := ["Windowed", "Fullscreen", "Borderless"]
const FPS_CHOICES := [0, 30, 60, 90, 120, -1]
const FPS_LABELS := ["Use preset", "30 FPS", "60 FPS", "90 FPS", "120 FPS", "Uncapped"]
const SHADOW_CHOICES := ["auto", "off", "low", "balanced", "high"]
const SHADOW_LABELS := ["Preset default", "Off", "Low", "Balanced", "High"]
const VOICE_MODES := ["cadence", "tts", "off"]
const REBIND_ACTIONS := [
	{"action": "move_forward", "label": "MOVE FORWARD"},
	{"action": "move_back", "label": "MOVE BACK"},
	{"action": "move_left", "label": "MOVE LEFT"},
	{"action": "move_right", "label": "MOVE RIGHT"},
	{"action": "sprint", "label": "SPRINT"},
	{"action": "interact", "label": "INTERACT"},
	{"action": "carry", "label": "CARRY / PLACE"},
	{"action": "patient_console", "label": "PATIENT CONSOLE"},
	{"action": "toggle_perspective", "label": "CHANGE VIEW"},
	{"action": "camera_shoulder", "label": "SWAP SHOULDER"},
	{"action": "camera_reset", "label": "RESET CAMERA"},
	{"action": "pause", "label": "PAUSE / MENU"},
]
const SETTING_INFO := {
	"audio.master": {
		"impact": "Sets the final output level for every game bus, including dialogue and music.",
		"badge": "GLOBAL MIX",
	},
	"audio.interface": {
		"impact": "Controls interface cues and pharmacy object effects without changing the music mix.",
		"badge": "UI + OBJECTS",
	},
	"audio.music": {
		"impact": "Adjusts the existing menu soundtrack. Consultations remain free of background music.",
		"badge": "MENU SOUNDTRACK",
	},
	"audio.ambience": {
		"impact": "Sets the pharmacy room bed on its existing ambience bus.",
		"badge": "ROOM TONE",
	},
	"audio.voice": {
		"impact": "Choose warm cadence, operating-system speech, or text-only dialogue.",
		"badge": "DIALOGUE ACCESS",
	},
	"audio.spatial": {
		"impact": "Turns positioned world sounds on or off; interface sounds remain available.",
		"badge": "SPATIAL AUDIO",
	},
	"audio.mute": {
		"impact": "Mutes the master output. Use the master slider to change level without muting.",
		"badge": "MASTER MUTE",
	},
	"display.quality": {
		"impact": "The preset sets 3D render scale, shadow budget, frame cap and anti-aliasing together.",
		"badge": "HD 520 SAFE",
	},
	"display.mode": {
		"impact": "Window mode changes apply immediately. Resolution is available only in windowed mode.",
		"badge": "DISPLAY",
	},
	"display.resolution": {
		"impact": "Changes the window size; the 2D interface continues to render at full resolution.",
		"badge": "WINDOW ONLY",
	},
	"display.render_scale": {
		"impact": "Lower 3D scale can recover frame time on Intel HD 520; UI text stays sharp.",
		"badge": "GPU BUDGET",
	},
	"display.fps": {
		"impact": "A sensible cap reduces heat and frame-time swings on integrated graphics.",
		"badge": "FRAME PACING",
	},
	"display.vsync": {
		"impact": "Synchronizes presentation with the display to reduce tearing.",
		"badge": "PRESENTATION",
	},
	"display.shadows": {
		"impact": "Shadow atlas size and filtering trade scene definition for GPU time.",
		"badge": "GPU BUDGET",
	},
	"display.brightness": {
		"impact": "Adjusts scene brightness for the active pharmacy environment.",
		"badge": "COMFORT",
	},
	"display.gamma": {
		"impact": "Tunes scene contrast around mid-tones; keep the calibration near 1.00 for neutral output.",
		"badge": "CALIBRATION",
	},
	"display.scale": {
		"impact": "Scales the interface without changing the 3D render resolution.",
		"badge": "READABILITY",
	},
	"display.motion": {
		"impact": "Reduces decorative motion and softens menu transitions.",
		"badge": "COMFORT",
	},
	"camera.perspective": {
		"impact": "Sets the preferred starting view. V still swaps perspective during play.",
		"badge": "CAMERA RIG",
	},
	"camera.shoulder": {
		"impact": "Sets the default over-shoulder offset for third-person view.",
		"badge": "CAMERA RIG",
	},
	"camera.fov": {
		"impact": "A 55–80 degree field of view balances peripheral context and comfortable perspective.",
		"badge": "COMFORT FIRST",
	},
	"camera.sensitivity": {
		"impact": "Scales mouse and stick look response. Lower values make small adjustments easier.",
		"badge": "PERSONAL FEEL",
	},
	"camera.invert": {
		"impact": "Reverses vertical look input while leaving horizontal look unchanged.",
		"badge": "PERSONAL FEEL",
	},
	"camera.motion": {
		"impact": "Subtle camera breathing is opt-in and remains off by default for comfort.",
		"badge": "MOTION OPTIONAL",
	},
	"camera.guidance": {
		"impact": "Controls concise contextual interaction hints in the pharmacy HUD.",
		"badge": "CLINICAL SUPPORT",
	},
	"controls.rebind": {
		"impact": "Select a keycap, then press a unique keyboard key. Non-keyboard bindings are retained.",
		"badge": "INPUT MAP",
	},
	"access.typewriter": {
		"impact": "Sets patient dialogue reveal speed in characters per second.",
		"badge": "DIALOGUE ACCESS",
	},
	"access.text_scale": {
		"impact": "Scales dialogue and alert typography while keeping the interface layout intact.",
		"badge": "READABILITY",
	},
	"access.contrast": {
		"impact": "Adds a stronger border and darker plate to in-shift clinical alerts.",
		"badge": "ALERT CLARITY",
	},
}

const ACCENT := Color(0.878431, 0.729412, 0.258824, 1.0)
const EMERALD := Color(0.129412, 0.721569, 0.45098, 1.0)
const INK := Color(0.025, 0.042, 0.038, 0.96)
const PAPER := Color(0.94, 0.97, 0.95, 1.0)
const MUTED := Color(0.66, 0.74, 0.70, 1.0)


## Bento row selection is a lightweight HBoxContainer outline with a diamond
## cursor. Existing row paths stay intact, with transparent resting surfaces.
class SettingsBentoRow extends HBoxContainer:
	var _hovered := false
	var _active := false

	func configure_row() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
		custom_minimum_size.y = maxf(custom_minimum_size.y, 48.0)
		if not mouse_entered.is_connected(_on_mouse_entered):
			mouse_entered.connect(_on_mouse_entered)
		if not mouse_exited.is_connected(_on_mouse_exited):
			mouse_exited.connect(_on_mouse_exited)
		add_theme_constant_override("separation", 8)
		queue_redraw()

	func set_active(value: bool) -> void:
		_active = value
		queue_redraw()

	func _on_mouse_entered() -> void:
		_hovered = true
		queue_redraw()

	func _on_mouse_exited() -> void:
		_hovered = false
		queue_redraw()

	func _draw() -> void:
		if not _active and not _hovered or size.x <= 2.0 or size.y <= 2.0:
			return
		var outline := _rounded_outline(Rect2(Vector2(0.75, 0.75),
			size - Vector2(1.5, 1.5)), 5.0)
		var tint := ACCENT if _active else Color(EMERALD.r, EMERALD.g, EMERALD.b, 0.58)
		if outline.size() > 1:
			draw_polyline(outline, tint, 1.0, true)
		if _active:
			var center_y := size.y * 0.5
			draw_colored_polygon(PackedVector2Array([
				Vector2(7.0, center_y), Vector2(12.0, center_y - 5.0),
				Vector2(17.0, center_y), Vector2(12.0, center_y + 5.0),
			]), ACCENT)

	func _rounded_outline(rect: Rect2, radius: float) -> PackedVector2Array:
		var points := PackedVector2Array()
		var r := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
		var corners := [
			[Vector2(rect.position.x + r, rect.position.y + r), 180.0],
			[Vector2(rect.end.x - r, rect.position.y + r), 270.0],
			[Vector2(rect.end.x - r, rect.end.y - r), 0.0],
			[Vector2(rect.position.x + r, rect.end.y - r), 90.0],
		]
		for corner in corners:
			var center: Vector2 = corner[0]
			var start_angle := float(corner[1])
			for index in range(7):
				var angle := deg_to_rad(start_angle + 90.0 * float(index) / 6.0)
				points.append(center + Vector2(cos(angle), sin(angle)) * r)
		points.append(points[0])
		return points


## The slider readout is a lightweight 20-segment meter, not a texture or shader.
class SegmentMeter extends Control:
	var low := 0.0
	var high := 100.0
	var amount := 0.0

	func configure(value: float, minimum: float, maximum: float) -> void:
		low = minimum
		high = maxf(minimum + 0.0001, maximum)
		set_value(value)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()

	func set_value(value: float) -> void:
		amount = clampf((value - low) / maxf(high - low, 0.0001), 0.0, 1.0)
		queue_redraw()

	func _draw() -> void:
		var count := 20
		var gap := 2.0
		var inset := 2.0
		var segment_width := maxf(2.0, (size.x - inset * 2.0 - gap * float(count - 1)) / float(count))
		var segment_height := minf(12.0, size.y - 4.0)
		var y := (size.y - segment_height) * 0.5
		for index in count:
			var x := inset + float(index) * (segment_width + gap)
			var active := (float(index) + 1.0) / float(count) <= amount + 0.0001
			var color := Color(0.14, 0.24, 0.19, 0.72)
			if active:
				var ratio := float(index) / float(count - 1)
				color = Color(0.20, 0.72, 0.42, 1.0).lerp(ACCENT, clampf((ratio - 0.72) / 0.28, 0.0, 0.72))
			draw_rect(Rect2(Vector2(x, y), Vector2(segment_width, segment_height)), color, true)


## Custom vector tab glyphs and the four small inspector diagrams are deliberately
## CanvasItem drawings: no screen sampling, blur pass or texture atlas required.
class TabGlyph extends Control:
	var kind := "sound"
	var tint := PAPER

	func _draw() -> void:
		var c := size * 0.5
		var stroke := maxf(1.4, size.x * 0.075)
		match kind:
			"sound":
				draw_colored_polygon(PackedVector2Array([
					Vector2(c.x - 9, c.y - 4), Vector2(c.x - 4, c.y - 4),
					Vector2(c.x + 2, c.y - 9), Vector2(c.x + 2, c.y + 9),
					Vector2(c.x - 4, c.y + 4), Vector2(c.x - 9, c.y + 4),
				]), tint)
				draw_arc(Vector2(c.x + 1, c.y), 8.0, -0.92, 0.92, 20, tint, stroke, true)
				draw_arc(Vector2(c.x + 1, c.y), 12.0, -0.85, 0.85, 20,
					Color(tint.r, tint.g, tint.b, 0.62), stroke, true)
			"display":
				draw_rect(Rect2(c.x - 12, c.y - 8, 24, 16), tint, false, stroke, true)
				draw_line(Vector2(c.x - 5, c.y + 12), Vector2(c.x + 5, c.y + 12), tint, stroke, true)
				draw_line(Vector2(c.x, c.y + 8), Vector2(c.x, c.y + 12), tint, stroke, true)
			"camera":
				draw_rect(Rect2(c.x - 12, c.y - 7, 24, 15), tint, false, stroke, true)
				draw_line(Vector2(c.x - 7, c.y - 8), Vector2(c.x - 3, c.y - 12), tint, stroke, true)
				draw_line(Vector2(c.x - 3, c.y - 12), Vector2(c.x + 1, c.y - 8), tint, stroke, true)
				draw_arc(c, 4.5, 0.0, TAU, 28, tint, stroke, true)
			"controls":
				draw_line(Vector2(c.x - 10, c.y), Vector2(c.x + 10, c.y), tint, stroke, true)
				draw_line(Vector2(c.x, c.y - 10), Vector2(c.x, c.y + 10), tint, stroke, true)
				draw_colored_polygon(PackedVector2Array([
					Vector2(c.x - 10, c.y), Vector2(c.x - 5, c.y - 3), Vector2(c.x - 5, c.y + 3),
				]), tint)
				draw_colored_polygon(PackedVector2Array([
					Vector2(c.x + 10, c.y), Vector2(c.x + 5, c.y - 3), Vector2(c.x + 5, c.y + 3),
				]), tint)
				draw_colored_polygon(PackedVector2Array([
					Vector2(c.x, c.y - 10), Vector2(c.x - 3, c.y - 5), Vector2(c.x + 3, c.y - 5),
				]), tint)
				draw_colored_polygon(PackedVector2Array([
					Vector2(c.x, c.y + 10), Vector2(c.x - 3, c.y + 5), Vector2(c.x + 3, c.y + 5),
				]), tint)

	func set_style(active: bool) -> void:
		tint = ACCENT if active else Color(0.80, 0.87, 0.83, 0.95)
		queue_redraw()


class InspectorCanvas extends Control:
	var mode := 0
	var fov := 65.0
	var first_person := false
	var left_shoulder := false
	var text_scale := 1.0
	var high_contrast := false
	var phase := 0.0
	var _redraw_elapsed := 0.0

	func set_state(next_mode: int, next_fov: float, is_first_person: bool,
			is_left_shoulder: bool, next_text_scale: float, contrast: bool) -> void:
		mode = next_mode
		fov = next_fov
		first_person = is_first_person
		left_shoulder = is_left_shoulder
		text_scale = next_text_scale
		high_contrast = contrast
		queue_redraw()

	func _process(delta: float) -> void:
		_redraw_elapsed += delta
		if mode == 0:
			phase += delta
			if _redraw_elapsed >= 0.08:
				_redraw_elapsed = 0.0
				queue_redraw()
		elif mode == 1 and _redraw_elapsed >= 0.35:
			_redraw_elapsed = 0.0
			queue_redraw()

	func _draw() -> void:
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color(0.012, 0.038, 0.030, 0.96)
		plate.border_color = Color(0.31, 0.52, 0.41, 0.54)
		plate.set_border_width_all(1)
		plate.set_corner_radius_all(5)
		draw_style_box(plate, Rect2(Vector2.ZERO, size))
		match mode:
			0: _draw_equalizer()
			1: _draw_frame_budget()
			2: _draw_camera_rig()
			_: _draw_accessibility_preview()

	func _draw_equalizer() -> void:
		var count := 26
		var left := 20.0
		var top := 24.0
		var area_width := maxf(40.0, size.x - 40.0)
		var area_height := maxf(70.0, size.y - 66.0)
		var gap := 4.0
		var bar_width := maxf(2.0, (area_width - float(count - 1) * gap) / float(count))
		for index in count:
			var envelope := 0.22 + 0.70 * absf(sin(float(index) * 0.42 + phase * 2.4))
			var height := area_height * envelope
			var x := left + float(index) * (bar_width + gap)
			var y := top + area_height - height
			var fill := Color(0.16, 0.70, 0.43, 0.86).lerp(ACCENT, float(index) / float(count) * 0.42)
			draw_rect(Rect2(Vector2(x, y), Vector2(bar_width, height)), fill, true)
		var font := get_theme_default_font()
		if font != null:
			draw_string(font, Vector2(20, size.y - 18), "MIX BUS · LIVE", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MUTED)
			draw_string(font, Vector2(size.x - 20, size.y - 18), "20-BAND", HORIZONTAL_ALIGNMENT_RIGHT, -1, 10, ACCENT)

	func _draw_frame_budget() -> void:
		var left := 22.0
		var top := 34.0
		var width := maxf(80.0, size.x - 44.0)
		var fps := Engine.get_frames_per_second()
		var budget := clampf(float(fps) / 60.0, 0.08, 1.0) if fps > 0 else 0.52
		var rail := Rect2(Vector2(left, top), Vector2(width, 16.0))
		draw_rect(rail, Color(0.15, 0.24, 0.20, 1.0), true)
		draw_rect(Rect2(rail.position, Vector2(width * budget, rail.size.y)), EMERALD, true)
		for mark in range(1, 5):
			var x := left + width * float(mark) / 5.0
			draw_line(Vector2(x, top - 4.0), Vector2(x, top + 20.0), Color(0.02, 0.06, 0.04, 0.78), 1.0)
		var font := get_theme_default_font()
		if font != null:
			draw_string(font, Vector2(left, top + 48.0), "FRAME BUDGET", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, PAPER)
			draw_string(font, Vector2(size.x - left, top + 48.0), "%d FPS" % fps,
				HORIZONTAL_ALIGNMENT_RIGHT, -1, 11, ACCENT)
			draw_string(font, Vector2(left, size.y - 23.0),
				"3D SCALE  %.0f%%" % (get_viewport().scaling_3d_scale * 100.0),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MUTED)
			draw_string(font, Vector2(size.x - left, size.y - 23.0),
				"CAP  %s" % ("OPEN" if Engine.max_fps <= 0 else str(Engine.max_fps)),
				HORIZONTAL_ALIGNMENT_RIGHT, -1, 10, MUTED)

	func _draw_camera_rig() -> void:
		var origin := Vector2(size.x * 0.28, size.y * 0.53)
		var lens := origin + Vector2(14.0, 0.0)
		var half_angle := deg_to_rad(fov * 0.5)
		var ray_length := minf(size.x * 0.52, size.y * 0.68)
		var ray_a := lens + Vector2(cos(half_angle), -sin(half_angle)) * ray_length
		var ray_b := lens + Vector2(cos(half_angle), sin(half_angle)) * ray_length
		draw_colored_polygon(PackedVector2Array([lens, ray_a, ray_b]), Color(0.13, 0.62, 0.37, 0.18))
		draw_line(lens, ray_a, ACCENT, 1.5, true)
		draw_line(lens, ray_b, ACCENT, 1.5, true)
		draw_line(lens, Vector2(size.x - 22.0, lens.y), Color(0.58, 0.70, 0.63, 0.5), 1.0, true)
		draw_rect(Rect2(origin.x - 11.0, origin.y - 12.0, 22.0, 24.0), PAPER, false, 1.8, true)
		draw_circle(lens, 4.0, ACCENT)
		var side_shift := -9.0 if left_shoulder else 9.0
		draw_circle(Vector2(size.x * 0.70 + side_shift, origin.y + 26.0), 8.0,
			Color(0.76, 0.84, 0.79, 0.84))
		draw_line(Vector2(size.x * 0.70 + side_shift, origin.y + 34.0),
			Vector2(size.x * 0.70 + side_shift, origin.y + 58.0), MUTED, 2.0, true)
		var font := get_theme_default_font()
		if font != null:
			draw_string(font, Vector2(18, 20), "%d° FIELD OF VIEW" % int(fov),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ACCENT)
			draw_string(font, Vector2(18, size.y - 17.0),
				"%s  ·  %s SHOULDER" % ["FIRST PERSON" if first_person else "THIRD PERSON",
					"LEFT" if left_shoulder else "RIGHT"],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 9, MUTED)

	func _draw_accessibility_preview() -> void:
		var panel := Rect2(Vector2(18.0, 20.0), Vector2(maxf(120.0, size.x - 36.0), size.y - 40.0))
		var preview := StyleBoxFlat.new()
		preview.bg_color = Color(0.015, 0.035, 0.03, 1.0) if high_contrast else Color(0.045, 0.085, 0.066, 0.95)
		preview.border_color = Color(1.0, 0.94, 0.66, 1.0) if high_contrast else EMERALD
		preview.set_border_width_all(2 if high_contrast else 1)
		preview.set_corner_radius_all(5)
		draw_style_box(preview, panel)
		var font := get_theme_default_font()
		if font != null:
			var scale_size := int(round(13.0 * text_scale))
			draw_string(font, panel.position + Vector2(14.0, 28.0), "CLINICAL GUIDANCE",
				HORIZONTAL_ALIGNMENT_LEFT, panel.size.x - 28.0, 9, ACCENT)
			draw_string(font, panel.position + Vector2(14.0, 58.0), "Check the patient,\nthen verify the medicine.",
				HORIZONTAL_ALIGNMENT_LEFT, panel.size.x - 28.0, scale_size,
				Color(1.0, 1.0, 1.0, 1.0) if high_contrast else PAPER)
			draw_string(font, panel.position + Vector2(14.0, panel.size.y - 14.0),
				"TEXT %d%%  ·  %s ALERTS" % [int(text_scale * 100.0), "HIGH CONTRAST" if high_contrast else "STANDARD"],
				HORIZONTAL_ALIGNMENT_LEFT, panel.size.x - 28.0, 9, MUTED)


const AUDIO_CARD := "SafeArea/Column/Scroll/Body/AudioCard/VBox"
const DISPLAY_CARD := "SafeArea/Column/Scroll/Body/DisplayCard/VBox"

var _loading := true
var _reset_confirmation_armed := false
var _reset_confirmation_timer: Timer
var _binding_action := ""
var _returning := false
var _current_tab := 0
var _focused_setting := ""
var _focus_rows: Dictionary = {}
var _binding_buttons: Dictionary = {}
var _meters: Dictionary = {}
var _meter_labels: Dictionary = {}
var _saved_tween: Tween
var _back_tween: Tween
var _telemetry_elapsed := 0.0
var _legacy_ambience: float = 45.0
var _compact_layout := false

@onready var _kit: Node = $AudioKit
@onready var _master: HSlider = $SafeArea/Column/Scroll/Body/AudioCard/VBox/MasterRow/MasterSlider
@onready var _sfx: HSlider = $SafeArea/Column/Scroll/Body/AudioCard/VBox/SfxRow/SfxSlider
@onready var _music: HSlider = $SafeArea/Column/Scroll/Body/AudioCard/VBox/MusicRow/MusicSlider
@onready var _ambience: HSlider = $SafeArea/Column/Scroll/Body/AudioCard/VBox/AmbienceRow/AmbienceSlider
@onready var _voice_mode: OptionButton = $SafeArea/Column/Scroll/Body/AudioCard/VBox/VoiceModeRow/VoiceModeOption
@onready var _master_value: Label = $SafeArea/Column/Scroll/Body/AudioCard/VBox/MasterRow/MasterValue
@onready var _sfx_value: Label = $SafeArea/Column/Scroll/Body/AudioCard/VBox/SfxRow/SfxValue
@onready var _music_value: Label = $SafeArea/Column/Scroll/Body/AudioCard/VBox/MusicRow/MusicValue
@onready var _ambience_value: Label = $SafeArea/Column/Scroll/Body/AudioCard/VBox/AmbienceRow/AmbienceValue
@onready var _mute: CheckButton = $SafeArea/Column/Scroll/Body/AudioCard/VBox/MuteRow/Mute
@onready var _spatial: CheckButton = $SafeArea/Column/Scroll/Body/AudioCard/VBox/SpatialRow/SpatialAudio
@onready var _quality: OptionButton = $SafeArea/Column/Scroll/Body/DisplayCard/VBox/QualityRow/QualityOption
@onready var _window_mode: OptionButton = $SafeArea/Column/Scroll/Body/DisplayCard/VBox/WindowRow/WindowOption
@onready var _resolution: OptionButton = $SafeArea/Column/Scroll/Body/DisplayCard/VBox/ResolutionRow/ResolutionOption
@onready var _resolution_note: Label = $SafeArea/Column/Scroll/Body/DisplayCard/VBox/ResolutionNote
@onready var _scale: OptionButton = $SafeArea/Column/Scroll/Body/DisplayCard/VBox/ScaleRow/ScaleOption
@onready var _reduced_motion: CheckButton = $SafeArea/Column/Scroll/Body/DisplayCard/VBox/MotionRow/ReducedMotion
@onready var _reset_save_button: Button = $SafeArea/Column/Scroll/Body/DisplayCard/VBox/ResetSave
@onready var _render_scale: HSlider = $SafeArea/Column/Scroll/Body/DisplayCard/VBox/RenderScaleRow/RenderScaleSlider
@onready var _fps_cap: OptionButton = $SafeArea/Column/Scroll/Body/DisplayCard/VBox/FpsCapRow/FpsCapOption
@onready var _vsync: CheckButton = $SafeArea/Column/Scroll/Body/DisplayCard/VBox/VsyncRow/Vsync
@onready var _shadow_quality: OptionButton = $SafeArea/Column/Scroll/Body/DisplayCard/VBox/ShadowRow/ShadowOption
@onready var _brightness: HSlider = $SafeArea/Column/Scroll/Body/DisplayCard/VBox/BrightnessRow/BrightnessSlider
@onready var _gamma: HSlider = $SafeArea/Column/Scroll/Body/DisplayCard/VBox/GammaRow/GammaSlider
@onready var _camera_perspective: OptionButton = $SafeArea/Column/Scroll/Body/CameraCard/VBox/PerspectiveRow/PerspectiveOption
@onready var _camera_shoulder: OptionButton = $SafeArea/Column/Scroll/Body/CameraCard/VBox/ShoulderRow/ShoulderOption
@onready var _fov: HSlider = $SafeArea/Column/Scroll/Body/CameraCard/VBox/FovRow/FovSlider
@onready var _fov_value: Label = $SafeArea/Column/Scroll/Body/CameraCard/VBox/FovRow/FovValue
@onready var _sensitivity: HSlider = $SafeArea/Column/Scroll/Body/CameraCard/VBox/SensitivityRow/SensitivitySlider
@onready var _sensitivity_value: Label = $SafeArea/Column/Scroll/Body/CameraCard/VBox/SensitivityRow/SensitivityValue
@onready var _invert_y: CheckButton = $SafeArea/Column/Scroll/Body/CameraCard/VBox/InvertRow/InvertY
@onready var _camera_motion: CheckButton = $SafeArea/Column/Scroll/Body/CameraCard/VBox/MotionToggleRow/CameraMotion
@onready var _clinical_guidance: CheckButton = $SafeArea/Column/Scroll/Body/CameraCard/VBox/GuidanceRow/ClinicalGuidance
@onready var _controls_text: Label = $SafeArea/Column/Scroll/Body/ControlsCard/VBox/ControlsText
@onready var _rebind_grid: GridContainer = $SafeArea/Column/Scroll/Body/ControlsCard/VBox/RebindGrid
@onready var _typewriter: HSlider = $SafeArea/Column/Scroll/Body/ControlsCard/VBox/TypewriterRow/TypewriterSlider
@onready var _typewriter_value: Label = $SafeArea/Column/Scroll/Body/ControlsCard/VBox/TypewriterRow/TypewriterValue
@onready var _text_scale: HSlider = $SafeArea/Column/Scroll/Body/ControlsCard/VBox/TextScaleRow/TextScaleSlider
@onready var _text_scale_value: Label = $SafeArea/Column/Scroll/Body/ControlsCard/VBox/TextScaleRow/TextScaleValue
@onready var _high_contrast: CheckButton = $SafeArea/Column/Scroll/Body/ControlsCard/VBox/HighContrastRow/HighContrastAlerts
@onready var _gpu_label: Label = $SafeArea/Column/Header/GpuPill/Label
@onready var _saved_pill: PanelContainer = $SafeArea/Column/Header/SavedPill
@onready var _saved_label: Label = $SafeArea/Column/Header/SavedPill/Label
@onready var _back_button: Button = $SafeArea/Column/Header/Back
@onready var _inspector_title: Label = $SafeArea/Column/Inspector/VBox/InspectorTitle
@onready var _inspector_subtitle: Label = $SafeArea/Column/Inspector/VBox/InspectorSubtitle
@onready var _visualizer_host: Control = $SafeArea/Column/Inspector/VBox/VisualizerHost
@onready var _audio_test_button: Button = $SafeArea/Column/Inspector/VBox/AudioTestButton
@onready var _impact_text: Label = $SafeArea/Column/Inspector/VBox/ImpactText
@onready var _recommendation_label: Label = $SafeArea/Column/Inspector/VBox/RecommendationBadge/Label
@onready var _telemetry: Label = $SafeArea/Column/Inspector/VBox/Telemetry
@onready var _reset_tab_button: Button = $SafeArea/Column/Footer/ResetTabDefaults
@onready var _apply_return_button: Button = $SafeArea/Column/Footer/ApplyReturn
@onready var _section_cards: Array[Control] = [
	$SafeArea/Column/Scroll/Body/AudioCard,
	$SafeArea/Column/Scroll/Body/DisplayCard,
	$SafeArea/Column/Scroll/Body/CameraCard,
	$SafeArea/Column/Scroll/Body/ControlsCard,
]
@onready var _section_tabs: Array[Button] = [
	$SafeArea/Column/Tabs/SoundTab,
	$SafeArea/Column/Tabs/DisplayTab,
	$SafeArea/Column/Tabs/CameraTab,
	$SafeArea/Column/Tabs/ControlsTab,
]
@onready var _glyphs: Array[TabGlyph] = []
var _visualizer: InspectorCanvas
var _tab_indicators: Array[Control] = []


func _save_manager() -> Node:
	return get_node_or_null("/root/SaveManager")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UiSettings.apply_ui_scale(get_tree())
	_build_arc_backdrop()
	_setup_layout()
	_setup_styles()
	_setup_options()
	_setup_timer()
	_setup_visualizer()
	_load_controls_from_settings()
	_setup_meters()
	_build_rebind_matrix()
	_connect_controls()
	_setup_focus_descriptions()
	_configure_header()
	_refresh_labels()
	_show_section(0)
	_loading = false
	_back_button.grab_focus()
	resized.connect(_setup_layout)
	get_viewport().size_changed.connect(_setup_layout)
	MenuStyle.fade_in(self)


func _build_arc_backdrop() -> void:
	var arcs := ThemeFactory.FFXVIArcBackdrop.new() as Control
	arcs.name = "FFXVIArcBackdrop"
	arcs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	arcs.overlay_color = Color(0.0, 0.0, 0.0, 0.0)
	arcs.curve_color = Color(0.86, 0.91, 0.88, 0.055)
	arcs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(arcs)
	var backdrop := get_node_or_null("CinematicBackdrop") as Control
	if backdrop != null:
		move_child(arcs, backdrop.get_index() + 1)


func _process(delta: float) -> void:
	if _current_tab == 1 and not _compact_layout:
		_telemetry_elapsed += delta
		if _telemetry_elapsed >= 0.45:
			_telemetry_elapsed = 0.0
			_refresh_telemetry()


func _setup_layout() -> void:
	var safe_area := $SafeArea as MarginContainer
	var column := $SafeArea/Column as Control
	var scroll := $SafeArea/Column/Scroll as ScrollContainer
	var inspector := $SafeArea/Column/Inspector as PanelContainer
	var viewport_size := size if size.x > 0.0 and size.y > 0.0 else get_viewport_rect().size
	_compact_layout = viewport_size.x < 860.0 or viewport_size.y < 560.0
	var horizontal_margin := 22 if _compact_layout else 42
	var vertical_margin := 14 if _compact_layout else 24
	safe_area.add_theme_constant_override("margin_left", horizontal_margin)
	safe_area.add_theme_constant_override("margin_right", horizontal_margin)
	safe_area.add_theme_constant_override("margin_top", vertical_margin)
	safe_area.add_theme_constant_override("margin_bottom", vertical_margin - 2)

	# Keep the live inspector beside the settings where there is room. Compact
	# windows give the only settings scroll region the full width, never squeeze
	# the rebind matrix or slider controls into an unreadable 62% column.
	scroll.anchor_right = 1.0 if _compact_layout else 0.62
	scroll.offset_right = 0.0 if _compact_layout else -12.0
	inspector.anchor_left = 0.64
	inspector.visible = not _compact_layout
	column.mouse_filter = Control.MOUSE_FILTER_PASS

	var gpu_pill := $SafeArea/Column/Header/GpuPill as Control
	gpu_pill.visible = not _compact_layout
	_gpu_label.text = "GL COMPAT · GPU" if viewport_size.x < 920.0 else "GL COMPATIBILITY · GPU"
	gpu_pill.custom_minimum_size.x = 148.0 if viewport_size.x < 920.0 else 190.0

	var compact_tab_names := ["SOUND", "DISPLAY", "CAMERA", "CONTROLS"]
	var full_tab_names := ["SOUND & AUDIO", "DISPLAY & GRAPHICS",
		"CAMERA & GAMEPLAY", "CONTROLS & ACCESSIBILITY"]
	var short_tabs := viewport_size.x < 920.0
	for index in range(_section_tabs.size()):
		var tab := _section_tabs[index]
		tab.text = str(compact_tab_names[index] if short_tabs else full_tab_names[index])
		tab.tooltip_text = str(full_tab_names[index])
		tab.add_theme_font_size_override("font_size", 9 if short_tabs else 10)
		tab.custom_minimum_size.y = 44.0 if short_tabs else 46.0
	$SafeArea/Column/Tabs.add_theme_constant_override(
		"separation", 4 if short_tabs else 10)

	_back_button.custom_minimum_size.x = 88.0 if _compact_layout else 112.0
	var key_hints := $SafeArea/Column/Footer/KeyHints as Control
	var hint := $SafeArea/Column/Footer/KeyHints/HintText as Label
	var reset_button := _reset_tab_button
	if _compact_layout:
		hint.text = "←/→ TABS · ↑↓ NAV" if viewport_size.x >= 600.0 else ""
		key_hints.visible = viewport_size.x >= 600.0
		reset_button.text = "RESET TAB"
		reset_button.custom_minimum_size.x = 126.0
		_apply_return_button.text = "DONE"
		_apply_return_button.custom_minimum_size.x = 112.0
	else:
		hint.text = "←/→ TABS   ·   ↑↓ NAVIGATE"
		key_hints.visible = true
		reset_button.text = "RESET TAB DEFAULTS"
		reset_button.custom_minimum_size.x = 178.0
		_apply_return_button.text = "APPLY & RETURN"
		_apply_return_button.custom_minimum_size.x = 174.0
	if is_instance_valid(_visualizer):
		_visualizer.set_process(not _compact_layout)


func _setup_styles() -> void:
	for value in find_children("*", "Control", true, false):
		var control := value as Control
		if control is Slider:
			MenuStyle.style_slider(control as Slider)
		elif control is PanelContainer:
			var panel := control as PanelContainer
			var accent := "subtle"
			var radius := 5
			if panel.name == "GpuPill":
				accent = "emerald"
				radius = 5
			elif panel.name == "SavedPill" or panel.name == "RecommendationBadge":
				accent = "gold"
				radius = 5
			panel.add_theme_stylebox_override("panel",
				ThemeFactory.create_pharmacy_glass_panel(accent, radius))
			if panel.name not in ["GpuPill", "SavedPill", "RecommendationBadge"]:
				var sheen_accent := ThemeFactory.COL_GOLD if accent == "gold" \
					else ThemeFactory.COL_EMERALD
				ThemeFactory.add_luminous_sheen(panel, sheen_accent, 16.0)
		elif control is Label:
			var label := control as Label
			label.add_theme_color_override("font_color", PAPER)
			label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.45))
			label.add_theme_constant_override("shadow_offset_x", 1)
			label.add_theme_constant_override("shadow_offset_y", 1)
			if label.name.ends_with("Value") or label.name == "Telemetry":
				label.add_theme_color_override("font_color", ACCENT)
				label.add_theme_font_size_override("font_size", 11)
				label.autowrap_mode = TextServer.AUTOWRAP_OFF
				label.clip_text = true
			elif label.name in ["Eyebrow", "GpuPill", "SavedPill", "RecommendationBadge",
					"InspectorEyebrow", "HintText", "AccessTitle"]:
				label.autowrap_mode = TextServer.AUTOWRAP_OFF
				label.clip_text = true
			if label.name in ["AudioTitle", "DisplayTitle", "CameraTitle", "ControlsTitle", "Title"]:
				label.add_theme_color_override("font_color", PAPER)
			if label.name in ["MasterLabel", "SfxLabel", "MusicLabel", "AmbienceLabel",
					"VoiceModeLabel", "QualityLabel", "WindowLabel", "ResolutionLabel",
					"ScaleLabel", "RenderScaleLabel", "FpsCapLabel", "ShadowLabel",
					"BrightnessLabel", "GammaLabel", "PerspectiveLabel", "ShoulderLabel",
					"FovLabel", "SensitivityLabel", "TypewriterLabel", "TextScaleLabel"]:
				label.custom_minimum_size.x = maxf(label.custom_minimum_size.x, 142.0)
				label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				label.autowrap_mode = TextServer.AUTOWRAP_OFF
				label.clip_text = true
		if control is Button:
			_style_button(control as Button)

	for node_path in [
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/MasterRow",
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/SfxRow",
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/MusicRow",
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/AmbienceRow",
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/VoiceModeRow",
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/SpatialRow",
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/MuteRow",
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/QualityRow",
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/WindowRow",
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/ResolutionRow",
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/ScaleRow",
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/RenderScaleRow",
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/FpsCapRow",
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/VsyncRow",
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/ShadowRow",
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/BrightnessRow",
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/GammaRow",
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/MotionRow",
		"SafeArea/Column/Scroll/Body/CameraCard/VBox/PerspectiveRow",
		"SafeArea/Column/Scroll/Body/CameraCard/VBox/ShoulderRow",
		"SafeArea/Column/Scroll/Body/CameraCard/VBox/FovRow",
		"SafeArea/Column/Scroll/Body/CameraCard/VBox/SensitivityRow",
		"SafeArea/Column/Scroll/Body/CameraCard/VBox/InvertRow",
		"SafeArea/Column/Scroll/Body/CameraCard/VBox/MotionToggleRow",
		"SafeArea/Column/Scroll/Body/CameraCard/VBox/GuidanceRow",
		"SafeArea/Column/Scroll/Body/ControlsCard/VBox/TypewriterRow",
		"SafeArea/Column/Scroll/Body/ControlsCard/VBox/TextScaleRow",
		"SafeArea/Column/Scroll/Body/ControlsCard/VBox/HighContrastRow",
	]:
		var row := get_node_or_null(node_path) as HBoxContainer
		if row != null:
			_prepare_bento_row(row)

	_style_tab_buttons()
	for pill_label_path in [
		"SafeArea/Column/Header/GpuPill/Label",
		"SafeArea/Column/Header/SavedPill/Label",
		"SafeArea/Column/Inspector/VBox/RecommendationBadge/Label",
	]:
		var pill_label := get_node(pill_label_path) as Label
		pill_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		pill_label.custom_minimum_size.x = maxf(pill_label.custom_minimum_size.x, 120.0)
		pill_label.clip_text = true


func _prepare_bento_row(row: HBoxContainer) -> void:
	if row.has_meta("settings_bento_row"):
		return
	row.set_meta("settings_bento_row", true)
	row.set_script(SettingsBentoRow)
	row.call("configure_row")
	var left_inset := Control.new()
	left_inset.name = "BentoInsetLeft"
	left_inset.custom_minimum_size.x = 22.0
	left_inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(left_inset)
	row.move_child(left_inset, 0)
	var right_inset := Control.new()
	right_inset.name = "BentoInsetRight"
	right_inset.custom_minimum_size.x = 8.0
	right_inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(right_inset)


func _style_button(button: Button) -> void:
	if button.has_meta("settings_button_styled"):
		return
	button.set_meta("settings_button_styled", true)
	button.focus_mode = Control.FOCUS_ALL
	button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, 44.0)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_color_override("font_color", PAPER)
	button.add_theme_color_override("font_hover_color", ACCENT)
	button.add_theme_color_override("font_pressed_color", ACCENT)
	button.add_theme_color_override("font_focus_color", ACCENT)
	button.add_theme_color_override("font_disabled_color", Color(MUTED.r, MUTED.g, MUTED.b, 0.78))
	button.add_theme_font_size_override("font_size", 10 if button in _section_tabs else 11)
	button.add_theme_constant_override("h_separation", 9)
	var base := _button_style(Color(0.035, 0.07, 0.056, 0.94), Color(0.50, 0.63, 0.55, 0.45))
	var hover := _button_style(Color(0.07, 0.15, 0.105, 0.98), EMERALD)
	var focus := _button_style(Color(0.08, 0.16, 0.11, 0.99), ACCENT)
	var pressed := _button_style(Color(0.10, 0.18, 0.12, 1.0), ACCENT)
	var disabled := _button_style(Color(0.025, 0.04, 0.035, 0.85), Color(0.36, 0.42, 0.38, 0.36))
	button.add_theme_stylebox_override("normal", base)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_stylebox_override("disabled", disabled)
	if not button.mouse_entered.is_connected(_on_button_mouse_entered):
		button.mouse_entered.connect(_on_button_mouse_entered.bind(button))
	if not button.pressed.is_connected(_on_button_pressed_feedback):
		button.pressed.connect(_on_button_pressed_feedback.bind(button))


func _button_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	style.shadow_size = 0
	style.anti_aliasing = true
	return style


func _style_tab_buttons() -> void:
	var names := ["sound", "display", "camera", "controls"]
	for index in _section_tabs.size():
		var button := _section_tabs[index]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color(0.0, 0.0, 0.0, 0.0)
		normal.set_border_width_all(0)
		normal.set_corner_radius_all(0)
		normal.content_margin_left = 44.0
		normal.content_margin_right = 12.0
		normal.content_margin_top = 5.0
		normal.content_margin_bottom = 5.0
		var hovered := normal.duplicate(true) as StyleBoxFlat
		hovered.bg_color = Color(0.0, 0.0, 0.0, 0.0)
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("pressed", normal.duplicate(true))
		button.add_theme_stylebox_override("focus", normal.duplicate(true))
		button.add_theme_stylebox_override("hover", hovered)
		button.add_theme_color_override("font_color", MUTED)
		button.add_theme_color_override("font_hover_color", PAPER)
		button.add_theme_color_override("font_pressed_color", ACCENT)
		button.add_theme_color_override("font_focus_color", ACCENT)
		var indicator := ThemeFactory.FFXVISelectableRow.new() as Control
		indicator.name = "FFXVIActiveUnderline"
		indicator.underline_only = true
		indicator.cursor_visible = false
		indicator.flare_visible = false
		button.add_child(indicator)
		button.move_child(indicator, 0)
		indicator.call("bind_to", button)
		indicator.call("set_selected", index == _current_tab)
		_tab_indicators.append(indicator)
		var glyph := TabGlyph.new()
		glyph.name = "VectorGlyph"
		glyph.kind = names[index]
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glyph.anchor_left = 0.0
		glyph.anchor_right = 0.0
		glyph.anchor_top = 0.5
		glyph.anchor_bottom = 0.5
		glyph.offset_left = 13.0
		glyph.offset_right = 37.0
		glyph.offset_top = -12.0
		glyph.offset_bottom = 12.0
		button.add_child(glyph)
		_glyphs.append(glyph)


func _build_footer_key_hints() -> void:
	var host := $SafeArea/Column/Footer/KeyHints as HBoxContainer
	var old_hint := $SafeArea/Column/Footer/KeyHints/HintText as Label
	old_hint.visible = false
	for hint in [["←/→", "TABS"], ["↑↓", "NAVIGATE"], ["ESC", "BACK"]]:
		var group := HBoxContainer.new()
		group.name = "Hint_" + str(hint[0]).replace("/", "_")
		group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		group.add_theme_constant_override("separation", 5)
		var keycap := PanelContainer.new()
		keycap.name = "Keycap"
		keycap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		keycap.custom_minimum_size = Vector2(30 if str(hint[0]).length() < 4 else 40, 26)
		keycap.add_theme_stylebox_override("panel", ThemeFactory.create_keycap_style())
		var key_label := Label.new()
		key_label.text = str(hint[0])
		key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key_label.add_theme_font_size_override("font_size", 9)
		key_label.add_theme_color_override("font_color", ACCENT)
		keycap.add_child(key_label)
		group.add_child(keycap)
		var action_label := Label.new()
		action_label.text = str(hint[1])
		action_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		action_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		action_label.add_theme_font_size_override("font_size", 8)
		action_label.add_theme_color_override("font_color", MUTED)
		group.add_child(action_label)
		host.add_child(group)


func _setup_options() -> void:
	_voice_mode.clear()
	_voice_mode.add_item("Warm cadence")
	_voice_mode.add_item("System speech")
	_voice_mode.add_item("Text only")
	_quality.clear()
	for label in QUALITY_LABELS:
		_quality.add_item(label)
	_window_mode.clear()
	for label in DISPLAY_MODES:
		_window_mode.add_item(label)
	_resolution.clear()
	var screen_size := DisplayServer.screen_get_size()
	var candidate_sizes: Array[Vector2i] = [
		Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080),
		Vector2i(2560, 1440), Vector2i(3840, 2160),
	]
	for resolution in candidate_sizes:
		if resolution.x <= maxi(screen_size.x, 1280) and resolution.y <= maxi(screen_size.y, 720):
			_resolution.add_item("%d × %d" % [resolution.x, resolution.y])
			_resolution.set_item_metadata(_resolution.item_count - 1, resolution)
	if _resolution.item_count == 0:
		_resolution.add_item("1280 × 720")
		_resolution.set_item_metadata(0, Vector2i(1280, 720))
	_scale.clear()
	for option in ["100%", "125%", "150%"]:
		_scale.add_item(option)
	_fps_cap.clear()
	for index in FPS_LABELS.size():
		_fps_cap.add_item(FPS_LABELS[index])
		_fps_cap.set_item_metadata(index, FPS_CHOICES[index])
	_shadow_quality.clear()
	for index in SHADOW_LABELS.size():
		_shadow_quality.add_item(SHADOW_LABELS[index])
		_shadow_quality.set_item_metadata(index, SHADOW_CHOICES[index])
	_camera_perspective.clear()
	_camera_perspective.add_item("Third-person")
	_camera_perspective.add_item("First-person")
	_camera_shoulder.clear()
	_camera_shoulder.add_item("Right shoulder")
	_camera_shoulder.add_item("Left shoulder")
	for option in [_voice_mode, _quality, _window_mode, _resolution, _scale, _fps_cap,
			_shadow_quality, _camera_perspective, _camera_shoulder]:
		option.add_theme_font_size_override("font_size", 10)
		option.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _setup_timer() -> void:
	_reset_confirmation_timer = Timer.new()
	_reset_confirmation_timer.name = "ResetSaveConfirmationTimer"
	_reset_confirmation_timer.one_shot = true
	_reset_confirmation_timer.wait_time = 4.0
	_reset_confirmation_timer.timeout.connect(_on_reset_confirmation_timeout)
	add_child(_reset_confirmation_timer)


func _setup_visualizer() -> void:
	_visualizer = InspectorCanvas.new()
	_visualizer.name = "InspectorCanvas"
	_visualizer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visualizer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_visualizer.set_process(not _compact_layout)
	_visualizer_host.add_child(_visualizer)


func _setup_meters() -> void:
	_add_meter("Master", _master, _master_value)
	_add_meter("Sfx", _sfx, _sfx_value)
	_add_meter("Music", _music, _music_value)
	_add_meter("Ambience", _ambience, _ambience_value)
	_add_meter("RenderScale", _render_scale, get_node(DISPLAY_CARD + "/RenderScaleRow/RenderScaleValue") as Label)
	_add_meter("Brightness", _brightness, get_node(DISPLAY_CARD + "/BrightnessRow/BrightnessValue") as Label)
	_add_meter("Gamma", _gamma, get_node(DISPLAY_CARD + "/GammaRow/GammaValue") as Label)
	_add_meter("Fov", _fov, _fov_value)
	_add_meter("Sensitivity", _sensitivity, _sensitivity_value)
	_add_meter("Typewriter", _typewriter, _typewriter_value)
	_add_meter("TextScale", _text_scale, _text_scale_value)


func _add_meter(node_name: String, slider: HSlider, value_label: Label) -> void:
	var meter := slider.get_parent().get_node_or_null(node_name + "Meter") as Control
	if meter == null:
		return
	meter.set_script(SegmentMeter)
	meter.call("configure", slider.value, slider.min_value, slider.max_value)
	_meters[node_name] = meter
	_meter_labels[node_name] = value_label
	var callback := Callable(self, "_on_meter_source_changed").bind(node_name)
	if not slider.value_changed.is_connected(callback):
		slider.value_changed.connect(callback)


func _on_meter_source_changed(value: float, node_name: String) -> void:
	var meter := _meters.get(node_name) as Control
	if meter != null:
		meter.call("set_value", value)


func _build_rebind_matrix() -> void:
	for child in _rebind_grid.get_children():
		child.queue_free()
	_binding_buttons.clear()
	for record_value in REBIND_ACTIONS:
		var record := record_value as Dictionary
		var action := str(record.get("action", ""))
		var row := HBoxContainer.new()
		row.name = "Rebind_" + action
		row.custom_minimum_size = Vector2(0, 48)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_prepare_bento_row(row)
		var label := Label.new()
		label.name = "ActionLabel"
		label.text = str(record.get("label", action.to_upper()))
		label.custom_minimum_size.x = 118.0
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.clip_text = true
		label.add_theme_font_size_override("font_size", 9)
		label.add_theme_color_override("font_color", PAPER)
		row.add_child(label)
		var key_button := Button.new()
		key_button.name = "Keycap_" + action
		key_button.custom_minimum_size = Vector2(82, 44)
		key_button.text = _action_key_label(action)
		key_button.tooltip_text = "Select, then press a new key for " + str(record.get("label", action))
		key_button.pressed.connect(_on_rebind_button_pressed.bind(action))
		row.add_child(key_button)
		_rebind_grid.add_child(row)
		_binding_buttons[action] = key_button
		_style_button(key_button)
		_connect_setting_focus(key_button, "controls.rebind")
		_connect_row_focus(row, "controls.rebind")


func _connect_controls() -> void:
	_connect_slider(_master, _on_master_changed)
	_connect_slider(_sfx, _on_sfx_changed)
	_connect_slider(_music, _on_music_changed)
	_connect_slider(_ambience, _on_ambience_changed)
	_connect_slider(_render_scale, _on_render_scale_changed)
	_connect_slider(_brightness, _on_brightness_changed)
	_connect_slider(_gamma, _on_gamma_changed)
	_connect_slider(_fov, _on_fov_changed)
	_connect_slider(_sensitivity, _on_sensitivity_changed)
	_connect_slider(_typewriter, _on_typewriter_changed)
	_connect_slider(_text_scale, _on_text_scale_changed)
	_connect_option(_voice_mode, _on_voice_mode_selected)
	_connect_option(_quality, _on_quality_selected)
	_connect_option(_window_mode, _on_window_mode_selected)
	_connect_option(_resolution, _on_resolution_selected)
	_connect_option(_scale, _on_scale_selected)
	_connect_option(_fps_cap, _on_fps_cap_selected)
	_connect_option(_shadow_quality, _on_shadow_quality_selected)
	_connect_option(_camera_perspective, _on_camera_perspective_selected)
	_connect_option(_camera_shoulder, _on_camera_shoulder_selected)
	_connect_toggle(_mute, _on_mute_toggled)
	_connect_toggle(_spatial, _on_spatial_toggled)
	_connect_toggle(_reduced_motion, _on_reduced_motion_toggled)
	_connect_toggle(_vsync, _on_vsync_toggled)
	_connect_toggle(_invert_y, _on_invert_y_toggled)
	_connect_toggle(_camera_motion, _on_camera_motion_toggled)
	_connect_toggle(_clinical_guidance, _on_clinical_guidance_toggled)
	_connect_toggle(_high_contrast, _on_high_contrast_toggled)
	_connect_if_missing(_audio_test_button.pressed, Callable(self, "_on_audio_test_pressed"))
	_connect_if_missing(_reset_save_button.pressed, Callable(self, "_on_reset_save_pressed"))
	_connect_if_missing(_reset_tab_button.pressed, Callable(self, "_on_reset_tab_defaults_pressed"))
	_connect_if_missing(_apply_return_button.pressed, Callable(self, "_on_apply_return_pressed"))
	_connect_if_missing(_back_button.pressed, Callable(self, "_on_back_pressed"))
	for index in _section_tabs.size():
		var callbacks := [
			Callable(self, "_on_sound_tab_pressed"),
			Callable(self, "_on_display_tab_pressed"),
			Callable(self, "_on_camera_tab_pressed"),
			Callable(self, "_on_controls_tab_pressed"),
		]
		_connect_if_missing(_section_tabs[index].pressed, callbacks[index])
	for path in [
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/MasterRow/MasterSlider",
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/SfxRow/SfxSlider",
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/MusicRow/MusicSlider",
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/AmbienceRow/AmbienceSlider",
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/RenderScaleRow/RenderScaleSlider",
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/BrightnessRow/BrightnessSlider",
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/GammaRow/GammaSlider",
		"SafeArea/Column/Scroll/Body/CameraCard/VBox/FovRow/FovSlider",
		"SafeArea/Column/Scroll/Body/CameraCard/VBox/SensitivityRow/SensitivitySlider",
		"SafeArea/Column/Scroll/Body/ControlsCard/VBox/TypewriterRow/TypewriterSlider",
		"SafeArea/Column/Scroll/Body/ControlsCard/VBox/TextScaleRow/TextScaleSlider",
	]:
		var slider := get_node(path) as Control
		var handler := _setting_id_for_node(str(slider.name))
		_connect_setting_focus(slider, handler)
	for path in [
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/VoiceModeRow/VoiceModeOption",
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/MuteRow/Mute",
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/SpatialRow/SpatialAudio",
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/QualityRow/QualityOption",
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/WindowRow/WindowOption",
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/ResolutionRow/ResolutionOption",
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/ScaleRow/ScaleOption",
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/FpsCapRow/FpsCapOption",
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/VsyncRow/Vsync",
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/ShadowRow/ShadowOption",
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/MotionRow/ReducedMotion",
		"SafeArea/Column/Scroll/Body/CameraCard/VBox/PerspectiveRow/PerspectiveOption",
		"SafeArea/Column/Scroll/Body/CameraCard/VBox/ShoulderRow/ShoulderOption",
		"SafeArea/Column/Scroll/Body/CameraCard/VBox/InvertRow/InvertY",
		"SafeArea/Column/Scroll/Body/CameraCard/VBox/MotionToggleRow/CameraMotion",
		"SafeArea/Column/Scroll/Body/CameraCard/VBox/GuidanceRow/ClinicalGuidance",
		"SafeArea/Column/Scroll/Body/ControlsCard/VBox/HighContrastRow/HighContrastAlerts",
	]:
		var control := get_node(path) as Control
		_connect_setting_focus(control, _setting_id_for_node(str(control.name)))
	_connect_setting_focus(_audio_test_button, "audio.test")
	_connect_setting_focus(_reset_tab_button, "controls.reset")
	_connect_setting_focus(_apply_return_button, "controls.apply")
	_connect_setting_focus(_back_button, "controls.back")
	if not _back_button.mouse_entered.is_connected(_animate_back.bind(true)):
		_back_button.mouse_entered.connect(_animate_back.bind(true))
	if not _back_button.mouse_exited.is_connected(_animate_back.bind(false)):
		_back_button.mouse_exited.connect(_animate_back.bind(false))
	if not _back_button.focus_entered.is_connected(_animate_back.bind(true)):
		_back_button.focus_entered.connect(_animate_back.bind(true))
	if not _back_button.focus_exited.is_connected(_animate_back.bind(false)):
		_back_button.focus_exited.connect(_animate_back.bind(false))


func _connect_slider(slider: Slider, callback: Callable) -> void:
	if not slider.value_changed.is_connected(callback):
		slider.value_changed.connect(callback)


func _connect_option(option: OptionButton, callback: Callable) -> void:
	if not option.item_selected.is_connected(callback):
		option.item_selected.connect(callback)


func _connect_toggle(toggle: BaseButton, callback: Callable) -> void:
	if not toggle.toggled.is_connected(callback):
		toggle.toggled.connect(callback)


func _connect_if_missing(signal_value: Signal, callback: Callable) -> void:
	if not signal_value.is_connected(callback):
		signal_value.connect(callback)


func _setup_focus_descriptions() -> void:
	var row_paths := {
		"audio.master": "SafeArea/Column/Scroll/Body/AudioCard/VBox/MasterRow",
		"audio.interface": "SafeArea/Column/Scroll/Body/AudioCard/VBox/SfxRow",
		"audio.music": "SafeArea/Column/Scroll/Body/AudioCard/VBox/MusicRow",
		"audio.ambience": "SafeArea/Column/Scroll/Body/AudioCard/VBox/AmbienceRow",
		"audio.voice": "SafeArea/Column/Scroll/Body/AudioCard/VBox/VoiceModeRow",
		"audio.spatial": "SafeArea/Column/Scroll/Body/AudioCard/VBox/SpatialRow",
		"audio.mute": "SafeArea/Column/Scroll/Body/AudioCard/VBox/MuteRow",
		"display.quality": "SafeArea/Column/Scroll/Body/DisplayCard/VBox/QualityRow",
		"display.mode": "SafeArea/Column/Scroll/Body/DisplayCard/VBox/WindowRow",
		"display.resolution": "SafeArea/Column/Scroll/Body/DisplayCard/VBox/ResolutionRow",
		"display.scale": "SafeArea/Column/Scroll/Body/DisplayCard/VBox/ScaleRow",
		"display.render_scale": "SafeArea/Column/Scroll/Body/DisplayCard/VBox/RenderScaleRow",
		"display.fps": "SafeArea/Column/Scroll/Body/DisplayCard/VBox/FpsCapRow",
		"display.vsync": "SafeArea/Column/Scroll/Body/DisplayCard/VBox/VsyncRow",
		"display.shadows": "SafeArea/Column/Scroll/Body/DisplayCard/VBox/ShadowRow",
		"display.brightness": "SafeArea/Column/Scroll/Body/DisplayCard/VBox/BrightnessRow",
		"display.gamma": "SafeArea/Column/Scroll/Body/DisplayCard/VBox/GammaRow",
		"display.motion": "SafeArea/Column/Scroll/Body/DisplayCard/VBox/MotionRow",
		"camera.perspective": "SafeArea/Column/Scroll/Body/CameraCard/VBox/PerspectiveRow",
		"camera.shoulder": "SafeArea/Column/Scroll/Body/CameraCard/VBox/ShoulderRow",
		"camera.fov": "SafeArea/Column/Scroll/Body/CameraCard/VBox/FovRow",
		"camera.sensitivity": "SafeArea/Column/Scroll/Body/CameraCard/VBox/SensitivityRow",
		"camera.invert": "SafeArea/Column/Scroll/Body/CameraCard/VBox/InvertRow",
		"camera.motion": "SafeArea/Column/Scroll/Body/CameraCard/VBox/MotionToggleRow",
		"camera.guidance": "SafeArea/Column/Scroll/Body/CameraCard/VBox/GuidanceRow",
		"access.typewriter": "SafeArea/Column/Scroll/Body/ControlsCard/VBox/TypewriterRow",
		"access.text_scale": "SafeArea/Column/Scroll/Body/ControlsCard/VBox/TextScaleRow",
		"access.contrast": "SafeArea/Column/Scroll/Body/ControlsCard/VBox/HighContrastRow",
	}
	for key in row_paths:
		var row := get_node_or_null(str(row_paths[key])) as HBoxContainer
		if row != null:
			_focus_rows[str(key)] = row
			_connect_row_focus(row, str(key))


func _connect_row_focus(row: Control, setting_id: String) -> void:
	if row.has_signal("mouse_entered"):
		var callback := Callable(self, "_focus_setting").bind(setting_id)
		if not row.mouse_entered.is_connected(callback):
			row.mouse_entered.connect(callback)


func _connect_setting_focus(control: Control, setting_id: String) -> void:
	if setting_id.is_empty():
		return
	for signal_name in ["mouse_entered", "focus_entered"]:
		if not control.has_signal(signal_name):
			continue
		var callback := Callable(self, "_focus_setting").bind(setting_id)
		if not control.is_connected(signal_name, callback):
			control.connect(signal_name, callback)


func _setting_id_for_node(node_name: String) -> String:
	match node_name:
		"MasterSlider", "MasterValue": return "audio.master"
		"SfxSlider", "SfxValue": return "audio.interface"
		"MusicSlider", "MusicValue": return "audio.music"
		"AmbienceSlider", "AmbienceValue": return "audio.ambience"
		"VoiceModeOption": return "audio.voice"
		"SpatialAudio": return "audio.spatial"
		"Mute": return "audio.mute"
		"QualityOption": return "display.quality"
		"WindowOption": return "display.mode"
		"ResolutionOption": return "display.resolution"
		"ScaleOption": return "display.scale"
		"RenderScaleSlider": return "display.render_scale"
		"FpsCapOption": return "display.fps"
		"Vsync": return "display.vsync"
		"ShadowOption": return "display.shadows"
		"BrightnessSlider": return "display.brightness"
		"GammaSlider": return "display.gamma"
		"ReducedMotion": return "display.motion"
		"PerspectiveOption": return "camera.perspective"
		"ShoulderOption": return "camera.shoulder"
		"FovSlider": return "camera.fov"
		"SensitivitySlider": return "camera.sensitivity"
		"InvertY": return "camera.invert"
		"CameraMotion": return "camera.motion"
		"ClinicalGuidance": return "camera.guidance"
		"TypewriterSlider": return "access.typewriter"
		"TextScaleSlider": return "access.text_scale"
		"HighContrastAlerts": return "access.contrast"
		_: return "controls.rebind" if node_name.begins_with("Keycap_") else ""


func _load_controls_from_settings() -> void:
	var manager := _save_manager()
	var settings: Dictionary = manager.call("get_settings") if manager != null \
		and manager.has_method("get_settings") else {}
	var legacy_audio: Dictionary = _kit.call("saved_volumes") if _kit != null else {}
	_legacy_ambience = float(legacy_audio.get("ambience_percent", 45.0))
	_master.set_value_no_signal(clampf(float(settings.get("master_volume", 1.0)) * 100.0, 0.0, 100.0))
	_sfx.set_value_no_signal(clampf(float(settings.get("sfx_volume",
		float(legacy_audio.get("sfx_percent", 80.0)) / 100.0)) * 100.0, 0.0, 100.0))
	_music.set_value_no_signal(clampf(float(settings.get("music_volume",
		float(legacy_audio.get("music_percent", 70.0)) / 100.0)) * 100.0, 0.0, 100.0))
	_ambience.set_value_no_signal(clampf(float(settings.get("ambience_volume",
		float(legacy_audio.get("ambience_percent", 45.0)) / 100.0)) * 100.0, 0.0, 100.0))
	_mute.set_pressed_no_signal(bool(settings.get("muted", legacy_audio.get("muted", false))))
	_spatial.set_pressed_no_signal(bool(settings.get("spatial_audio", true)))
	var speech := get_node_or_null("/root/Speech")
	var voice_mode := str(settings.get("dialogue_mode",
		str(speech.call("voice_mode")) if speech != null else "cadence"))
	_voice_mode.select(maxi(0, VOICE_MODES.find(voice_mode)))
	_quality.select(clampi(int(get_node_or_null("/root/GraphicsQuality").get("tier")) \
		if get_node_or_null("/root/GraphicsQuality") != null else 0, 0, 2))
	var display_mode := str(settings.get("display_mode", "fullscreen" if bool(settings.get("fullscreen", true)) else "windowed"))
	match display_mode:
		"windowed": _window_mode.select(0)
		"borderless": _window_mode.select(2)
		_: _window_mode.select(1)
	_scale.select(_scale_index(UiSettings.ui_scale()))
	_reduced_motion.set_pressed_no_signal(UiSettings.reduced_motion())
	_render_scale.set_value_no_signal(_display_render_scale(settings))
	var fps := int(settings.get("fps_cap", 0))
	_fps_cap.select(_fps_choice_index(fps))
	_shadow_quality.select(maxi(0, SHADOW_CHOICES.find(str(settings.get("shadow_quality", "auto")))))
	_vsync.set_pressed_no_signal(bool(settings.get("vsync", true)))
	_brightness.set_value_no_signal(clampf(float(settings.get("brightness", 1.0)), 0.75, 1.25))
	_gamma.set_value_no_signal(clampf(float(settings.get("gamma", 1.0)), 0.80, 1.20))
	_camera_perspective.select(1 if str(settings.get("camera_perspective", "third_person")) == "first_person" else 0)
	_camera_shoulder.select(1 if str(settings.get("camera_shoulder", "right")) == "left" else 0)
	_fov.set_value_no_signal(clampf(float(settings.get("camera_fov", 65.0)), 55.0, 80.0))
	_sensitivity.set_value_no_signal(clampf(float(settings.get("mouse_sensitivity", 1.0)), 0.10, 2.00))
	_invert_y.set_pressed_no_signal(bool(settings.get("invert_y", false)))
	_camera_motion.set_pressed_no_signal(bool(settings.get("camera_motion", false)))
	_clinical_guidance.set_pressed_no_signal(bool(settings.get("clinical_guidance", true)))
	_typewriter.set_value_no_signal(clampf(float(settings.get("typewriter_speed", 45.0)), 10.0, 100.0))
	_text_scale.set_value_no_signal(clampf(float(settings.get("text_scale", 1.0)), 0.80, 1.50))
	_high_contrast.set_pressed_no_signal(bool(settings.get("high_contrast_alerts", false)))
	_load_display_preferences(settings)
	_refresh_labels()
	if _kit != null:
		_kit.call("set_volumes", _master.value, _ambience.value, _sfx.value,
			_mute.button_pressed, _music.value)


func _display_render_scale(settings: Dictionary) -> float:
	var stored := float(settings.get("render_scale", -1.0))
	if stored > 0.0:
		return clampf(stored, 0.25, 1.0)
	var viewport := get_viewport()
	return clampf(viewport.scaling_3d_scale if viewport != null else 1.0, 0.25, 1.0)


func _scale_index(scale_value: float) -> int:
	if is_equal_approx(scale_value, 1.5):
		return 2
	if is_equal_approx(scale_value, 1.25):
		return 1
	return 0


func _fps_choice_index(value: int) -> int:
	if value == 0:
		return 0
	if value < 0:
		return FPS_CHOICES.size() - 1
	var found := FPS_CHOICES.find(value)
	return found if found >= 0 else 0


func _load_display_preferences(settings: Dictionary = {}) -> void:
	var config := ConfigFile.new()
	var err := config.load(DISPLAY_CONFIG)
	var desired := Vector2i(
		int(settings.get("window_width", 1280)), int(settings.get("window_height", 720)))
	if desired.x <= 0 or desired.y <= 0:
		desired = config.get_value("display", "resolution", Vector2i(1280, 720)) \
			if err == OK else Vector2i(1280, 720)
	var selected := 0
	for index in _resolution.item_count:
		if _resolution.get_item_metadata(index) == desired:
			selected = index
			break
	_resolution.select(selected)
	var display_mode := str(settings.get("display_mode", "fullscreen" if bool(settings.get("fullscreen", true)) else "windowed"))
	_resolution.disabled = display_mode != "windowed"
	_resolution_note.text = "Resolution selection is available in windowed mode." \
		if _resolution.disabled else "Select a display size. Higher resolutions need more GPU power."
	_apply_window_display(display_mode)


func _apply_window_display(display_mode: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	match display_mode:
		"windowed":
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		"borderless":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		_:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _refresh_labels() -> void:
	if not is_instance_valid(_master_value):
		return
	_master_value.text = "%d%%" % int(round(_master.value))
	_sfx_value.text = "%d%%" % int(round(_sfx.value))
	_music_value.text = "%d%%" % int(round(_music.value))
	_ambience_value.text = "%d%%" % int(round(_ambience.value))
	(get_node(DISPLAY_CARD + "/RenderScaleRow/RenderScaleValue") as Label).text = "%d%%" % int(round(_render_scale.value * 100.0))
	(get_node(DISPLAY_CARD + "/BrightnessRow/BrightnessValue") as Label).text = "%.2f" % _brightness.value
	(get_node(DISPLAY_CARD + "/GammaRow/GammaValue") as Label).text = "%.2f" % _gamma.value
	_fov_value.text = "%d°" % int(round(_fov.value))
	_sensitivity_value.text = "%.2f×" % _sensitivity.value
	_typewriter_value.text = "%d CPS" % int(round(_typewriter.value))
	_text_scale_value.text = "%d%%" % int(round(_text_scale.value * 100.0))
	for node_name in _meters:
		var meter := _meters[node_name] as Control
		var label := _meter_labels[node_name] as Label
		var slider := _slider_for_meter(str(node_name))
		if meter != null and slider != null:
			meter.call("set_value", slider.value)
		if label != null:
			label.autowrap_mode = TextServer.AUTOWRAP_OFF
			label.custom_minimum_size.x = maxf(label.custom_minimum_size.x, 46.0)
		if meter != null:
			meter.queue_redraw()
	var gpu := RenderingServer.get_video_adapter_name().strip_edges()
	_gpu_label.tooltip_text = "Renderer: GL Compatibility\nGPU: " + gpu
	if gpu.is_empty():
		gpu = "GPU"
	var normalized_gpu := gpu.to_upper().replace("INTEL(R)", "INTEL").replace("GRAPHICS", "")
	_gpu_label.text = "GL COMPAT · " + normalized_gpu.strip_edges()
	_gpu_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_gpu_label.clip_text = true
	if is_instance_valid(_visualizer):
		_update_visualizer_state()
	if _mute.button_pressed:
		(get_node(AUDIO_CARD + "/MuteNote") as Label).text = "Master output muted · adjust output above to listen."
	else:
		(get_node(AUDIO_CARD + "/MuteNote") as Label).text = "Sound is routed through the existing PPS audio buses."


func _slider_for_meter(node_name: String) -> Slider:
	match node_name:
		"Master": return _master
		"Sfx": return _sfx
		"Music": return _music
		"Ambience": return _ambience
		"RenderScale": return _render_scale
		"Brightness": return _brightness
		"Gamma": return _gamma
		"Fov": return _fov
		"Sensitivity": return _sensitivity
		"Typewriter": return _typewriter
		"TextScale": return _text_scale
		_: return null


func _update_visualizer_state() -> void:
	_visualizer.call("set_state", _current_tab, _fov.value,
		_camera_perspective.selected == 1, _camera_shoulder.selected == 1,
		_text_scale.value, _high_contrast.button_pressed)


func _show_section(selected: int) -> void:
	_current_tab = clampi(selected, 0, _section_cards.size() - 1)
	for index in _section_cards.size():
		_section_cards[index].visible = index == _current_tab
		_section_tabs[index].button_pressed = index == _current_tab
	_update_tab_styles()
	var scroll := $SafeArea/Column/Scroll as ScrollContainer
	scroll.scroll_vertical = 0
	_update_inspector()
	_focus_setting(_default_setting_for_tab(_current_tab))


func _default_setting_for_tab(tab: int) -> String:
	match tab:
		0: return "audio.master"
		1: return "display.quality"
		2: return "camera.perspective"
		_: return "controls.rebind"


func _update_tab_styles() -> void:
	for index in _section_tabs.size():
		var button := _section_tabs[index]
		var selected := index == _current_tab
		button.add_theme_color_override("font_color", ACCENT if selected else MUTED)
		button.add_theme_color_override("font_hover_color", PAPER)
		if index < _glyphs.size():
			_glyphs[index].call("set_style", selected)
		if index < _tab_indicators.size():
			_tab_indicators[index].call("set_selected", selected)


func _on_sound_tab_pressed() -> void:
	_show_section(0)


func _on_display_tab_pressed() -> void:
	_show_section(1)


func _on_camera_tab_pressed() -> void:
	_show_section(2)


func _on_controls_tab_pressed() -> void:
	_show_section(3)


func _update_inspector() -> void:
	match _current_tab:
		0:
			_inspector_title.text = "AUDIO MIX"
			_inspector_subtitle.text = "Bus activity · live cue check"
			_audio_test_button.visible = true
			_telemetry.text = "MIX BUS · INDEPENDENT LEVELS"
		1:
			_inspector_title.text = "FRAME BUDGET"
			_inspector_subtitle.text = "GPU telemetry · GL Compatibility"
			_audio_test_button.visible = false
			_refresh_telemetry()
		2:
			_inspector_title.text = "CAMERA RIG"
			_inspector_subtitle.text = "Live perspective and field-of-view preview"
			_audio_test_button.visible = false
			_telemetry.text = "CAMERA FOV · %d°" % int(_fov.value)
		_:
			_inspector_title.text = "ACCESSIBILITY PREVIEW"
			_inspector_subtitle.text = "Text size and high-contrast alert treatment"
			_audio_test_button.visible = false
			_telemetry.text = "TEXT · %d%%   /   ALERTS · %s" % [
				int(_text_scale.value * 100.0), "HIGH CONTRAST" if _high_contrast.button_pressed else "STANDARD"]
	_update_visualizer_state()


func _refresh_telemetry() -> void:
	if _current_tab != 1:
		return
	var gpu := RenderingServer.get_video_adapter_name().strip_edges()
	var fps := Engine.get_frames_per_second()
	var cap := "OPEN" if Engine.max_fps <= 0 else "%d FPS" % Engine.max_fps
	_telemetry.text = "%s  ·  %d FPS  ·  CAP %s" % [gpu.to_upper(), fps, cap]


func _focus_setting(setting_id: String) -> void:
	_focused_setting = setting_id
	var info: Dictionary = SETTING_INFO.get(setting_id, {
		"impact": "Choose a preference to see its runtime effect and recommended use.",
		"badge": "LIVE SETTING",
	}) as Dictionary
	_impact_text.text = str(info.get("impact", "Changes save immediately."))
	_recommendation_label.text = str(info.get("badge", "LIVE SETTING"))
	_recommendation_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_recommendation_label.clip_text = true
	for key in _focus_rows:
		var row := _focus_rows[key] as Control
		if row != null and row.has_method("set_active"):
			row.call("set_active", str(key) == setting_id)


func _unhandled_input(event: InputEvent) -> void:
	if _binding_action != "":
		if event is InputEventKey and event.pressed and not event.echo:
			var key_event := event as InputEventKey
			var code := _physical_key_code(key_event)
			if code == KEY_ESCAPE:
				_cancel_rebind()
			else:
				_capture_rebind(key_event)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := _physical_key_code(event as InputEventKey)
		if key == KEY_ESCAPE or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_on_back_pressed()
			return
		if key == KEY_LEFT:
			_show_section(posmod(_current_tab - 1, _section_tabs.size()))
			_play_ui("ui_tab")
			get_viewport().set_input_as_handled()
			return
		if key == KEY_RIGHT:
			_show_section(posmod(_current_tab + 1, _section_tabs.size()))
			_play_ui("ui_tab")
			get_viewport().set_input_as_handled()
			return


func _physical_key_code(event: InputEventKey) -> int:
	return int(event.physical_keycode) if event.physical_keycode != 0 else int(event.keycode)


func _on_rebind_button_pressed(action: String) -> void:
	_binding_action = action
	var button := _binding_buttons.get(action) as Button
	if button != null:
		button.text = "PRESS KEY"
		button.grab_focus()
	_controls_text.text = "Press a unique key. Escape cancels this rebind."
	_focus_setting("controls.rebind")


func _cancel_rebind() -> void:
	var action := _binding_action
	_binding_action = ""
	_update_rebind_button(action)
	_controls_text.text = "Select a keycap to rebind. Duplicate keys are rejected."


func _capture_rebind(event: InputEventKey) -> void:
	var action := _binding_action
	var key_code := _physical_key_code(event)
	if key_code <= 0 or key_code == KEY_ESCAPE:
		return
	if _key_is_used_by_other_action(action, key_code):
		_controls_text.text = "%s is already in use. Choose another key." % _key_label(key_code)
		_play_ui("ui_error")
		return
	var bindings: Dictionary = {}
	var manager := _save_manager()
	if manager != null:
		var saved: Dictionary = manager.call("get_settings")
		bindings = (saved.get("input_bindings", {}) as Dictionary).duplicate(true)
	bindings[action] = key_code
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	_erase_keyboard_events(action)
	var replacement := InputEventKey.new()
	replacement.keycode = key_code
	replacement.physical_keycode = key_code
	InputMap.action_add_event(action, replacement)
	_binding_action = ""
	_update_rebind_button(action)
	_controls_text.text = "%s now uses %s · saved" % [action.to_upper(), _key_label(key_code)]
	_persist_settings({"input_bindings": bindings})
	_play_ui("ui_confirm")


func _key_is_used_by_other_action(action: String, key_code: int) -> bool:
	for record_value in REBIND_ACTIONS:
		var other_action := str((record_value as Dictionary).get("action", ""))
		if other_action == action or not InputMap.has_action(other_action):
			continue
		for event_value in InputMap.action_get_events(other_action):
			if not event_value is InputEventKey:
				continue
			var event := event_value as InputEventKey
			if _physical_key_code(event) == key_code:
				return true
	return false


func _erase_keyboard_events(action: String) -> void:
	for event_value in InputMap.action_get_events(action).duplicate():
		if event_value is InputEventKey:
			InputMap.action_erase_event(action, event_value as InputEventKey)


func _update_rebind_button(action: String) -> void:
	var button := _binding_buttons.get(action) as Button
	if button != null:
		button.text = _action_key_label(action)


func _action_key_label(action: String) -> String:
	if not InputMap.has_action(action):
		return "—"
	for event_value in InputMap.action_get_events(action):
		if event_value is InputEventKey:
			return _key_label(_physical_key_code(event_value as InputEventKey))
	return "—"


func _key_label(code: int) -> String:
	match code:
		KEY_UP: return "↑"
		KEY_DOWN: return "↓"
		KEY_LEFT: return "←"
		KEY_RIGHT: return "→"
		KEY_ESCAPE: return "ESC"
		KEY_SHIFT: return "SHIFT"
		KEY_SPACE: return "SPACE"
		KEY_TAB: return "TAB"
		_: return OS.get_keycode_string(code).to_upper()


func _on_button_mouse_entered(button: Button) -> void:
	if not button.disabled and button.focus_mode != Control.FOCUS_NONE and not button.has_focus():
		button.grab_focus()
	_play_ui("ui_hover")


func _on_button_pressed_feedback(button: Button) -> void:
	var cue := "ui_back" if button == _back_button else "ui_tab" \
		if _section_tabs.has(button) else "ui_click"
	_play_ui(cue)


func _animate_back(hovered: bool) -> void:
	if _back_tween != null and _back_tween.is_valid():
		_back_tween.kill()
	if UiSettings.reduced_motion():
		_back_button.modulate = Color.WHITE
		return
	_back_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_back_tween.tween_property(_back_button, "modulate", Color(1.0, 0.94, 0.75) if hovered else Color.WHITE, 0.12)
	var target := 1.025 if hovered else 1.0
	_back_button.pivot_offset = _back_button.size * 0.5
	_back_tween.parallel().tween_property(_back_button, "scale", Vector2.ONE * target, 0.12)


func _configure_header() -> void:
	var gpu := RenderingServer.get_video_adapter_name().strip_edges()
	_gpu_label.tooltip_text = "Renderer: GL Compatibility\nGPU: " + gpu
	_gpu_label.text = "GL COMPAT · " + (gpu.to_upper().replace("INTEL(R)", "INTEL").replace("GRAPHICS", "").strip_edges())
	_gpu_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_saved_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_saved_pill.visible = false


func _on_master_changed(_value: float) -> void:
	_apply_audio()


func _on_sfx_changed(_value: float) -> void:
	_apply_audio()


func _on_music_changed(_value: float) -> void:
	_apply_audio()


func _on_ambience_changed(_value: float) -> void:
	_apply_audio()


func _apply_audio() -> void:
	if _loading:
		return
	_refresh_labels()
	var patch := {
		"master_volume": _master.value / 100.0,
		"sfx_volume": _sfx.value / 100.0,
		"music_volume": _music.value / 100.0,
		"ambience_volume": _ambience.value / 100.0,
		"muted": _mute.button_pressed,
	}
	if _kit != null:
		_kit.call("set_volumes", _master.value, _ambience.value, _sfx.value,
			_mute.button_pressed, _music.value)
	_persist_settings(patch)


func _on_voice_mode_selected(index: int) -> void:
	if _loading:
		return
	var mode: String = str(VOICE_MODES[clampi(index, 0, VOICE_MODES.size() - 1)])
	var speech := get_node_or_null("/root/Speech")
	if speech != null and speech.has_method("set_voice_mode"):
		speech.call("set_voice_mode", mode)
	_persist_settings({"dialogue_mode": mode})


func _on_mute_toggled(_pressed: bool) -> void:
	_apply_audio()


func _on_spatial_toggled(pressed: bool) -> void:
	if _loading:
		return
	_persist_settings({"spatial_audio": pressed})


func _on_quality_selected(index: int) -> void:
	if _loading:
		return
	var tier := clampi(index, 0, 2)
	_quality.select(tier)
	var graphics := get_node_or_null("/root/GraphicsQuality")
	if graphics != null and graphics.has_method("set_tier"):
		graphics.call("set_tier", tier)
	_persist_settings({"render_scale": -1.0, "fps_cap": 0, "shadow_quality": "auto"})
	var current_scale := get_viewport().scaling_3d_scale
	_render_scale.set_value_no_signal(clampf(current_scale, 0.25, 1.0))
	_refresh_labels()


func _on_window_mode_selected(index: int) -> void:
	if _loading:
		return
	var selected := clampi(index, 0, DISPLAY_MODES.size() - 1)
	_window_mode.select(selected)
	var mode: String = ["windowed", "fullscreen", "borderless"][selected]
	_apply_window_display(mode)
	_resolution.disabled = mode != "windowed"
	_resolution_note.text = "Resolution selection is available in windowed mode." \
		if _resolution.disabled else "Select a display size. Higher resolutions need more GPU power."
	_save_display_preferences()
	_show_saved_feedback()


func _on_resolution_selected(index: int) -> void:
	if _loading or index < 0 or index >= _resolution.item_count:
		return
	var size: Vector2i = _resolution.get_item_metadata(index)
	if DisplayServer.get_name() != "headless" and _window_mode.selected == 0:
		DisplayServer.window_set_size(size)
		var screen := DisplayServer.screen_get_size()
		DisplayServer.window_set_position(Vector2i(maxi(0, (screen.x - size.x) / 2), maxi(0, (screen.y - size.y) / 2)))
	_save_display_preferences()
	_show_saved_feedback()


func _save_display_preferences() -> void:
	var mode: String = ["windowed", "fullscreen", "borderless"][clampi(_window_mode.selected, 0, 2)]
	var config := ConfigFile.new()
	config.load(DISPLAY_CONFIG)
	if _resolution.item_count > 0:
		config.set_value("display", "resolution", _resolution.get_item_metadata(_resolution.selected))
	config.set_value("display", "fullscreen", mode == "fullscreen")
	config.set_value("display", "display_mode", mode)
	if config.save(DISPLAY_CONFIG) != OK:
		push_warning("SettingsMenu: could not save display preferences")
	var selected_resolution: Vector2i = _resolution.get_item_metadata(_resolution.selected) \
		if _resolution.item_count > 0 else Vector2i(1280, 720)
	_persist_settings({
		"fullscreen": mode == "fullscreen",
		"display_mode": mode,
		"window_width": selected_resolution.x,
		"window_height": selected_resolution.y,
	})


func _on_scale_selected(index: int) -> void:
	if _loading:
		return
	var options: Array = UiSettings.UI_SCALE_OPTIONS
	var scale_value := float(options[clampi(index, 0, options.size() - 1)])
	UiSettings.set_ui_scale(scale_value)
	get_tree().root.content_scale_factor = scale_value
	_persist_settings({"ui_scale": scale_value})


func _on_reduced_motion_toggled(pressed: bool) -> void:
	if _loading:
		return
	UiSettings.set_reduced_motion(pressed)
	var backdrop := get_node_or_null("CinematicBackdrop")
	if backdrop != null and backdrop.has_method("set_motion_enabled"):
		backdrop.call("set_motion_enabled", not pressed)
	_persist_settings({"reduced_motion": pressed})


func _on_render_scale_changed(value: float) -> void:
	if _loading:
		return
	_refresh_labels()
	_persist_settings({"render_scale": value})


func _on_fps_cap_selected(index: int) -> void:
	if _loading:
		return
	_persist_settings({"fps_cap": int(_fps_cap.get_item_metadata(index))})


func _on_vsync_toggled(pressed: bool) -> void:
	if _loading:
		return
	_persist_settings({"vsync": pressed})


func _on_shadow_quality_selected(index: int) -> void:
	if _loading:
		return
	_persist_settings({"shadow_quality": str(_shadow_quality.get_item_metadata(index))})


func _on_brightness_changed(_value: float) -> void:
	if _loading:
		return
	_refresh_labels()
	_persist_settings({"brightness": _brightness.value})


func _on_gamma_changed(_value: float) -> void:
	if _loading:
		return
	_refresh_labels()
	_persist_settings({"gamma": _gamma.value})


func _on_camera_perspective_selected(index: int) -> void:
	if _loading:
		return
	var perspective := "first_person" if index == 1 else "third_person"
	_persist_camera_preferences({"camera_perspective": perspective})


func _on_camera_shoulder_selected(index: int) -> void:
	if _loading:
		return
	_persist_camera_preferences({"camera_shoulder": "left" if index == 1 else "right"})


func _on_fov_changed(_value: float) -> void:
	if _loading:
		return
	_refresh_labels()
	_persist_camera_preferences({"camera_fov": _fov.value})


func _on_sensitivity_changed(_value: float) -> void:
	if _loading:
		return
	_refresh_labels()
	_persist_camera_preferences({"mouse_sensitivity": _sensitivity.value})


func _on_invert_y_toggled(pressed: bool) -> void:
	if _loading:
		return
	_persist_camera_preferences({"invert_y": pressed})


func _on_camera_motion_toggled(pressed: bool) -> void:
	if _loading:
		return
	_persist_camera_preferences({"camera_motion": pressed})


func _on_clinical_guidance_toggled(pressed: bool) -> void:
	if _loading:
		return
	_persist_settings({"clinical_guidance": pressed})


func _on_typewriter_changed(_value: float) -> void:
	if _loading:
		return
	_refresh_labels()
	_persist_settings({"typewriter_speed": _typewriter.value})


func _on_text_scale_changed(_value: float) -> void:
	if _loading:
		return
	_refresh_labels()
	_persist_settings({"text_scale": _text_scale.value})


func _on_high_contrast_toggled(pressed: bool) -> void:
	if _loading:
		return
	_persist_settings({"high_contrast_alerts": pressed})


func _persist_camera_preferences(patch: Dictionary) -> void:
	var full_patch := {
		"camera_perspective": "first_person" if _camera_perspective.selected == 1 else "third_person",
		"camera_shoulder": "left" if _camera_shoulder.selected == 1 else "right",
		"camera_fov": _fov.value,
		"mouse_sensitivity": _sensitivity.value,
		"invert_y": _invert_y.button_pressed,
		"camera_motion": _camera_motion.button_pressed,
	}
	for key in patch:
		full_patch[key] = patch[key]
	_persist_settings(full_patch)
	_save_camera_legacy_config()
	_apply_camera_to_live_rig()


func _save_camera_legacy_config() -> void:
	var config := ConfigFile.new()
	config.load(PLAYER_SETTINGS_CONFIG)
	config.set_value("meta", "schema_version", CAMERA_SETTINGS_SCHEMA)
	config.set_value("camera", "mouse_sensitivity", _sensitivity.value)
	config.set_value("camera", "invert_y", _invert_y.button_pressed)
	config.set_value("camera", "stick_sensitivity", float(config.get_value("camera", "stick_sensitivity", 2.4)))
	config.set_value("camera", "first_person_default", _camera_perspective.selected == 1)
	config.set_value("camera", "fov", _fov.value)
	config.set_value("camera", "camera_shoulder", "left" if _camera_shoulder.selected == 1 else "right")
	config.set_value("camera", "camera_motion", _camera_motion.button_pressed)
	if config.save(PLAYER_SETTINGS_CONFIG) != OK:
		push_warning("SettingsMenu: could not save camera preferences")


func _apply_camera_to_live_rig() -> void:
	var rig := get_tree().root.find_child("CameraRig", true, false)
	if rig != null and rig.has_method("set_player_preferences"):
		rig.call("set_player_preferences", _camera_perspective.selected == 1, _fov.value)
		rig.set("shoulder_side", -1.0 if _camera_shoulder.selected == 1 else 1.0)
		if rig.has_method("set_camera_motion_enabled"):
			rig.call("set_camera_motion_enabled", _camera_motion.button_pressed)
	var input_router := get_tree().root.find_child("InputRouter", true, false)
	if input_router != null and input_router.has_method("apply_settings"):
		input_router.call("apply_settings", {
			"mouse_sensitivity": _sensitivity.value,
			"invert_y": _invert_y.button_pressed,
		})


func _persist_settings(patch: Dictionary) -> void:
	var manager := _save_manager()
	if manager != null and manager.has_method("update_settings"):
		manager.call("update_settings", patch)
	_show_saved_feedback()
	_refresh_labels()


func _show_saved_feedback() -> void:
	_saved_pill.visible = true
	_saved_pill.modulate.a = 0.0
	if _saved_tween != null and _saved_tween.is_valid():
		_saved_tween.kill()
	_saved_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_saved_tween.tween_property(_saved_pill, "modulate:a", 1.0, 0.16)
	_saved_tween.tween_interval(1.5)
	_saved_tween.tween_property(_saved_pill, "modulate:a", 0.0, 0.28)
	_saved_tween.tween_callback(func() -> void:
		if is_instance_valid(_saved_pill):
			_saved_pill.visible = false
	)


func _reset_current_tab_defaults() -> void:
	if _loading:
		return
	_loading = true
	var patch: Dictionary = {}
	match _current_tab:
		0:
			_master.set_value_no_signal(100.0)
			_sfx.set_value_no_signal(80.0)
			_music.set_value_no_signal(70.0)
			_ambience.set_value_no_signal(45.0)
			_voice_mode.select(0)
			_spatial.set_pressed_no_signal(true)
			_mute.set_pressed_no_signal(false)
			patch = {"master_volume": 1.0, "sfx_volume": 0.80, "music_volume": 0.70,
				"ambience_volume": 0.45, "dialogue_mode": "cadence", "spatial_audio": true,
				"muted": false}
		1:
			var graphics := get_node_or_null("/root/GraphicsQuality")
			var auto_tier := 0
			if graphics != null:
				auto_tier = int(graphics.call("_auto_tier", str(graphics.get("gpu_name"))))
				if graphics.has_method("reset_to_auto"):
					graphics.call("reset_to_auto")
			_quality.select(clampi(auto_tier, 0, 2))
			_window_mode.select(1)
			_render_scale.set_value_no_signal(1.0)
			_fps_cap.select(0)
			_vsync.set_pressed_no_signal(true)
			_shadow_quality.select(0)
			_brightness.set_value_no_signal(1.0)
			_gamma.set_value_no_signal(1.0)
			_scale.select(0)
			_reduced_motion.set_pressed_no_signal(false)
			patch = {"fullscreen": true, "display_mode": "fullscreen", "render_scale": -1.0,
				"fps_cap": 0, "vsync": true, "shadow_quality": "auto", "brightness": 1.0,
				"gamma": 1.0, "ui_scale": 1.0, "reduced_motion": false}
			UiSettings.set_ui_scale(1.0)
			UiSettings.set_reduced_motion(false)
			get_tree().root.content_scale_factor = 1.0
		2:
			_camera_perspective.select(0)
			_camera_shoulder.select(0)
			_fov.set_value_no_signal(65.0)
			_sensitivity.set_value_no_signal(1.0)
			_invert_y.set_pressed_no_signal(false)
			_camera_motion.set_pressed_no_signal(false)
			_clinical_guidance.set_pressed_no_signal(true)
			patch = {"camera_perspective": "third_person", "camera_shoulder": "right",
				"camera_fov": 65.0, "mouse_sensitivity": 1.0, "invert_y": false,
				"camera_motion": false, "clinical_guidance": true}
		_:
			_typewriter.set_value_no_signal(45.0)
			_text_scale.set_value_no_signal(1.0)
			_high_contrast.set_pressed_no_signal(false)
			_controls_text.text = "Select a keycap to rebind. Duplicate keys are rejected."
			patch = {"input_bindings": {}, "typewriter_speed": 45.0,
				"text_scale": 1.0, "high_contrast_alerts": false}
	_loading = false
	if _current_tab == 0:
		_apply_audio()
	elif _current_tab == 1:
		_apply_window_display("fullscreen")
		_resolution.disabled = true
		_save_display_preferences()
		_persist_settings(patch)
	elif _current_tab == 2:
		_persist_camera_preferences(patch)
	else:
		_persist_settings(patch)
	_refresh_labels()
	_focus_setting(_default_setting_for_tab(_current_tab))
	_play_ui("ui_confirm")


func _on_reset_tab_defaults_pressed() -> void:
	_reset_current_tab_defaults()


func _on_audio_test_pressed() -> void:
	var audio := get_node_or_null("/root/PharmacyAudio")
	if audio != null and audio.has_method("play_ui"):
		audio.call("play_ui", "clinical_success")
	else:
		_play_ui("ui_confirm")


func _on_reset_save_pressed() -> void:
	if not _reset_confirmation_armed:
		_reset_confirmation_armed = true
		_reset_save_button.text = "CLICK AGAIN TO CONFIRM RESET"
		_reset_confirmation_timer.start()
		_play_ui("ui_notice")
		return
	_reset_confirmation_armed = false
	_reset_confirmation_timer.stop()
	var manager := _save_manager()
	if manager == null:
		push_error("SettingsMenu: SaveManager autoload is unavailable.")
		return
	manager.call("reset_save")
	var graphics := get_node_or_null("/root/GraphicsQuality")
	if graphics != null and graphics.has_method("reset_to_auto"):
		graphics.call("reset_to_auto")
	_loading = true
	_load_controls_from_settings()
	_loading = false
	_reset_save_button.text = "CAREER SAVE RESET"
	_reset_confirmation_timer.wait_time = 1.8
	_reset_confirmation_timer.start()
	_play_ui("ui_confirm")
	_show_saved_feedback()


func _on_reset_confirmation_timeout() -> void:
	_reset_confirmation_armed = false
	if is_instance_valid(_reset_save_button):
		_reset_save_button.text = "RESET CAREER SAVE"
	_reset_confirmation_timer.wait_time = 4.0


func _on_audio_test_preview() -> void:
	_on_audio_test_pressed()


func _on_back_pressed() -> void:
	if _returning:
		return
	_returning = true
	_play_ui("ui_back")
	await MenuStyle.transition_to(get_tree(), BACK)
	_returning = false


func _on_apply_return_pressed() -> void:
	if _returning:
		return
	_play_ui("ui_confirm")
	_on_back_pressed()


func _play_ui(cue: String) -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_ui"):
		audio.call("play_ui", cue)
	elif _kit != null and _kit.has_method("play"):
		_kit.call("play", cue)
