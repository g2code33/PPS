# Decision Register

An ADR-lite log. Each entry records a decision that constrains future work, so it
is not silently revisited. **Status values:** `Accepted`, `Proposed`, `Open`,
`Superseded`.

Add new entries at the bottom. Never rewrite the reasoning of an accepted decision
— supersede it with a new entry instead.

---

## ADR-001 — Godot 4.7.x, GL Compatibility renderer
**Status:** Accepted · Phase 1

**Decision.** Target Godot 4.7.x (pinned `4.7.2-stable`) and use the
**GL Compatibility** rendering backend, not Forward+ or Mobile.

**Why.** The mandated development machine is an HP EliteBook 840 G3 with Intel HD
520 integrated graphics and no dedicated GPU. Forward+ requires compute shaders
and modern GPU features that this class of hardware handles poorly or not at all.
GL Compatibility targets OpenGL 3.3 / GLES 3.0, which the HD 520 supports, and is
also the path of least resistance for the eventual Android/iOS targets.

**Consequences.**
- No volumetric fog, no SDFGI, no advanced screen-space effects.
- Lighting is largely baked / static, with few real-time shadow casters.
- Visual quality must come from modelling, material craft, texture discipline and
  lighting composition — which is the plan anyway.
- `project.godot` asserts `rendering/renderer/rendering_method="gl_compatibility"`
  and the foundation self-test fails if it is changed.

**Revisit if:** a measured test on target hardware shows Forward+ is viable and
the visual gain is judged worth the risk.

---

## ADR-002 — Windows as well as Linux, but Linux-first tooling
**Status:** Accepted · Phase 1

**Decision.** All tooling and scripts must run on Ubuntu Linux first; Windows
support is a shipping requirement for the game, not for the toolchain.

**Why.** The owner develops on Ubuntu. Cross-platform export is a Godot checkbox;
cross-platform *tooling* is real work with no payoff today.

---

## ADR-003 — Data-driven clinical content in typed Resources
**Status:** Accepted · Phase 1

**Decision.** Clinical content (medicines, scenarios, dialogue criteria, assessment
rubrics) is stored in `.tres` Resources with a typed `class_name` per record, or in
versioned JSON/CSV under `data/` where a Resource is a poor fit (large tables,
external review). It is never hard-coded in gameplay scripts, and never authored by
an image or text generator unsupervised.

**Why.** Clinical correctness must be reviewable by a pharmacist without reading
GDScript, diffable in git, and replaceable without touching art or code. It also
keeps the licence/provenance story clean: clinical facts are ours, models are not.

**Consequences.**
- Every clinical record needs a `source` field naming the reference it derives from.
- Anything unverified ships behind an explicit `needs_review` flag and is excluded
  from scored assessment until cleared.

---

## ADR-004 — Autoloads only for genuine global services
**Status:** Accepted · Phase 1

**Decision.** Do not pre-create an autoload for every future system. Introduce one
only when a second independent consumer needs it. Communication defaults to
signals and direct references; a global singleton is a last resort.

**Why.** Empty singletons ("GameManager", "EventBus", "UIManager" written on day one)
are the most common source of unmaintainable Godot projects. Phase 1 deliberately
ships **zero** autoloads.

---

## ADR-005 — No placeholder asset folders
**Status:** Accepted · Phase 1

**Decision.** Create asset directories only when a real asset lands in them
(`.gitkeep` files are created for the top-level roots so structure is visible, but
no empty category trees are committed "for later").

**Why.** Empty folder trees rot and mislead. The category list lives in
`ASSET_REGISTER.md` as *documentation*, which is where a plan belongs.

---

## ADR-006 — Git LFS deferred
**Status:** Open · Phase 1 · **Owner decision required before Phase 3**

**Issue.** Realistic 3D production will generate binary files (`.blend`, `.glb`,
PNG/WebP textures, OGG audio). A `.blend` per object plus PBR textures can reach
tens of megabytes. Plain git handles this badly.

**Options.**
1. **Enable Git LFS** for the listed binary extensions — best for asset-heavy repos,
   but requires the owner to have `git-lfs` installed and adds a hosting quota
   consideration on GitHub.
