class_name PPSUITheme
extends RefCounted
## Small, reusable style factories for the PPS glass-and-emerald menu language.
## Each call returns a new StyleBoxFlat so state overrides never mutate one another.

const PHARMACY_TOKENS := preload("res://theme/tokens.tres")
const COL_BG_GLASS := Color(0.05, 0.08, 0.07, 0.82)
const COL_BG_HOVER := Color(0.08, 0.16, 0.12, 0.92)
const COL_BORDER_SUBTLE := Color(1.0, 1.0, 1.0, 0.22)
const COL_EMERALD := Color(0.129412, 0.721569, 0.45098, 1.0) # #21B873
const COL_GOLD := Color(0.878431, 0.729412, 0.258824, 1.0) # #E0BA42
const COL_TEXT_PRIMARY := Color(0.96, 0.97, 0.97, 1.0)
const COL_TEXT_MUTED := Color(0.66, 0.72, 0.70, 1.0)
const COL_INK := Color(0.02, 0.035, 0.03, 1.0)


static func create_glass_panel(radius: int = 8, accent_top: bool = false) -> StyleBoxFlat:
	return create_pharmacy_glass_panel("emerald" if accent_top else "subtle", radius)


## Duplicate the authored Theme resource so per-control state changes never
## mutate the shared token. The fill and 1 px border stay lightweight on GL.
static func create_pharmacy_glass_panel(
		accent: String = "emerald",
		radius: int = 10
) -> StyleBoxFlat:
	var style_name := "pharmacy_glass_gold" if accent == "gold" else "pharmacy_glass"
	var resource := PHARMACY_TOKENS.get_stylebox(style_name, "PanelContainer")
	var style: StyleBoxFlat
	if resource is StyleBoxFlat:
		style = (resource as StyleBoxFlat).duplicate(true) as StyleBoxFlat
	else:
		style = StyleBoxFlat.new()
	style.bg_color = COL_BG_GLASS
	style.set_border_width_all(1)
	match accent:
		"emerald":
			style.border_color = COL_EMERALD
		"gold":
			style.border_color = COL_GOLD
		_:
			style.border_color = COL_BORDER_SUBTLE
	style.set_corner_radius_all(radius)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 14.0
	style.content_margin_bottom = 14.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.0)
	style.shadow_size = 0
	style.shadow_offset = Vector2.ZERO
	style.anti_aliasing = true
	return style


static func create_nav_button_style(active: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = COL_BG_HOVER if active else Color(0.0, 0.0, 0.0, 0.0)
	style.set_corner_radius_all(6)
	style.set_border_width_all(1 if active else 0)
	style.border_width_left = 1 if active else 0
	style.border_color = COL_GOLD if active else Color(0.0, 0.0, 0.0, 0.0)
	style.content_margin_left = 14.0
	style.content_margin_right = 12.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	return style


static func create_tab_style(active: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(COL_EMERALD.r, COL_EMERALD.g, COL_EMERALD.b, 0.24) \
		if active else Color(0.05, 0.08, 0.07, 0.55)
	style.set_corner_radius_all(5)
	style.set_border_width_all(0)
	style.border_width_bottom = 1 if active else 0
	style.border_color = COL_EMERALD
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	return style


static func create_keycap_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.16, 0.15, 0.90)
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 2
	style.border_color = Color(1.0, 1.0, 1.0, 0.35)
	style.set_corner_radius_all(4)
	style.content_margin_left = 7.0
	style.content_margin_right = 7.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	return style
