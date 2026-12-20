---
name: aaa-modern-game-ui
description: >
  PPS-specific EA Sports FC-inspired broadcast glass UI for Godot 4.7.2:
  readable no-truncation layouts, restrained gold/teal accents, and lightweight
  Tween feedback suitable for Intel HD 520-class hardware.
---

# AAA Modern Game UI — PPS

Use this skill for PPS menus, HUDs, setup screens, and broadcast-style overlays.
It combines the installed `game-ui-ux`, `godot-ui-control`, `game-feel`, and
`oil-ui` references with the project's concrete visual and performance constraints.

## Visual direction

Build a restrained broadcast-glass system, not a collection of heavy cards.

- **Glass fill:** `#0B0F17` at **84% alpha**. In Godot this is approximately
  `Color(0.043137, 0.058824, 0.090196, 0.84)`.
- **Edges:** crisp **1 px** borders. Use a quiet border for separation and a
  gold or teal border only for focus, selection, or an important status.
- **Primary accent:** gold `#F5B841` (approximately
  `Color(0.960784, 0.721569, 0.254902, 1.0)`).
- **Secondary accent:** teal `#2DD4BF` (approximately
  `Color(0.176471, 0.831373, 0.749020, 1.0)`).
- Read shared colors from **`res://theme/`**, principally
  `res://theme/tokens.tres`. Define and reuse tokens such as
  `Colors/colors/glass`, `Colors/colors/accent_gold`, and
  `Colors/colors/accent_teal` for these values; do not scatter hex constants
  through scenes. If those tokens do not exist yet, add them to the theme during
  the UI implementation; do not change `project.godot` or `.import` files as
  part of installing this skill.
- Use a dark translucent fill and a fine border to suggest glass. Do **not** use
  a full-screen real-time blur, large blurred shadows, or an expensive glass
  shader on the low-power target.
- Favor a broadcast hierarchy: a compact status strip, clear section labels,
  large selection targets, and a single obvious primary action. Menus should
  communicate through labels, icons, compact controls, and visual hierarchy;
  longer explanations belong in tutorials.

## Layout and readability

1. Use anchors and Containers for responsive placement. Let VBox, HBox, Grid,
   and Margin containers distribute space instead of relying on fixed coordinates.
2. **Zero text truncation:** do not enable `clip_text`, ellipsis trimming, or a
   fixed label width that cuts off a selection. Use wrapping where appropriate,
   enough minimum width/height, and containers that grow with the text.
3. Check every label and button at **100%, 125%, and 150% UI scale**, plus the
   compact layout. Verify that no text, focus ring, or action is clipped.
4. Give every screen one deliberate initial focus owner. Keep keyboard and
   gamepad navigation visible and predictable; do not rely on hover alone.
5. Preserve safe-area margins and keep the primary action visible at small
   logical canvas sizes.

## Lightweight Godot 4.7.2 motion

Target **Godot 4.7.2**. Where a general reference mentions a newer Godot API,
use the equivalent 4.7.2-compatible API rather than introducing a 4.8-only
feature.

Use `Tween` for short, purposeful feedback. Opacity is the preferred animation;
a small translation is acceptable only on a non-container top-level panel.

```gdscript
const UiSettings := preload("res://scripts/ui/ui_settings.gd")

func reveal_panel(panel: Control) -> void:
    if UiSettings.reduced_motion():
        panel.modulate.a = 1.0
        return
    panel.modulate.a = 0.0
    var tween := create_tween()
    tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    tween.tween_property(panel, "modulate:a", 1.0, 0.16)
```

Motion rules for Intel HD 520-class hardware:

- Keep UI transitions around **0.12–0.18 seconds**, with ease-out settling.
- Allow at most **two or three simultaneous UI tweens**; kill a previous
  transition when the same control is retriggered.
- Do not scale Container children, animate layout positions every frame, run
  perpetual loops for interactive feedback, or start full-screen particle effects.
  An explicitly requested ambient backdrop may use one bounded, reduced-motion-aware
  shader clock, paused when hidden; never animate the menu controls themselves.
- Avoid per-frame allocations and continuous full-screen redraws for ordinary UI.
  A static translucent panel is preferable to a blurred backdrop.
- Reduced motion must produce an immediate, fully visible state with no motion.

## Acceptance check

Before finishing a UI task:

- Inspect the rendered screen, not only the scene tree.
- Confirm the glass fill, 1 px borders, and theme accents are consistent.
- Confirm all text is fully readable at every supported UI scale.
- Exercise pointer, keyboard, and gamepad focus paths where supported.
- Confirm reduced motion and rapid repeated input do not leave a panel hidden,
  moving, or with a stale tween.
- Run the relevant native UI/layout tests and report any untested hardware or
  production-export limitation explicitly.

## Related installed skills

- `.agents/skills/game-ui-ux/SKILL.md` — screen flow, scaling, safe areas, focus.
- `.agents/skills/godot-ui-control/SKILL.md` — Godot Control, containers, themes.
- `.agents/skills/game-feel/SKILL.md` — restrained feedback and accessibility.
- `.agents/skills/oil-ui/SKILL.md` — visual direction and screenshot review.
