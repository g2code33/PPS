# Networking & Online Systems

**Status:** Milestone 1 scaffold · implemented, statically verified, **never
executed in the engine** (no Godot binary exists in the authoring environment)
**Transport:** ENetMultiplayerPeer (LAN), HTTPRequest (backend sync) — both
CPU-only, zero added GPU cost
**Offline-first:** enforced by default configuration, see §2

This document is the contract for everything under `scripts/network/`, the two
UI hooks, and `tests/network_test.gd`. It says what exists, what was verified
by which means, and what is deliberately not built yet.

---

## 1. What exists (Milestone 1)

| Piece | Path | Role |
| --- | --- | --- |
| Network config | `data/network_config.json` | Endpoints, LAN port, timeouts. **No secrets, ever.** Backend ships `enabled: false` |
| OnlineManager (autoload) | `scripts/network/online_manager.gd` | Connectivity state, one HTTPRequest with strict timeout, durable offline sync queue, challenge fetch |
| Clinical online services | `scripts/network/clinical_online_service.gd` | Result serialization, deterministic daily challenge seed, leaderboard request/response schemas |
| LAN co-op session | `scripts/network/coop_session_manager.gd` | 2-player ENet session, host-authoritative event RPCs |
| Status badge | `scripts/ui/network_status_badge.gd` + scene | OFFLINE / ONLINE_READY / LAN_HOST / LAN_CLIENT dot; instanced in main menu and pause menu |
| LAN Co-op test panel | `scripts/ui/lan_coop_panel.gd` + scene | Host / Join Localhost / Disconnect; opened from the pause menu's "LAN co-op (test)" row |
| Tests | `tests/network_test.gd` (+ additions to `tests/ui_test.gd`) | See §7 |

Not built yet, on purpose: player movement replication, split-screen or
shared-camera local multiplayer, matchmaking, accounts, leaderboards backed by
a real database, host migration, Arena scoring. Each is a later milestone with
its own design review.

## 2. Offline-first architecture (the guarantee)

```
 single-player / menus
        │  (no code path touches the network unless a player asks)
        ▼
 OnlineManager (autoload, state machine)
   OFFLINE ──probe success──► ONLINE_READY ──LAN host──► LAN_HOST
      ▲                            │                       │
      └──────── probe fail ◄──────┘        LAN client ──► LAN_CLIENT
        │
        ├── enqueue_sync()  ──►  user://pending_sync_queue.json  (always local)
        └── flush_queue()   ──►  POST /api/v1/results   (only when ONLINE_READY
                                                         and backend enabled)
```

Rules enforced in code, not by convention:

1. **`_ready()` makes zero network calls.** Booting PPS with the shipped
   config performs no DNS, no sockets, nothing.
2. **`backend.enabled = false` (the default) is a hard gate.** `flush_queue()`
   and `probe_connectivity()` return `false` without touching the HTTPRequest;
   state promotion to `ONLINE_READY` also requires the backend to be enabled,
   so a stray or synthetic reply can never move the state machine.
3. **Failures keep data.** A timeout, a connection error, or a 2xx with an
   unparseable body all emit `sync_failed` and *keep* the queued entry.
   Dropping a student's result to a flaky network would be a data-loss bug.
4. **Every network wait is bounded.** One `HTTPRequest` node, `timeout` from
   config (default **5.0 s**). No gameplay code ever awaits a response.

### 2.1 `user://pending_sync_queue.json` schema

```json
{
  "schema_version": 1,
  "entries": [
    {
      "id": "sync_1766253000000_001",
      "type": "scenario_result",
      "queued_at": "2026-12-20T10:30:00Z",
      "attempts": 0,
      "payload": { "schema_version": 1, "entry_type": "scenario_result",
                   "attempt": { "...progress-schema fields...": "..." },
                   "client": { "game_version": "0.1.0-dev" } }
    }
  ]
}
```

- Envelopes are appended while offline; each successful POST removes the
  oldest entry; each failure increments `attempts`.
- Payload fields are a strict subset of `data/learning/schema/progress.schema.json`
  — pseudonymous ids, scores, competency numbers only. `serialize_result()`
  **drops any attempt key the progress schema would not approve**, so the
  privacy gate and the wire format cannot drift apart.
- The backend must deduplicate on `id` (retries can double-submit).

### 2.2 Connectivity signals (OnlineManager)

