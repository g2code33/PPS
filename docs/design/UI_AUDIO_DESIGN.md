# UI & Audio Design — PPS, PROMPT 17

**Status: launch/setup shell updated; Godot headless scene and UI tests pass.
Manual desktop playtest and audio review remain outstanding.**

---

## 1. Visual identity

A pharmacy, not a website. The title and setup flow is an in-game presentation:
full-bleed pharmacy art, a dark translucent grade, warm gold focus states and short,
action-led labels. The pharmacy green remains the brand anchor. Clinical panels and
readouts keep the separate light, high-legibility treatment.

### Palette (as implemented in `theme/tokens.tres` and scene overrides)

| Role | Value (linear RGBA) | Approx. hex | Use |
| --- | --- | --- | --- |
| Launch backdrop | authored pharmacy render + dark shader grade | varies | Splash, menu and setup flow |
| Launch surface | deep green-black translucent panel | `#07110F` | Choice cards and options |
| Paper | `(0.94, 0.95, 0.91, 1)` | `#F0F2E8` | Launch-screen copy |
| Gold accent | `(0.94, 0.76, 0.30, 1)` | `#F0C24D` | Selection, focus and primary action |
| Pharmacy green | `(0.059, 0.42, 0.31, 1)` | `#0F6B4F` | Brand and navigation icons |
| Clinical surface | theme `panel` style | `#FFFFFF` | In-play clinical panels |
| Ink | `(0.122, 0.149, 0.165, 1)` | `#1F262A` | Clinical body text |
| Divider | `(0.902, 0.914, 0.922, 1)` | `#E6E9EB` | Hairlines |
| Danger / safety | `(0.71, 0.2, 0.2, 1)` | `#B53333` | Safety-cap notices only |
| Warning text | `(0.788, 0.471, 0.055, 1)` | `#C9780E` | Warnings; large text only |

The backdrop is darkened behind navigation and text. Gold is used for emphasis, not
small body copy; clinical readouts retain the existing light theme.

### Typography

No font files ship. The theme uses the engine default with explicit sizes everywhere
(11 px captions, 12–13 px supporting, 14–16 px body, 22–24 px headings, 40 px score).
Minimum interactive text is 14 px; nothing functional is below 11 px. If a font is added
later it must be SIL OFL-compatible and recorded in `THIRD_PARTY_NOTICES.md` — none is
selected today, deliberately.

### Shape language

- Launch cards: dark translucent glass, warm-gold keyline and a soft, static shadow.
- Buttons: deep pharmacy-green surfaces with a beveled gold keyline. **No button
  is filled solid gold.** A full gold face is not emphasis, it is a second
  selection marker that never moves, so the screen shows two highlights at once
  (one pinned to the first row, one following the arrow keys). The selection is
  carried by the gold instead: the keyline thickens from 1 px to 3 px, a soft gold
  glow appears and the label warms to gold, and all of that travels with focus.
  Hover and focus share one cursor, so exactly one row is marked at a time.
  Hover/focus motion is short and stops when reduced motion is enabled.
- Interactive targets remain at least 44 px high; cinematic menu actions use
  larger targets. Buttons, toggles, dropdowns and sliders share the project
  theme so in-game overlays and dynamically built controls do not fall back to
  unrelated engine-default styling.
- Clinical panels: theme `panel` StyleBoxFlat, white fill and restrained borders.
- Focus: gold keyline plus 44 px+ targets; every screen's first control is focused on
  entry so keyboard/gamepad works without the mouse, and the gold moves with it.
- Unavailable entries (network features that do not exist yet) stay visible for
  discoverability but leave the keyboard order: the selection skips them instead of
  stopping on a row that cannot be entered, and hovering one never lights it.
- One panel visible at a time. The HUD shows at most the objective line and a Menu
  button; panels (console, dispensing, info cards) occupy the same layer discipline.

### Motion budget

The launch path uses a short fade/slide entrance and a fade-through-black scene change.
Nothing loops, blinks or pulses. Reduced motion skips both entrance and scene
transitions; the preference is persisted in `pps_ui_settings.cfg`.

## 2. Screen inventory and flow

New practice → `learning_mode.tscn` (Step 1/3) → `level_select.tscn` (2/3) →
`scenario_select.tscn` (3/3) → `pharmacy_play.tscn`.

