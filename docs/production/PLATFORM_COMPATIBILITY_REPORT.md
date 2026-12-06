# Platform compatibility report — PROMPT 18 audit

**No build for any platform has ever been produced, attempted or tested.** An
`export_presets.cfg` was authored (configuration only) and is itself unvalidated — it has
never been opened by Godot. Export templates are unreachable from this environment
(the ~1 GB templates archive shares the blocked release-asset host). Every row below is
labelled by what actually happened, not by what is intended.

## Summary matrix

| Platform | Preset authored | Templates obtainable here | Build produced | Run tested | Touch/pen readiness | Notes |
| --- | --- | --- | --- | --- | --- | --- |
| Windows Desktop (x86_64) | Yes — `export_presets.cfg` [preset.0] | **No** (blocked host) | **No** | **No** | n/a (mouse/keyboard) | Preset = starting point; architecture x86_64; console wrapper present, unsigned |
| Linux (x86_64) | Yes — [preset.1] | **No** (blocked host) | **No** | **No** | n/a | Primary development platform; preset sets embed_pck |
| Android (arm64/arm32) | Yes — [preset.2] | **No** (blocked host) | **No** | **No** | **Partially prepared** | 44 px targets, `emulate_mouse_from_touch=true`, landscape orientation declared, `min_sdk 24`; **zero device/emulator testing** |
| iOS | Yes — [preset.3] | **No** (blocked host) | **No** | **No** | **Partially prepared** | Requires macOS + Xcode + Apple Developer signing identity; **none of these exists here; no iOS build is claimed, implied or coming from this environment** |

## Windows — prepared configuration, nothing more

- Preset targets `build/windows/PPS-The-Practice.exe`, x86_64, BPTC/S3TC texture
  formats, unsigned (`codesign/enable=false`).
- Godot Windows exports bundle the PCK; icon comes from `res://icon.svg` (Windows builds
  prefer `.ico`; SVG icon support in exports varies — verify in editor and provide an
  `.ico` if the editor rejects it).
- Not verified: DLL/runtime dependencies (engine bundles them), SmartScreen behaviour
  of unsigned binaries, `user://` landing in `%APPDATA%/Godot/app_userdata/<project>`
  (correct on Windows, unverified here), HiDPI scaling of the 1280×720 default.

## Linux — the best-placed target, still unproven

- Preset targets `build/linux/PPS-The-Practice.x86_64`, x86_64, `embed_pck=true`,
  BPTC/S3TC.
- GL Compatibility needs OpenGL 3.3-class drivers; Ubuntu with Mesa on Intel Gen 9 meets
  this on paper. Untested.
- Not verified: which library set the exported binary links (X11/Wayland via SDL; Godot
  4 ships its own), Steam Deck/Proton behaviour, `.desktop` file, desktop icon
  resolution, `exec` bit on artifact (editor sets it on export; confirm after build).

## Android — configuration only; readiness unproven

Done in P17/project.godot: `emulate_mouse_from_touch`, landscape handheld orientation
key present (`window/handheld/orientation=0` — semantic of the raw value unverified),
44 px touch targets (machine-checked), scale factor support, no hover-dependent paths.
Missing: touch-gesture field testing, on-screen keyboard vs free-text LineEdit, safe-area
handling on notches (designs carry 24 px margins but no device was ever shown one),
performance on tile-based mobile GPUs (GL Compatibility path unverified there), APK
signing key (owner must generate and hold it — never the repository), Play Store policy
review (educational content is unobjectionable, but nothing has been submitted).

## iOS — configuration stub only

Preset exists so the platform appears in the editor. Building requires: macOS, Xcode,
an Apple Developer Program membership, a provisioning profile, App ID, signing identity,
and a review cycle. **None of these is available in this environment. No iOS binary,
archive or TestFlight build has ever existed.** Any statement to the contrary is false.
Apple Silicon vs Intel semantics, iOS GPU (Metal via MoltenVK? No — Godot iOS uses its
native renderer path; GL Compatibility on iOS runs through GLES3-on-Metal translation) —
all untested and unverifiable here.

## Verification blocker (all platforms)

```
gitHub release asset download attempt:
  curl -sL -o godot.zip https://github.com/godotengine/godot/releases/download/
      4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip
  → HTTP 302 to objects.githubusercontent.com (expected; unsigned host blocked)
  → TLS reset on connect (curl exit 35)
```

The only reachable GitHub hosts are `github.com`, `codeload.github.com`, `api.github.com`.
Export templates share the same blocked host. **The build step must be run by the project
owner on an unrestricted machine with the 4.7.2-stable editor and templates installed.**

## What "done" looks like per platform (owner-side)

1. Install Godot 4.7.2-stable editor + templates from the official download page.
2. Open project; resolve every editor validation message (imports, presets).
3. `Project → Export` each preset; builds land in `build/` (git-ignored).
4. Run each build; record launch success, first-frame, and a 5-minute smoke session in
   `DEVELOPMENT_LOG.md`.
5. Android: generate the owner-held keystore; sign; install on one physical device;
   smoke test; only then may anyone claim Android runs.
6. iOS: only on Apple hardware with signing; claim accordingly or not at all.
