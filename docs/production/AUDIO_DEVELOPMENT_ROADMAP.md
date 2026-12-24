# PPS Audio Development Roadmap — THE PRACTICE

**Audit date:** 2026-12-20
**Scope:** repository-only audit; no gameplay or UI ownership changes made.
**Status:** Stage 1 audit complete. Runtime listening/device validation remains outstanding.

## Executive assessment

PPS already has a meaningful audio foundation: a scene-owned `AudioKit`, persistent master/ambience/SFX settings, original synthesized effects, a footstep tracker, a menu `MusicDirector`, and a queued OS text-to-speech service. This is not a greenfield system. The present implementation should be extended rather than replaced.

The largest release risk is music provenance: `assets/audio/AUDIO_REGISTER.json` and the music README identify three supplied commercial recordings and explicitly state that no redistribution licence is recorded. They must not ship in a public build until rights are cleared or the tracks are replaced with cleared music. The generated fallback is available, but is currently only selected when the supplied-track directory is empty.

## Audit findings

### Existing and verified from source

- Godot project autoloads `Music` (`scripts/audio/music_director.gd`) and `Speech` (`scripts/audio/speech.gd`). `AudioKit` is intentionally scene-owned, and creates `Ambience` and `SFX` buses at runtime.
- `AudioKit` provides one-shots, configurable ambience beds, footsteps, and persistent `Master`, `Ambience`, `SFX`, and mute settings in `user://pps_ui_settings.cfg`.
- `MusicDirector` scans music directories deterministically, transitions between menu and non-menu scenes, and has a generated fallback.
- `Speech` now offers generated warm cadence (default), optional OS TTS, and text-only modes. Cadence voices use six original 75 ms formant-like syllables, deterministic patient identity/gender pitch offsets, and punctuation timing; TTS remains platform-dependent and follows Master/mute directly. Neither mode is a Twi language/voice corpus; cadence is prosody, not spoken clinical words.
- Original synthesized effects have a machine-readable register at `assets/audio/AUDIO_REGISTER.json`. Asset provenance is therefore partly documented, not inferred.
- `scenes/gameplay/pharmacy_play.tscn` includes AudioKit but sets `ambience_key = ""`; the current production pharmacy does not opt into a continuous ambience bed.
- Several effects and ambience assets exist, but existence in the sound table is not evidence that a gameplay action calls them. Event coverage must be audited against each real gameplay interaction before declaring those effects integrated.

### Gaps / risks

1. **Distribution rights:** three menu recordings have no redistribution licence recorded. Public release is blocked until cleared or replaced. Do not treat attribution/copyright metadata as permission.
2. **Audio controls:** the existing mixer exposes Master, Ambience, SFX and mute; there are no independently routed Music and Dialogue buses/sliders. OS TTS bypasses all Godot buses, so currently only Master/mute reliably controls it.
3. **Dialogue portability:** OS TTS does not guarantee a voice, a Twi voice, consistent speaker identity or consistent delivery across Windows/Linux/Android/iOS. Recorded lines are not currently supported by this service.
4. **Gameplay coverage:** numerous SFX are registered, but event-to-sound hookups and NPC ambience are incomplete or not evidenced in this repository audit. Avoid random playback; add explicit stable event contracts with gameplay owners.
5. **Spatial audio:** AudioKit's documented role is scene ambience and one-shots; UI/object playback is not a complete location-aware soundscape. No claim of pharmacy-wide 3D spatialization is made.
6. **Human listening and device checks:** repository docs state that manual audio audition remains outstanding. No audio quality, loudness, loop seam, transition, mobile-device or physical-output claim is verified here.
7. **Documentation drift:** older UI/audio reports describe no shipped music / no patient audio, while the current register describes supplied music and `Speech` supports OS TTS. Update historical reports only when their original status/date is clear; use this roadmap as the current audit snapshot.

## Staged roadmap

| Stage | Scope | Exit evidence | Status |
|---|---|---|---|
| 1. Repository audit | Existing scripts, buses, assets, scene hookups, provenance and constraints | This document + source inspection | **Complete (static)** |
| 2. Architecture and contracts | Bus routing; event IDs/payload conventions; asset schema; ownership boundaries | Reviewed interface note agreed with gameplay/UI agents | Pending |
| 3. Core infrastructure | Add Dialogue/Music bus routing and category controls compatibly; robust config migration; reusable playback limits/lifecycle | Automated mixer/config tests and Godot import/parse validation | Pending |
| 4. Pharmacy soundscape | Deliberate, opt-in room beds and location layers per pharmacy; acoustically appropriate transitions | Scene-by-scene audit and human loop/listening review | Pending — no blanket ambience enablement |
| 5. Gameplay effects | Hook registered effects only to corresponding actions (door, printer, equipment, package handling, etc.) | Event coverage matrix + gameplay smoke tests | Pending |
| 6. Music | Resolve rights; menu-only policy; transition and level checks; cleared fallback | Written licence records or replacement plus tests/listening | **Release blocker for supplied tracks** |
| 7. Voices | Preserve subtitles; evaluate recorded/OS-provider abstraction, language metadata and interruption; no invented clinical lines | Approved dialogue data, English/Twi resource contract and platform tests | Pending |
| 8. Spatial/dynamic | Position-aware playback, concurrency/priority, room transitions, future-compatible local interface | Runtime tests in multiple pharmacy layouts | Pending |
| 9. Optimization and polish | Voice limits, loading policy, offline behavior and platform-specific profiling | Measured desktop/mobile results and regression suite | Pending |

## Integration boundaries

- Gameplay & Player Experience owns action/NPC event sources. Audio should subscribe through stable event IDs and must not invent parallel gameplay state.
- UI/HUD owns visual controls. Audio exposes functional category setters/getters and persistence contracts only.
- Pharmacy environment owners provide room/layout metadata and placement anchors; audio must not assume a shared floorplan.
- Networking owns online/voice-chat synchronization. Current audio remains local and offline-capable.
- Career/progression provides mission/achievement event sources; audio supplies optional cues after contracts are agreed.
- Clinical dialogue remains sourced from approved scenario data. Audio must not author medical dialogue or advice.

## Recommended next milestone

Before broad feature work, close the music distribution risk and write the audio event/bus contract against the current code. Then implement a backwards-compatible audio settings migration/routing change only after coordinating the UI settings API. Keep ambient playback opt-in until each pharmacy has been reviewed; the current pharmacy intentionally has an empty `ambience_key`.

## Verification ledger

- **Implemented (source present):** AudioKit, SFX/ambience buses, persistent master/ambience/SFX/mute settings, one-shot assets, footstep tracker, menu music director/fallback, OS TTS queue.
- **Static validation in this audit:** repository and key source/resource inspection only.
- **Automated tests passed in this turn:** none run.
- **Runtime tested in this turn:** no.
- **Not verified:** audible output, actual scene sound coverage, spatial behavior, loop seams, loudness, all target platforms, licensing clearance.