| Screen | File | Purpose | Back behaviour |
| --- | --- | --- | --- |
| Splash | `splash.tscn` | Cinematic brand entry with visible start action | Any key, click or start button |
| Main menu | `main_menu.tscn` | New / Continue / Progress / Settings / Help / Quit | n/a (root) |
| Learning mode | `learning_mode.tscn` | Guided vs Independent, equally weighted | Escape → menu |
| Level select | `level_select.tscn` | Foundation / Intermediate / Advanced profiles | Escape → learning mode |
| Scenario select | `scenario_select.tscn` | Encounters filtered by mode/level from `lern_*.json` | Escape → level |
| Settings | `settings_menu.tscn` | Game-style Sound / Display / Controls tabs; changes apply live | Escape → menu |
| Progress | `progress_screen.tscn` | Encounters, average score, safety-capped count, milestones | Escape → menu |
| Help | `help.tscn` | Modes, levels, 13 workflow steps, disclaimers | Escape → menu |
| Pause | `pause_menu.tscn` | Resume / settings / restart / return to menu / quit | Escape opens and closes it; the Menu button does the same |
| Results | `results_screen.tscn` | Post-encounter debrief: score, safety banner, did-well / missed / areas | Again → scenario select; Return → menu |

In-game overlays (all in `pharmacy_play.tscn`): HUD (objective line + Menu button),
InteractionPrompt (existing, unmodified), PatientConsole (existing, unmodified),
DispensingPanel (existing, unmodified — it is the prescription-assessment and
counselling interface), MedicineInfo, InventoryPanel (read-only), MeasurementsCard
(renders only recorded readings), FeedbackBanner, ResultsScreen, PauseMenu.

`pps_encounter.cfg` carries `mode` / `level` / `scenario_id` from the selection flow to
the playable scene. **Nothing in the runtime consumes it yet** — encounter wiring is a
later phase. It is the agreed handoff point and is documented as such in the scene and
in the production report; the game opens the pharmacy with the selection persisted, not
yet applied.

## 3. In-game interface rules

- The counter stays visible: panels anchor to centre with margins, never to edges;
  maximum panel width ≈ 44% for the console (existing design), ~600 px for info cards.
- Prompts name objects and verbs in words ("Inspect", "Browse", "Take a reading");
  disabled actions show their reason. No icons without words. No glow, no pulse.
- The HUD never grabs input and never shows more than one line of objective text.
- Feedback is a quiet bottom banner for 2.4 s: info / success / warning / safety.
- Safety-critical outcome is surfaced as a red-tinted banner with the words "Safety
  issue", never as colour alone, and the score is shown capped at 50.

## 4. Audio design

Constraints honoured: **no music during a consultation** (GDD §10), no third-party
samples, no voice. Every *sound effect* is synthesised in-repo. The menu theme is the
one supplied asset and is covered separately below.

### Menu music

One playlist, owned by the `Music` autoload (`scripts/audio/music_director.gd`,
ADR-014). Every `.ogg` / `.mp3` / `.wav` in `assets/audio/music/` is a track; they
play in a fixed order (anything named `menu_theme.*` first, then alphabetical) and
the list loops. Order is not shuffled, because a repeatable run is a requirement of
the teaching case.

It starts with the first screen (the splash), fades in over 1.2 s, and fades out
when the current scene is a gameplay scene — the pharmacy keeps its room ambience
and its consultations, nothing else. The rule is applied by watching
`get_tree().current_scene`, so no menu has to announce itself and the pause menu is
correctly treated as "still in play"; coming back out resumes the track that was
playing rather than starting the list again. See the README in that folder for the
ffmpeg conversion — Godot cannot import `.m4a`, `.aac` or `.flac`. No file committed
means silence and one log warning, never a failed boot.

### Buses

`Master → Music / Ambience / SFX`. Created by `AudioKit.ensure_buses()`; volumes persisted to
`user://pps_ui_settings.cfg [audio]` (schema v1) with the display section preserved
across writes (and vice-versa) by both writers. Mute maps Master to −80 dB; bus
indices via `bus_index()`.

### Sound inventory (26, `assets/audio/original/`, register `AUDIO_REGISTER.json`)

| Group | Files | Notes |
| --- | --- | --- |
| UI chrome | `ui_click`, `ui_hover`, `ui_confirm`, `ui_back`, `ui_panel_open`, `ui_panel_close`, `ui_toggle_on`, `ui_toggle_off`, `ui_error`, `ui_notice`, `ui_safety` | Short, dry, felt more than heard |
| Room | `ambience_pharmacy_room`, `ambience_distant_street` | Baked with faded edges; re-armed on `finished` for looping |
| Counter / door | `counter_bell`, `door_open`, `door_close` | |
| Footsteps | `footstep_hard_01…04` | Deterministic rotation; no random pitch |
| Equipment | `equipment_confirm`, `label_printer`, `bp_inflate`, `scale_beep`, `thermometer_beep`, `page_turn` | No device produces readings; sounds only |

