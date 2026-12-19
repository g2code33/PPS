# Pharmacy 02 — Adom Community Pharmacy

Pharmacy 02 is a separate, loadable environment built from the supplied
**Pharmacy & High Street Chemist** starter scene. It does not replace the
project's main scene or change J & J Pharmacy.

## Architecture and identity

The starter layout is approximately 20.17 m × 16.73 m, with +Y up, the glazed
storefront at +Z and the staff rooms at the rear. The public floor has three
stocked gondola rows, a till area and a dispensing counter. A furnished
consultation room sits on the west side. The rear contains staff workbenches,
storage, a cold-chain refrigerator and a secure-drug safe. A small entrance
apron and marked street crossing are added outside the shopfront.

The temporary name, tagline and accent colour live in
`resources/pharmacy_02/adom_community_pharmacy.tres`; signage reads this
resource at runtime. Pharmacy 02 logic and configuration are kept under their
own `scripts/pharmacy_02/`, `resources/pharmacy_02/` and
`scenes/pharmacy_02/` paths.

## Scene entry and hierarchy

Load `res://scenes/pharmacy_02/pharmacy_02_entry.tscn` directly. The project's
main scene is unchanged.

```text
Pharmacy02Entry (pharmacy_02_director.gd)
├── Environment (pharmacy_02_environment.tscn)
│   ├── WorldEnvironment and lightweight lights
│   ├── Art/Pharmacy02StaticArt
│   │   ├── Architecture
│   │   ├── Retail
│   │   ├── Dispensing
│   │   └── Consultation
│   └── ExteriorSite (ground, entrance apron, road and crossing)
├── Player (existing PPS player scene)
├── Pharmacy02Collision (floor, room boundaries and fixture colliders)
├── Pharmacy02 fixtures (interaction prompts only)
├── StaffAccessGate (explicit open/close interaction)
└── Pharmacy02 identity HUD
```

The supplied wall module at the marked staff opening is omitted by the asset
build so the gate is visible and traversable. Fixed collision segments leave
that opening as the only route into the rear operational zone. The gate must
be explicitly opened; there is no separate role, keycard or credential system.

## Supplied asset pack

The original attachment was converted with Blender to remove its required
`KHR_mesh_quantization` extension, which Godot 4.7.2 could not import. The
runtime copy is `assets/pharmacy_02/PPS_ENV_HIGH_STREET_CHEMIST.glb`. The source
scene contains 252 component instances across 58 distinct named families; the
kit specification describes 61 individual GLB models. The runtime conversion
batches static geometry into four department groups and omits the single wall
panel at the staff-gate opening. The family list below is from the source
scene's root-node names; counts are instances, not separate model files.

Rebuild with Blender 5.0.1 or later by passing the original downloaded GLB:

```sh
blender --background --python tools/pharmacy_02/build_runtime_asset.py -- \
  /path/to/model.glb assets/pharmacy_02/PPS_ENV_HIGH_STREET_CHEMIST.glb
```

| Department | Placed asset families |
|---|---|
| Building and finishes | ceiling-grid-module ×5; ceiling-grid-module-lit ×5; shop-floor-tile ×64; shop-floor-tile-warm ×16; shop-wall-module ×25; stock-room-wall-module ×11; shopfront-window-bay ×9; shopfront-door-bay-open; roller-shutter; fascia-sign-frame ×5; projecting-sign-bracket; floor-sign-frame ×3; window-display-plinth ×4; interior-door-bay |
| Retail and customer service | gondola-shelving-run ×5; gondola-shelving-run-aqua ×4; gondola-shelving-run-low ×5; gondola-shelving-run-picked; gondola-end-cap-display ×4; gift-and-toiletries-display ×7; seasonal-dump-bin ×3; till-counter ×2; card-payment-terminal ×2; collection-locker-bank; hand-basket ×5; hand-sanitiser-stand; queue-rail ×2; photo-booth-bay |
| Dispensing and staff operations | dispensary-bench-run ×3; dispensary-counter ×2; stock-room-shelf-run ×7; cold-chain-fridge; controlled-drugs-safe; drug-cabinet-sliding ×2; robot-dispensing-cabinet; tablet-counting-tray; prescription-basket-rack ×2; delivery-tote-stack ×5; stock-trolley ×2; wire-basket-stack; step-stool ×3 |
| Consultation and pharmacy equipment | consultation-room-panel ×3; consultation-room-front; consultation-desk; consultation-chair ×2; consultation-chair-aqua; blood-pressure-monitor-stand; weighing-scale; dispensing-balance; labelling-printer; measuring-cylinder-set; mortar-and-pestle; blister-pack-tray; pill-bottle-and-box-set ×3; bagging-station; sharps-bin ×2; pedal-waste-bin ×3; open-top-waste-bin ×3 |

