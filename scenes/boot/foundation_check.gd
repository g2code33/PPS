extends Control
## PPS foundation self-test.
##
## This is deliberately the only script in the repository at Phase 1. It exists
## so the project owner (and any future CI) can prove, in one run, that the
## foundation is coherent before gameplay code is written:
##
##   * project.godot loads without errors,
##   * the Godot version matches the declared target,
##   * the renderer is the mandated GL Compatibility backend,
##   * every input action the design depends on is bound,
##   * the design-token theme loads and exposes the expected colours,
##   * the 3D physics layer names the architecture refers to are defined.
##
## It is NOT gameplay. It will be removed from `run/main_scene` once a real
## gameplay scene exists (see docs/PRODUCTION_ROADMAP.md, Milestone M1).

const TARGET_ENGINE := "4.7"
const THEME_PATH := "res://theme/tokens.tres"
const REQUIRED_ACTIONS := [
	"move_forward", "move_back", "move_left", "move_right",
	"look_up", "look_down", "look_left", "look_right",
	"interact", "toggle_perspective", "camera_shoulder", "sprint", "pause",
	# added in Phase 10 with the player rig; the self-test asserts them so a
	# later edit that drops one fails here rather than in the controls screen
	"jump", "zoom_in", "zoom_out", "camera_reset",
]
const REQUIRED_LAYERS := [
	"World", "Player", "Interactable", "Characters", "Trigger", "HeldObject",
]

var _failures := 0

@onready var _status: Label = $Margin/VBox/Status
@onready var _quit_button: Button = $Margin/VBox/Quit


func _ready() -> void:
	_quit_button.pressed.connect(_on_quit_pressed)
	_run_checks()


func _run_checks() -> void:
	var lines: Array[String] = []

	lines.append(_line("Engine version", Engine.get_version_info()["string"],
		Engine.get_version_info()["string"].begins_with(TARGET_ENGINE)))

	var renderer := str(ProjectSettings.get_setting("rendering/renderer/rendering_method", ""))
	lines.append(_line("Renderer (GL Compatibility mandatory)", renderer,
		renderer == "gl_compatibility"))

	var actions_ok := true
	for action in REQUIRED_ACTIONS:
		if not InputMap.has_action(action):
			actions_ok = false
	lines.append(_line("Input actions bound (%d required)" % REQUIRED_ACTIONS.size(),
		"all present" if actions_ok else "MISSING", actions_ok))

	var tokens: Theme = null
	if ResourceLoader.exists(THEME_PATH):
		tokens = load(THEME_PATH) as Theme
	var theme_ok := tokens != null and tokens.has_color("primary", "Colors")
	lines.append(_line("Design tokens (%s)" % THEME_PATH,
		"loaded" if theme_ok else "MISSING/INVALID", theme_ok))

	var layers_ok := true
	for layer_name in REQUIRED_LAYERS:
		var found := false
		for i in range(1, 33):
			if str(ProjectSettings.get_setting("layer_names/3d_physics/layer_%d" % i, "")) == layer_name:
				found = true
				break
		if not found:
			layers_ok = false
	lines.append(_line("3D physics layer names", "all present" if layers_ok else "MISSING", layers_ok))

	var header := "PPS — The Practice · foundation checks: %s" % (
		"ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	print(header)
	for l in lines:
		print("  ", l)
	print("RESULT: ", "PASS" if _failures == 0 else "FAIL")

	_status.text = header + "\n\n" + "\n".join(lines) + (
		"\n\nFoundation is coherent. Next: Milestone M1 (first walkable scene)."
		if _failures == 0 else "\n\nFix the failures above before continuing.")


func _line(label: String, value: String, ok: bool) -> String:
	if not ok:
		_failures += 1
	return "%s %s — %s" % ["[ OK ]" if ok else "[FAIL]", label, value]


func _on_quit_pressed() -> void:
	get_tree().quit(0 if _failures == 0 else 1)