| Signal | Payload | Meaning |
| --- | --- | --- |
| `connection_state_changed` | `previous, current: String` | `OFFLINE` / `ONLINE_READY` / `LAN_HOST` / `LAN_CLIENT` |
| `sync_completed` | `entry_type, entry_id` | Queue entry accepted and removed |
| `sync_failed` | `entry_type, entry_id, reason` | `transport_<code>` / `http_<code>` / `malformed_response` / `request_not_started_<code>`; entry kept |
| `challenge_fetched` | `payload: Dictionary` | Server payload (`source: "server"`) or deterministic fallback (`source: "local_fallback"`) |
| `queue_changed` | `pending: int` | Queue grew or shrank (UI counters) |

## 3. Daily / weekly clinical challenge seed

`ClinicalOnlineService.daily_seed_for(date)` is **FNV-1a 32-bit over the UTF-8
bytes of the UTC date**, rendered as 8 hex chars (`ppd_<hash>`), with the
modifier chosen from a closed vocabulary by a second hash of the same date.

- Pure integer arithmetic on a 32-bit mask → identical on Windows, Ubuntu,
  Android, iOS. That identity is the feature: every student that day replays
  the identical patient case, online or offline.
- Golden values are pinned in `tests/network_test.gd`
  (`2026-12-20 → ppd_4824318e / resource_limited`); an accidental algorithm
  change fails the test instead of silently splitting cohorts.
- The server may override the payload; the client always can fall back.

## 4. LAN co-op: the ENet RPC contract

- **Session:** `ENetMultiplayerPeer`, default port `7777` (from
  `data/network_config.json` → `lan.port`), **2 players total**
  (Pharmacist Host + Intern/Dispenser Client). ENet's `create_server`
  `max_clients` counts *connecting clients*, so it is set to `MAX_PLAYERS - 1 = 1`.
- **Roles:** the host validates everything; clients send requests; only the
  node authority (peer 1 = host) may broadcast apply-state.
- **Same tree path on both peers.** RPCs address
  `…/PauseMenu/LanCoopPanel/CoopSession`, so both players must be in the
  pharmacy play scene. Scaffold limitation, documented, not accidental.

### 4.1 Public event RPCs — `@rpc("any_peer", "call_local", "reliable")`

| RPC | Payload | Host-side validation |
| --- | --- | --- |
| `request_patient_triage(patient_id, peer_id)` | id + claiming peer | id charset `[A-Za-z0-9_-]{1,64}`; `peer_id` must match the actual sender (spoof → `session_error("peer_id_spoof_triage")`, dropped) |
| `sync_prescription_dispensed(patient_id, item_id, is_correct)` | ids + verdict | both ids validated; **`is_correct` is trusted-shape-only in M1** — recomputing it from the host's dispensing state is a later milestone (§8) |
| `sync_shift_summary(score_data)` | dict | serialised size ≤ 4096 bytes; `score` present and 0–100 |

Call pattern: always `rpc_name.rpc(...)` — `call_local` makes it execute on
the host too, and clients ignore requests they receive (`is_server()` guard).

### 4.2 Internal apply RPCs — `@rpc("authority", "reliable")`

`_apply_patient_triage`, `_apply_prescription_dispensed`, `_apply_shift_summary`
— sent by the host after validation, stamped with the *sender's* id (never a
client-claimed one), executed only on clients. This is why a cheating client
cannot impersonate a peer: its request reaches the host, and the host decides
what the rest of the session is told.

### 4.3 Lifecycle

`host_game()` / `join_game()` / `close_session()` (idempotent — a double
Disconnect cannot leak the bound port; `_exit_tree` also closes defensively so
a session never outlives its play scene). Signals: `session_state_changed`,
`session_error`, `peer_joined`, `peer_left`, and the three authoritative
clinical events (`triage_applied`, `prescription_dispensed`,
`shift_summary_accepted`).

## 5. Connecting a real backend later (PocketBase, Supabase, anything)

1. Deploy your service; expose three routes matching
   `data/network_config.json` → `backend.endpoints`:
   - `POST /api/v1/results` — body is the queue envelope; respond `2xx` with
     any (optionally JSON) body; dedupe on `entry.id`.
   - `GET /api/v1/challenge/daily` — respond
     `{"schema_version":1,"seed":"ppd_…","modifier":"…"}`.
   - `GET /api/v1/leaderboard` — respond `{"entries":[{"rank":1,
     "student_id":"stu_…","score":92.5,…}]}`; clients validate every entry
     (`parse_leaderboard_response`).