2. **Plain git with strict discipline** — keep textures small (≤ 1K, WebP), pack
   `.glb` files, never commit `.blend1` backups, keep `.blend` sources only for
   objects that need editing.
3. **Hybrid** — LFS for `.blend`/`.glb`/`.wav` only; PNG/WebP stay in plain git.

**Recommendation.** Option 3, adopted at the start of Phase 3. `.gitattributes` is
already structured to make the switch a two-line change.

**Status note.** Not urgent today — the repository currently contains no binary
assets. Decide before the first import.

---

## ADR-007 — The foundation self-test is not gameplay
**Status:** Accepted · Phase 1

**Decision.** `scenes/boot/foundation_check.tscn` is the `run/main_scene` for now.
It prints and displays a PASS/FAIL report on engine version, renderer, input
bindings, design tokens and physics layer names.

**Why.** A new Godot project can be broken in ways that only appear at run time
(missed input action, wrong renderer, theme that won't parse). One scene that
proves the foundation is coherent is worth more than four empty gameplay scenes,
and it gives future CI a fast smoke test.

**Retirement.** It is removed from `run/main_scene` at Milestone M1 and kept in the
tree as a regression check.

---

## ADR-008 — Parametric Blender scripting as the primary environment method
**Status:** **Proposed** · Phase 2 · **Owner approval required**

**Decision (proposed).** Build the pharmacy's architecture, furniture and product
packaging primarily with **parametric Blender Python scripts**, using AI generation only
for organic/irregular props and CC0 libraries for textures.

**Why.** Two independent lines of evidence converged:

1. *Licensing.* Free-tier Tripo explicitly does not grant commercial rights and keeps
   IP; free-tier Meshy output is CC BY 4.0, public, and limited to untextured downloads.
   Neither provides textured, privately-owned, commercially-clean output at GHS 0.
   (Full analysis: `production/TOOL_LICENSING_REGISTER.md`.)
2. *Fitness.* Pharmacy furniture is dimensioned, hard-edged and grid-aligned. Text-to-3D
   generators are weakest exactly there, and strongest on organic forms. A generated
   counter would need more Blender correction than authoring it from a script.

**Consequences.**
- Environment components are defined as script parameters (dimensions, tier counts,
  variant), so a layout revision is a parameter change, not a remodel.
- The shell and furniture become *regenerable*, which is unusual and valuable this early.
- Character production (Phase 4) is unaffected and still uses mesh + Mixamo/Mesh2Motion
  animation.

**Alternative if rejected:** AI generation (Meshy free) for everything, accepting
attribution obligations, public outputs, untextured downloads and high correction cost.

---

## ADR-009 — Documentation organised into four subfolders
**Status:** Accepted · Phase 2

**Decision.** `docs/` is split into `project/`, `design/`, `technical/` and
`production/`, per the Phase 2 structural directive. `ENVIRONMENT_LAYOUT.md` was renamed
`design/PHARMACY_ENVIRONMENT_SPECIFICATION.md` to match the required document set and
consolidate, not duplicate, the earlier file.

**Why.** Twelve flat files was already at the limit of navigability; the four categories
map onto who reads what (owner / designers / engineers / producers).

**Consequences.** All cross-references were updated and verified. `docs/README.md` is
the index and must be updated whenever a document is added or moved.

---

## ADR-010 — Asset ID standard: `PPS_<CATEGORY>_<NAME>`
**Status:** Accepted · Phase 2

**Decision.** Adopt the `PPS_<CATEGORY>_<NAME>[_<VARIANT>]` ID scheme for all assets,
with a fixed category code set (`ENV`, `FURN`, `EQUIP`, `PROD`, `CHAR`, `PROP`, `TEX`,
`MAT`). Godot scene files keep Godot's `snake_case.tscn` convention, and the mapping
between asset ID and scene path is recorded in the asset register.

**Why.** Stable, searchable IDs are what make an asset register, a validation script and
a build manifest possible. Forcing engine filenames into the same scheme would fight
GDScript conventions for no benefit.

**Full standard:** `production/ASSET_STANDARD.md`.

---

## ADR-011 — Root layout: `production_assets/` replaces `source_assets/`
**Status:** Accepted · Phase 2

**Decision.** Move editable sources out of `source_assets/` and `reference/` into
`production_assets/source_files/{blender,ai_generated,references}/`. Per-category
*shipped* folders (`production_assets/furniture/` etc.) are **not** created yet, because
an empty category tree rots (ADR-005); category ownership is documented in
`ASSET_REGISTER.md` and created when the first asset of that category lands.

**Why.** Matches the structure the owner specified while keeping exactly one source of
truth for where a file lives (see `ASSET_STANDARD.md` §9). Two parallel copies of the
asset tree would guarantee drift.

**Consequences.** The Godot project root is unchanged — paths inside `res://` are
unaffected, so nothing broke. `.gitignore` updated for the new locations.

---

## ADR-012 — Two coordinate systems: design (DCS) and engine (Godot)
**Status:** **Proposed** · architectural design · **Owner approval required**

**Decision.** Architectural documentation and Blender authoring use a design coordinate
system (X length 0–10, Y depth 0–7 south→north, Z height 0–3.2, origin at the south-west
interior corner). The Godot scene applies one documented conversion at the scene root:
`x = DCS_X − 5.0`, `y = DCS_Z`, `z = 3.5 − DCS_Y`.

**Why.** A floor plan written in Godot's Y-up, floor-centred coordinates is unreadable to a
human and does not match how buildings are described. A plan written in DCS cannot be
dropped into Godot without conversion. Documenting both, with exactly one conversion
table, is safer than silently using one and hoping.

**Consequences.**
- Blend files are authored at 1:1 in DCS and can be checked against the blueprint with a
  ruler.
- The conversion lives in `PHARMACY_ARCHITECTURAL_BLUEPRINT.md` §3.2 and must be repeated
  in the Godot scene root when the shell is built.
- **Never mix conventions within one scene.** This is the failure mode this ADR exists to
  prevent — a room rotated 90° is easy to create and hard to notice.

**Alternative if rejected:** author directly in Godot coordinates, and accept that the
architectural drawings no longer correspond to what a builder would read.

---

## ADR-013 — Plan geometry is machine-validated from a single data source
**Status:** Accepted · architectural design

**Decision.** Every coordinate in the architectural documents is generated from
`tools/floorplan/plan_data.py`, and `tools/floorplan/generate_floorplan.py` validates the
geometry (zones inside the shell and non-overlapping, furniture inside its zone, corridors
clear of furniture, interaction points approachable) before writing the drawings.

**Why.** The first pass of this design had five real defects that only became visible when
the geometry was checked numerically: two overlapping zones, an under-width corridor, a
corridor measured on the wrong axis, a desk blocking a clear-floor requirement, and a
missing patient chair in the measurement area. Hand-written tables would have shipped all
six into production.

**Consequences.** A design change is a data change plus a regeneration. A failing
validation is a stop condition, not a warning to ignore.

---

## ADR-014 — Menu music is one autoload, and it stops in the pharmacy
**Status:** Accepted · post-Phase 2

**Context.** A menu theme was supplied for the game. It has to start on the first
screen and keep playing across every menu. Starting it per scene restarts the loop
on every transition, which turns a soundtrack into a stutter; a second consumer of
one piece of audio state is exactly the case ADR-004 describes.

**Decision.** One autoload, `Music` (`scripts/audio/music_director.gd`), owns the
soundtrack: a playlist of every importable file in `assets/audio/music/`, played in
a fixed order and looped, with the playlist itself acting as the loop (no stream
loops on its own, so a finished track always hands over cleanly). No shuffle —
GDD §6 makes a repeatable run a requirement of the teaching case. It starts with the first screen, loops, and fades out whenever the
current scene is under `res://scenes/gameplay/`. It watches the *current scene*
rather than being told by each screen, so a menu added later cannot forget to
announce itself and the pause menu (a CanvasLayer inside the play scene) counts as
"still in play".

**Why the fade-out is part of the decision.** GDD §10 forbids music during a
consultation: a student listening to a tune is a student not listening to the
patient. Music is a menu property, not a global one, and the pharmacy keeps only
its room ambience.

**Consequences.**
- The theme rides the `Music` bus under `Master`, so Mute and the Master slider
  reach it with no extra wiring. There is deliberately no separate Music slider in
  Settings yet; adding one is a settings-screen change, not an audio change.
- No track committed means silence plus one log warning, never a crash or a boot
  failure (ADR-005 still forbids standing in a placeholder asset).
- **Amended (2026-12-19).** "No track committed" was true of supplied music only and
  turned the first screen silent, which is a bug and not a licence. A *generated*
  theme now lives in `assets/audio/music/fallback/`, written by
  `tools/audio/generate_music.py`, and the loader reads the top folder first and the
  fallback folder only when the top folder is empty. A supplied track therefore
  wins with no code change, and the fallback is not a placeholder in the ADR-005
  sense: it is a finished 30 s composition that is replaced when better music
  arrives.
- `tools/player/check_gdscript_refs.py` treats `_music_player` as an engine object,
  because its `stop()` is Godot's, not `Openable.stop()`.

---

## ADR-015 — Dialogue is spoken by the operating system, one line at a time
**Status:** Accepted · post-Phase 2

**Context.** The pharmacist and the patient were on-screen text only, and a
consultation read in silence is the wrong skill model: the game teaches talking to
people, and a student who only reads never practises hearing a complaint, a
qualifier, or a refusal. The requirement is now explicit — both speakers must be
*heard*, and the voices must be distinguishable.

**Decision.** One autoload, `Speech` (`scripts/audio/speech.gd`), speaks the
dialogue through `DisplayServer.tts_*`. Two speakers are mapped to different
installed voices, with pitch/rate differences (0.88/0.98 vs 1.18/1.04) when the
machine has only one. Lines are queued one at a time; a new question interrupts the
previous exchange, the patient's answer never interrupts its own question.
`PatientConsole` speaks the opening line, the pharmacist's question and the
patient's answer, and calls `Speech.stop()` on close, dismiss and scene teardown.

**Why not recorded voice acting.** The patient's lines are generated from scenario
data, so no fixed script exists to record; adding a scenario would otherwise mean an
actor. A corpus of two voices is also a licence negotiation and hundreds of
megabytes for lines that change with the content.

**Why the mixer is read from the bus.** OS speech bypasses Godot's audio buses
entirely. If `Speech` did not read the Master bus, Mute would silence the game and
leave the patient talking. Bus volume is therefore the single source of truth for
"is the game silent", and no second copy of `pps_ui_settings.cfg` is parsed.

**Consequences.**
- A machine with no synthesiser (headless CI, Linux without speech-dispatcher) gets
  one warning and no voice. Every line remains in the transcript, so nothing about
  the case is lost — voice is additive, never the only channel (WCAG 1.2.1).
- Speech is not recorded, not lip-synced (the patient models have no mouth rig) and
  does not duck Music or Ambience: those bus volumes are tweened by
  `music_director.gd`, and a second writer is how a bus ends up stuck loud or stuck
  silent.
- A watchdog advances the queue if a backend never reports completion, so one
  stalled line cannot make both speakers mute for the rest of the session.
- The patient card resolves `/root/Speech` by path and can stand up its own voice
  node when the autoload is missing (an editor session that predates it). An
  autoload is a convenience, not a dependency: a card whose voice silently vanishes
  because of a stale editor is indistinguishable from a broken feature.
- ADR-004 gains a second exception, and it is the same kind as the first: state that
  outlives every scene and has more than one consumer.

---

## ADR-016 — The pharmacy is quiet: no room tone, and music belongs to menus
**Status:** Accepted · 2026-12-19

**Context.** A continuous synthesised bed under the pharmacy was reported twice, in
the plainest terms available: "there is a background sound which is bad" and then,
after it was rebuilt as a seamless loop with no hum, "there is a background sound
here — remove it". Both reports were about the same thing: a bed loud enough to be
heard sounds like a fault, and a bed quiet enough not to sound like a fault is not
worth the bytes.

**Decision.** Room tone is gone. No scene sets `ambience_key`, so `AudioKit` starts
nothing; the `Ambience` bus and its API remain for a future scene that asks, and the
two beds and their register entries stay on disk rather than being deleted and
regenerated on a whim. The "Room ambience" slider is removed from Settings, because
a control that adjusts silence is a lie. In the same spirit, the music rule is
rewritten as an allow-list of menu scenes (`res://scenes/ui/`) instead of a
deny-list of gameplay: music now stops for **every** scene that is not a menu,
including candidate greyboxes and test rooms that the old rule silently gave a
soundtrack.

**Why not just lower the volume.** Because the reports were about the *character* of
the sound, not its level, and because a room in a teaching game does not need
atmosphere — it needs the student to hear the patient. Every sound that remains is
tied to an event: a UI action, a property being used, a person speaking.

**Consequences.**
- The soundscape is: UI/property effects, spoken dialogue, menu music. Nothing
  plays continuously anywhere in the game.
- `tools/audio/generate_audio.py` still generates the beds and still registers them;
  deleting them is a two-line change if nobody ever opts in.
- The settings screen has Master, SFX and Mute only. `ambience_percent` stays in
  `user://pps_ui_settings.cfg` so an existing saved mix is not rewritten.

## ADR-017 — The clinical drawer: one card, three tabs, a score that is counted

**Context.** The consultation card answered one question — what has this patient
said, what may I ask next — and stopped there. Dispensing lived somewhere else, so
a student's path through a case was: read the card, close it, remember what they
read, find the shelf, hope they remembered the patient's own words. A browser mock
of a richer overlay was built first, and the owner's verdict on its 3D half was
blunt and correct: the game already has GLB characters, shelves and lighting, and a
blocky HTML approximation of them is worse than the thing it claims to preview. The
overlay half was worth keeping.

**Decision.** The patient card becomes a **drawer** with three tabs — COMPLAINT,
HISTORY, DISPENSE — built in `scripts/ui/patient_console.gd`, in the Select
Pharmacist palette: `#0D1117` glass at 85 %, a thin warm keyline, `#F5B841` for
labels and `#2DD4BF` for the state that is live. Tab pills are 44 px tall so the
touch floor still holds. The DISPENSE tab carries the prescription block, a medicine
picker built from `MedicineDatabase`, four counselling points, and a "Dispense &
Counsel" button that refuses to fire without a medicine.

The button reports a **counselling score** — how many of the four points the student
actually ticked — and it is named as such, because "dispensed" and "counselled" are
different claims and only the second one is the skill being taught. The drawer reads
stock (`total_for`) and never writes it: the inventory owns its ledger, and a panel
that deducts its own stock is how a ledger and a shelf stop agreeing. Dispensing is
announced with `dispense_requested(medicine_id)` and the gameplay layer decides.

**Why the mock stays, without the 3D.** `preview_pps.html` renders the HUD bar and
the drawer over a plain dark backdrop and nothing else. Typography, spacing, corner
radius, the disabled state of a button and the colour of a score are the things a
screenshot of a lit room cannot show you; the room itself is better judged in Godot.
It is a review instrument — no scene references it and it ships in no export.

**Why not a separate drawer scene.** The card already binds the input router, owns
the voice fallback and knows when a consultation is open. A second panel competing
for the same `E` press and the same corner of the screen is two owners for one
gesture, which is the class of bug that produced "Escape does nothing" twice.

**Consequences.**
- The card's node paths grow: `Column/Tabs`, `Column/PageComplaint`,
  `Column/PageHistory`, `Column/PageDispense`. `Header/Titles/Eyebrow` and
  `Reception/Call` are unchanged, so the existing tests still address them.
- Tabs and pages are hidden during reception: a Dispense button with no patient
  behind it is an invitation to dispense to nobody.
- `PlaySession` hands the drawer the catalogue and the stock via `bind_services`;
  both may be null, and the page says so rather than pretending.
- No `.tscn` and no `.import` is touched: the panel is built in code, so a pull
  cannot conflict.