Footsteps are observed, never commanded: `scripts/audio/footstep_tracker.gd` reads the
player body's public `planar_speed` and ground state, accumulates distance, and asks
`AudioKit.play_footstep()` every ~0.72 m. It does not touch gameplay code, input, or
animation. `pharmacy_play.tscn` carries a `RoomAudio` node (`ambience_pharmacy_room`)
and the `Footsteps` tracker; the tracker is bound by `play_session.gd`, the one script
that knows the scene layout.

Volume controls live in Settings (Master/Ambience/SFX sliders + Mute) and take effect
live via `AudioKit.set_volumes()`. Interface sounds play only on explicit user action;
there are no hover sounds on keyboard navigation paths that would machine-gun.

**Licensing:** every synthesised sound effect is original to this project; no
attribution obligations; recorded in `THIRD_PARTY_NOTICES.md` and
`docs/production/ASSET_REGISTER.md` §13. The menu theme is supplied music: its title,
author and licence must be recorded in `assets/audio/AUDIO_REGISTER.json` when the
file lands, because shipping music without its licence recorded is how a project
loses the right to its own soundtrack.
Nothing in this section has been heard by a human reviewer — see Limitations.

## 5. Accessibility

| Requirement | How it is met | Verified |
| --- | --- | --- |
| UI scale 100/125/150 % | `UiSettings.set_ui_scale()` → root window `content_scale_factor`; persisted | Persisted & code-reviewed only |
| Readable text | 16 px body floor in menus; 11 px only for fine print; contrast ≥ AA everywhere | Static (validator + palette arithmetic) |
| Keyboard navigation | All menus/overlays focus a first control on open; engine focus ring; Escape consistent per scene; Tab order follows layout | Code-reviewed; **not run** |
| Clear interaction indicators | Word-verb prompts with reasons for disabled actions | Static |
| Colour contrast | Table above; yellow never text; safety conveyed by words + colour | Static |
| Audio controls | Settings sliders + mute; persisted | Code-reviewed; **not heard** |
| Reduced motion | Flag persisted and surfaced; no animations exist today to suppress | Code-reviewed |
| Subtitles | All patient lines are text; there is no voiced content to subtitle | n/a by design |
| Touch targets | ≥44 px everywhere in scenes/ui (machine-checked); 24 px safe-area margins on handheld layouts | Validator enforces 44 px on Buttons |

## 6. Mobile preparation — explicitly not "complete"

What was done: layouts use anchored containers and grow/shrink factors instead of fixed
pixel positions where feasible; touch targets ≥44 px; `content_scale_factor` supports
scale-up; no screen depends on hover or right-click; text wraps; safe-area-aware
margins (24 px) on full-screen menus.

What was **not** done and must not be claimed: testing on any physical phone or tablet,
GL Compatibility behaviour on Mali/Adreno/Apple GPUs, touch-gesture ergonomics,
orientation handling, on-screen keyboard interplay with the free-text box, performance
on mobile-class CPUs, battery/thermal behaviour. **Mobile usability is prepared, not
complete, and cannot be called complete until tested on actual supported devices.**

## 7. Validation summary

See `docs/production/UI_AUDIO_PRODUCTION_REPORT.md` and `UI_AUDIO_VALIDATION.json`.
Headline: `tools/ui/validate_ui.py` PASS (18 scenes, 0 errors); `gdlint` clean across
`scripts/ui`, `scripts/audio`, `scripts/gameplay`, `tests/ui_test.gd`;
`python3 tools/ui/validate_ui.py` re-runnable any time. Godot runtime: never executed —
no binary in this workspace.

## 8. Known limitations and open items

1. Nothing has been rendered or heard; every scene is unvalidated in-engine.
2. `pps_encounter.cfg` has no consumer; the mid-encounter save/resume does not exist, so
   "Continue practice" re-enters the room with the last selection rather than resuming.
3. `progress_screen.gd` re-implements the milestone rules from `progress_store.py`;
   the two have never been executed against each other. If they disagree, the Python
   store is the reference and the GD script must be corrected.
4. The theme (`tokens.tres`) has never been loaded by Godot; a name typo there fails
   silently at runtime.
5. `inventory_panel.tscn` is a display surface; stock truth is the ledger. No reorder
   purchase flow exists (out of scope).
6. Measurements are displayed verbatim; no range checking, scoring, or interpretation
   exists or may be added without clinical review.
7. results_screen open() before set_assessment() logs a warning and shows an empty
   panel — by design for previews, not for production flow.