2. Set `backend.enabled = true` and `backend.base_url` in
   `data/network_config.json` **in your deployment** — the file in this
   repository must stay at `enabled: false` so a shipped build is offline by
   default.
3. Authentication: `auth.mode` is currently `"none"` and no token handling
   exists. When a backend needs auth, the token is supplied by the deployer at
   runtime (environment/config outside git). **Never commit credentials** —
   the config file explicitly forbids them.
4. Export trap (already recorded in `data/README.md`): `*.json` must be added
   to the export's non-resource file filter or a packaged build ships without
   this config; `OnlineManager._load_config()` falls back to built-in offline
   defaults when the file is missing, so the failure mode is "still offline",
   never "crash".

## 6. Platform matrix (honest version)

| Platform | LAN (ENet) | Backend (HTTPRequest) | Notes |
| --- | --- | --- | --- |
| Windows / Ubuntu | expected to work | expected to work | Primary target; **not yet executed anywhere** |
| Android | expected to work | expected to work | `permissions/internet=true` set in `export_presets.cfg` (granting costs nothing offline) |
| iOS | blocked on local-network privacy | expected to work | iOS 14+ needs `NSLocalNetworkUsageDescription` in Info.plist for LAN; not configurable from this preset yet |
| Web / PWA | **will not work** | needs CORS | ENet is UDP; Web builds need WebSocket/WebRTC transports behind the same session manager interface — future milestone |

No row above is a claim of tested behaviour. They are engineering
expectations with known blockers named.

## 7. Verification status (read this before trusting anything)

| Check | Result | What it proves |
| --- | --- | --- |
| `python3 tools/ui/validate_ui.py` | 25 scenes, **2 errors — both pre-existing** (`character_select.tscn` buttons, present at the base commit; 0 new) | scene wiring, connection targets, 44 px floors |
| `python3 tools/player/check_gdscript_refs.py` | **PASS (0 errors)** | node paths, method existence, signal arity |
| `gdlint` (gdtoolkit 4.8.0) over all `.gd` | **76 problems with changes = 76 at baseline** (0 new; my files clean) | style, class-definition order, return budgets |
| `gdparse` on every new/changed `.gd` | **clean** | syntax parses under a real GDScript parser |
| Python validators/tests (`clinical 372`, `dispensing 192`, `learning 163`, `dialogue 170`, rig, interaction, assets) | **all PASS** | zero regressions outside networking |
| `tests/network_test.gd` | **written, never executed** — no Godot binary obtainable (release-asset CDN unreachable from this environment) | must be run on a machine with Godot 4.7.2: `godot --headless --path . --script res://tests/network_test.gd` |
| `tests/ui_test.gd` (with new contract checks) | **written, never executed** (same reason) | same |
| Two real machines over a real LAN | **not attempted** | the only thing that proves online/LAN play; do not claim it before it happens |

Honest labels for the whole milestone: **implemented; statically verified;
never executed; not production-ready.**

## 8. Known limitations / next steps

1. **Run the tests in-engine** (owner's machine, Godot 4.7.2): `network_test`,
   `ui_test`, `player_test_room` — this is the first gate.
2. **`sync_prescription_dispensed` trusts `is_correct` shape-wise.** The host
   must recompute correctness from its own dispensing rules state; until then a
   dishonest client can lie about its own verdict (the host records the sender,
   and leaderboard/XP ingestion must not trust this field).
3. **No movement/position sync yet** — discrete clinical events only. Player
   transform replication (with interpolation) is its own milestone; the
   `MultiplayerSynchronizer` pattern belongs there, not in this scaffold.
4. **No host migration** — if the host leaves, the session ends (client tears
   down on `server_disconnected`). Acceptable for 2-player LAN; revisit for
   larger sessions.
5. **Reconnection after brief network loss** is not implemented: ENet drops
   are final in this scaffold. Queue-level retries exist only for backend sync.
6. **Cross-platform transport abstraction** (WebSocket/WebRTC for Web) is
   intentionally deferred; the seam to build it on is the session manager, not
   the UI.
7. **Pre-existing `validate_ui` failure** in `character_select.tscn`
   (Confirm/Back buttons lack `custom_minimum_size`) belongs to the UI owner.
