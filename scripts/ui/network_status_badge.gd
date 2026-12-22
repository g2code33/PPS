extends HBoxContainer
## NetworkStatusBadge — the Offline / Online / LAN Host / LAN Client dot.
##
## Sits in the main menu and the pause menu. Zero GPU cost: two flat Controls
## (a ColorRect dot and a Label), no textures, no animation. The badge reads
## the OnlineManager autoload through the guarded path lookup (the Speech
## pattern), so it renders honestly as OFFLINE when the autoload is missing
## instead of crashing the menu that hosts it.
##
## It never initiates anything — no probe, no flush. A badge that phones home
## would break the offline-first guarantee it exists to report on.

## State → dot colour. Kept in sync with OnlineManager.STATE_NAMES; unknown
## states (a future enum value this build predates) fall back to OFFLINE's
## muted dot rather than guessing.
const STATE_COLORS := {
	"OFFLINE": Color(0.70, 0.77, 0.72, 1.0),
	"ONLINE_READY": Color(0.059, 0.42, 0.31, 1.0),
	"LAN_HOST": Color(0.94, 0.76, 0.30, 1.0),
	"LAN_CLIENT": Color(0.94, 0.95, 0.91, 1.0),
}

var _manager: Node = null

@onready var _dot: ColorRect = $Dot
@onready var _label: Label = $Label


func _ready() -> void:
	_manager = get_node_or_null("/root/OnlineManager")
	if _manager != null and _manager.has_signal("connection_state_changed"):
		_manager.connect("connection_state_changed", _on_state_changed)
	_refresh()


func _on_state_changed(_previous: String, _current: String) -> void:
	_refresh()


func _refresh() -> void:
	var state_name := "OFFLINE"
	if _manager != null and _manager.has_method("state_name"):
		state_name = str(_manager.call("state_name"))
	if not STATE_COLORS.has(state_name):
		state_name = "OFFLINE"
	_label.text = state_name
	_dot.color = STATE_COLORS[state_name]
	if _manager == null:
		tooltip_text = "OnlineManager autoload not registered — offline by design"
	else:
		tooltip_text = "Network status"
