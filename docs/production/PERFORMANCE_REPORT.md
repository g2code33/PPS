# Performance report — PROMPT 18 audit

**Bottom line: no frame time, memory figure, or CPU measurement exists for this project,
and none will until someone runs Godot on the target machine. This report records the
static evidence that exists, the configuration in place, and exactly what must be
measured. It claims no target is met.**

## 1. Target vs measurement environment

| | Development target (per project brief) | This audit environment |
| --- | --- | --- |
| CPU | Intel Core i7-6500U (2C/4T, 2.5–3.1 GHz) | Intel Xeon 2.60 GHz, 2 cores |
| RAM | 16 GB | 3.9 GB |
| GPU | Intel HD 520 (Gen 9, integrated) | none visible to measurement; software path only |
| OS | Ubuntu Linux | Linux x86_64 |
| Engine | Godot 4.7.2-stable, GL Compatibility | Godot 4.7.2-stable — **unavailable here** (release asset host unreachable; see QA report §0) |

No number from this environment can be reported for the target. Doing so would be
fabrication.

## 2. Static evidence (from validated GLBs and project settings)

| Item | Evidence | Source |
| --- | --- | --- |
| Renderer | `gl_compatibility` forced for desktop and mobile in `project.godot` | project config (ADR-002) |
| Viewport | 1280×720, stretch `canvas_items` / `expand` | project config |
| MSAA | off (`msaa_3d=0`) | project config |
| Screen-space AA | off | project config |
| Directional shadow | 2048 px | project config (one shadow caster in the environment plan) |
| Visible triangles / room view | ~65 800 (≈44 % of the 150 k budget) | P9 environment build record |
| Draw calls / eye-level view | 83–109 (plan's aspiration was ≤40; gates not enforced in-engine) | P9 environment build record |
| Materials (environment) | 24 | P9 record |
| Environment GLB payload | ~4.3 MB across four GLBs | P9 record |
| Texture ceiling | ≤1024² hero / ≤512² props, enforced by `tools/validate_assets.py` (0 errors, 220 warnings — warnings are reported, not waived) | P12 record |
| Collision | 42 static boxes (architecture 16, furniture 24, boundary 2) | P9 generator output |
| UI | One panel at a time; ≤44 KB SVG icons; 26 WAVs total ≈ 2 MB | P17 record |
| Autoloads | 2 (`Music`, `GraphicsQuality`) | project config (ADR-004, ADR-014) |

## 3. What this configuration implies for HD 520 — and what it does not prove

GL Compatibility + no MSAA + no screen-space effects + a single 2 048 px directional
shadow is the correct preset for Gen 9 integrated graphics *on paper*. It does not prove
60 fps. Draw calls are above the aspirational gate in every eye-level view measured on
paper; whether the 83–109 range holds on hardware, and what the frame time is, is unknown.

## 4. Required measurements (none performed)

On the target machine, in Godot 4.7.2-stable, with the project imported:

1. Frame time in `pharmacy_play.tscn` (menu → counter view), median and p95, 1280×720.
2. `RenderingServer` info: draw calls, object counts, texture VRAM (visual monitor or
   `--print-fps`). Output belongs in `DEVELOPMENT_LOG.md`, not in this file.
3. Peak RSS of the running process (`pmap`/`smem`) at splash, in the pharmacy, and during
   dispensing.
4. Scene load time to first frame (headless import run + wall clock).
5. Audio underruns/clicks in the ambience loop (it is re-armed on `finished`; gap
   behaviour on HD-class audio buffers is untested).
6. CPU at idle in menu vs in room (expect the room to be physics/render bound).

Apply optimisations only where a measurement demonstrates benefit, and re-measure.
Candidate levers, in order of expected payoff (do not apply blindly): merge/bake
materials; reduce OmniLight3D count (7 in scene); halve shadow map to 1024 if frame
time fails; impostor/cull props beyond 6 m; texture downscale to 512².

## 5. Performance budget status

| Budget (TECHNICAL_ARCHITECTURE §7) | Status |
| --- | --- |
| GL Compatibility mandated | configuration in place; not observed running |
| ≤150k visible triangles | static GLB analysis says ~66k; not measured in-engine |
| ≤40 draw calls/view | **likely exceeded** by static count (83–109); not enforced at runtime |
| 1 shadow caster | configuration in place |
| 60 fps @720p on HD 520 | **unknown — never measured; not claimed** |
| Texture ceilings | pipeline-enforced; PASS |
| 1024²/512²/256² | pipeline-enforced; PASS |

No performance target is met or claimed by this report. The roadmap's M7.2
("Performance sign-off") remains open.
