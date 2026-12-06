# Performance Strategy

**Status:** Phase 2 · normative
**Target hardware:** HP EliteBook 840 G3 — Intel Core i7-6500U (2c/4t, 2.5–3.1 GHz),
16 GB RAM, **Intel HD 520 integrated graphics**, Ubuntu Linux.
**Target:** 1280×720, 60 fps, in the full pharmacy with a patient present.

> **No performance guarantees.** Nothing here has been measured yet: no scene exists and
> the engine could not be run in the authoring environment. These are **budgets and
> method**, to be confirmed by measurement at Milestone M1.5. Any number in
> `DEVELOPMENT_LOG.md` labelled "measured" must come from an actual run on the owner's
> machine.

---

## 1. What the hardware actually means

The HD 520 is the binding constraint, and the reason is specific rather than general:

| Property | Reality | Consequence |
| --- | --- | --- |
| Fill rate | Shared memory bandwidth with the CPU; ~2× slower than a low-end discrete GPU | **Overdraw is the enemy.** Full-screen effects and big transparent surfaces cost disproportionately |
| Shader throughput | Weak | Keep materials on the built-in shader; avoid custom fragment shaders |
| Vertex processing | Adequate | Geometry budget is *generous* compared to fill budget |
| Draw call submission | CPU-bound, and the i7-6500U is a 2-core/15 W part | **Draw calls matter more than triangles.** Merge and instance |
| Shadow maps | Expensive per pass | One shadow caster, small resolution |
| VRAM | Shared, no dedicated allocation | Texture size discipline is about bandwidth as much as memory |

**The practical inversion:** on this machine you can afford geometry you cannot afford
*draw calls* or *overdraw*. Merge meshes, atlas materials, instance props, and avoid big
translucent surfaces.

## 2. Godot project settings — current and justified

Values already in `project.godot`. Do not change these without an ADR.

| Setting | Value | Why |
| --- | --- | --- |
| `rendering/renderer/rendering_method` | `gl_compatibility` | HD 520 has no reliable Vulkan path; Compatibility targets OpenGL 3.3 |
| `...rendering_method.mobile` | `gl_compatibility` | Same reason on Android |
| `anti_aliasing/quality/msaa_3d` | `0` (off) | MSAA is a large fill-rate cost at 720p on this GPU |
| `anti_aliasing/quality/screen_space_aa` | `0` (off) | FXAA costs a full-screen pass; text legibility gains are marginal vs. cost |
| `lights_and_shadows/directional_shadow/size` | `2048` | One caster only; 4096 would be a waste |
| `textures/vram_compression/import_etc2_astc` | `true` | Needed for Android later; harmless on desktop |
| `window/stretch/mode` | `canvas_items` | UI scales without re-rendering 3D at odd resolutions |
| `window/size` | 1280×720 | Native-ish panel resolution; 720p keeps fill rate low |

### Recommended additions when 3D scenes exist (not yet applied)

| Setting | Recommended | Why |
| --- | --- | --- |
| `rendering/limits/opengl/max_lights_per_object` | `4` | Compatibility default is 8; 4 forces discipline and is plenty for this room |
| `rendering/lights_and_shadows/positional_shadow/atlas_size` | `2048` | Only if any omni/spot ever casts a shadow |
| `rendering/textures/default_filters/anisotropic_filtering_level` | `2×` | Floor tiles at grazing angles; 16× is invisible at 720p and costs bandwidth |
| `rendering/anti_aliasing/quality/use_debanding` | `false` | A full-screen dither pass for a benefit nobody will see on 8-bit output |
| `physics/3d/default_sleep_time` | `≥ 1.0` | Idle props should stop ticking |
| `rendering/environment/defaults/*` | fog disabled | Fog is a per-pixel cost with no benefit in a 10 m room |

## 3. Geometry budget

| Class | Budget | Ceiling |
| --- | --- | --- |
| Whole room, widest view | 150k tris visible | 200k |
| Standard furniture | 1.5k–6k | 8k |
| Hero furniture | 6k–10k | 12k |
| Product packaging (each) | 100–400 | 800 |
| Prop | 150–1.5k | 3k |
| Character (hero) | 15k–20k | 25k |

**Instanced products are the density engine.** 40 cartons at 200 tris = 8k tris for a
full shelf. The same shelf modelled with unique meshes would be 40 draw calls and 4×
the memory.

## 4. Draw call strategy

Target: **≤ 40 draw calls in the widest view.**

| Technique | Application |
| --- | --- |
| **Material atlas** | One material per shelf family; product artwork shares a 1024² atlas |
| **MultiMesh** | Identical cartons/bottles on a shelf — one draw call for all instances |
| **Merge static meshes** | Wall segments and skirting merged per wall, not per segment |
| **Occlusion culling** | Enable once the room exists; the counter hides the back of the shop |
| **Avoid overdraw** | No full-screen transparent panels; glazing only where it is seen |
| **Reuse materials** | Every duplicate material instance is a state change |