The supplied pack is CC0 1.0 Universal. Source: [pack page](https://3dassets.dev/packs/pharmacy-and-high-street-chemist),
[model manifest](https://3dassets.dev/api/v1/packs/pharmacy-and-high-street-chemist).

## Walkthrough and interactions

The existing PPS player is used without changing shared player scripts. The
entry point places the player outside the open entrance. Pharmacy-specific
colliders cover the floor, boundaries, gondola rows, tills, dispensary
counters, consultation partitions, major fixtures and staff boundary. These
are simplified boxes positioned to fit the supplied artwork, not generated
mesh colliders.

The walkthrough test sends `move_forward` for 60 physics frames to confirm that
the existing controller can enter the building. It also checks retail
circulation, till approach, consultation-room access, staff-gate blocking and
passage, attempts to bypass both sides of the gate, fixture interactions, and
first-/third-person toggle and body visibility. Mouse-look and a complete
interactive session have not been tested.

Fixture interactions are intentionally descriptive only. There are no
medicine records, inventory batches, OTC/prescription classification,
dispensing or payment workflows, cold-chain telemetry, controlled-drug
records, or collection workflow. No NPC navigation or pathfinding is
implemented.

## Screenshots and performance

Godot-generated screenshots (1280 × 720) are in
[`docs/design/evidence/pharmacy_02/`](evidence/pharmacy_02/):

- `01-exterior.png` — storefront, identity and entrance approach
- `02-wide-interior.png` — retail floor and customer circulation
- `03-retail-aisles.png` — gondola displays
- `04-dispensary.png` — service/dispensing counter
- `05-consultation.png` — consultation room
- `06-third-person.png` and `07-first-person.png` — player camera modes
- `08-staff-operations.png` and `09-cold-chain.png` — staff department and
  cold-chain area

The optimized runtime GLB is 9,878,760 bytes (four meshes, 44 material
primitives). On the available Intel HD Graphics 520 (SKL GT2), Godot 4.7.2
Compatibility renderer, OpenGL 4.6 / Mesa 26.0.3, the 600-frame sample after
120 warm-up frames reported:

| Metric | Result |
|---|---:|
| Warmed repeat average / worst frame rate | 59.88 / 30.62 FPS |
| Average / peak draw calls | 57 / 57 |
| Average / peak render objects | 114 / 114 |
| Scene nodes | 145 |
| Static memory | 42,687,637 bytes |

Batching reduced the prior same-scene sample from 1,146 average draw calls and
1,223 render objects to 57 and 114, respectively; the measured average rose
from 23.85 FPS to 59.88 FPS on a warmed repeat. The first optimized sample
was slower (31.74 average, 6.87 worst), so a startup hitch remains possible;
its cause was not isolated. The sample is static; movement and interaction
costs were not isolated. The test host is not confirmed to be the target HP
EliteBook 840 G3 chassis.

## Running and testing

```sh
godot --path . res://scenes/pharmacy_02/pharmacy_02_entry.tscn
godot --headless --path . --script res://tests/pharmacy_02_walkthrough_test.gd
godot --path . res://scenes/pharmacy_02/pharmacy_02_entry.tscn -- --capture
godot --path . res://scenes/pharmacy_02/pharmacy_02_entry.tscn -- --perf
```

## Remaining limitations

- The staff gate is an explicit interaction, not a role-authorization system.
- Product packaging is supplied artwork, not a medically accurate or
  searchable catalogue.
- Collision is an approximate authored layout and still needs hands-on
  playtesting with normal movement and camera input.
- The existing shared pharmacist character uses the validated upright Y-up
  transform; its visual and locomotion remain separate from Pharmacy 02 assets.
- NPC navigation, business workflows, and physical-device validation on the
  named HP EliteBook remain unverified.