## 5. Lighting strategy (also a visual decision — see Visual Bible §6)

Compatibility renders shadow-casting lights in **multiple passes**, so shadow-casting
lights are dramatically more expensive than shadowless ones.

| Light | Count | Shadows | Energy | Notes |
| --- | --- | --- | --- | --- |
| Directional (daylight through entrance) | 1 | ✅ **only caster** | Warm 5500 K | Shadow map 2048 |
| Ceiling omni panels | 3–5 | ❌ | Low | The workhorse fill |
| Consultation spot | 1 | ❌ | Warm, low | |
| Clinical spot | 1 | ❌ | Cool 6000 K | |
| Fridge interior | emissive | — | ~1.0 | Only true emissive besides screens |

**Total real-time lights: ≤ 8**, of which **one** casts shadows. If frame time is
over budget, remove shadow casting first, then omnis, then props — never the shadow
quality of the single sun in isolation.

**Baked lighting** is the intended lever at Stage H, but note: Godot's lightmapper is
significantly restricted under GL Compatibility, and lightmap UV2 work is expensive in
art time. Treat baking as an *optimisation to evaluate*, not a plan that can be assumed.

## 6. Texture and material strategy

| Rule | Value |
| --- | --- |
| Max texture | 1024² (hard) |
| Typical | 512² |
| Clutter | 256² |
| Format | WebP q85; PNG only for alpha |
| Channels | ORM packed into one RGB texture |
| Materials per object | 1 |
| Normal maps | Only where they earn it (tile grout, laminate) |

Texture **bandwidth** is the real cost, not capacity. A 1024² texture on a shelf bracket
consumes bandwidth for no visible benefit.

## 7. Collision complexity

| Rule | Detail |
| --- | --- |
| Never trimesh-generate furniture collision | Author box/convex proxies |
| Capsule for characters | Never the mesh |
| Layer discipline | Static geometry on `World`; interactables on `Interactable` |
| Sleep idle bodies | No RigidBody ticking in a room of static props |
| Raycast budget | Interaction raycast is one query per frame, on 2 layers only |

## 8. Visibility and LOD

| Technique | When |
| --- | --- |
| Occlusion culling | Enable with the shell; verify it does not pop |
| LOD (3 levels) | Meshes above 5k tris: 100% / 50% / 20% |
| Visibility ranges | Props behind the counter can drop out beyond 4 m |
| Instance culling | Products: MultiMesh handles it; do not give each one a script |
| Shadow-only meshes | For architecture that never needs to be seen up close |

## 9. Script and memory discipline

- No `_process` on props. Static objects do nothing per frame.
- Interaction is event-driven: a raycast on demand, not a poll per object.
- Product instances share one `Resource` data record; never duplicate medicine data per
  box on a shelf.
- Target peak RSS ≤ 1.5 GB; the machine has 16 GB but shares it with the GPU.

## 10. Measurement method (mandatory)

Never report a frame rate that was not measured. Procedure per milestone:

1. Run the build on the owner's EliteBook, **not** a more powerful machine.
2. Open Godot's **Debugger → Monitors**: `FPS`, `Process`/`Physics` time, `Objects`,
   `Draw Calls`, `Primitives in Frame`, `Video RAM`.
3. Stand at three fixed viewpoints: entrance looking in, at the dispensing counter,
   in the consultation area.
4. Record the *worst* of the three, not the average.
5. Note whether the laptop is on battery or mains, and its thermal state (this CPU
   throttles under sustained load — a 15 W dual-core will downclock in a warm room).
6. Append the numbers to `DEVELOPMENT_LOG.md` with the date and scene.

**Acceptance:** ≥ 60 fps at all three viewpoints, with a patient character present and
an interaction HUD active. If that is missed, the budget above gets revised downward —
the game does not ship at 40 fps on the owner's machine and pretend otherwise.

## 11. Performance risks

| Risk | Likelihood | Mitigation |
| --- | --- | --- |
| Draw calls exceed budget from unique product meshes | High if discipline slips | MultiMesh + atlases from the first shelf |
| Shadow-casting lights creep upward for "nicer" lighting | High | Hard rule: one caster; review each light |
| Textures creep past 1024² | Medium | Automated validator rejects them |
| Thermal throttling on the 15 W CPU | Medium | Measure plugged in and sustained; design for the throttled case |
| GL Compatibility lacking a feature the design assumed | Medium | Verify per-feature before designing around it |
| Baking turns out impractical under Compatibility | Medium | Plan A is multi-light unbaked; baking is an optimisation, not a dependency |
