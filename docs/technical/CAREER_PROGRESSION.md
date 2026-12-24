# Career progression contract (initial implementation)

## Audit snapshot (2026-12-19)

- **Working:** Godot 4.7.x project; menu flow distinguishes Career and LOCUM; learning scenarios, guided/independent modes, assessment rubric and competency result vocabulary already exist. Existing assessment gate applies the clinical safety cap. Career slot creation and progress UI exist.
- **Incomplete:** LOCUM is deliberately disabled in the new-game selector. The scenario selector launches learning encounters without career-mission linkage. Learning assessment persistence tracks attempts but is not a career profile. Pharmacy-specific scenes/identity resources exist, but no career unlock authority was found.
- **Missing:** Persistent stable pharmacy access policy, mission state/prerequisite/reward service, career stage record and a mission-to-assessment contract.
- **Corrections needed:** Do not infer progression from successful scene entry, play time, or mission clicks. Do not assume pharmacy scene names are identifiers. The current UI's disabled LOCUM avoids bypass but does not provide access after unlocking.
- **Sequence:** establish data IDs and fail-closed save/profile authority (this increment); bind genuine assessment results to missions; integrate pharmacy selection/access gates and LOCUM UI; then add validated achievements/rewards and migrate existing records.

## Ownership / APIs

`CareerProgression` is the offline progression authority. UI should query `get_profile()`, `get_unlocked_pharmacies()`, `is_mission_available(id)`, and `can_enter_locum(pharmacy_id)`, and listen to `profile_changed`, `mission_recorded`, and `pharmacy_unlocked`. All pharmacy entry points, including LOCUM, must validate stable IDs via `can_enter_locum`; unknown IDs fail closed. Definitions live in `data/progression/`, independent of scenes.

`record_mission` accepts a result only from the learning assessment integration, not from presentation/UI. The assessment integration must provide a pass decision from its authoritative rubric and score/competency evidence; this initial increment does not fabricate pass thresholds or clinical answers. LOCUM is read-only with respect to career progression. CAL amounts are definition-controlled and claims idempotent; current missions intentionally award zero until Arena economy policy is agreed.

Profile data is pseudonymous and local in `user://career_profile.json`, versioned, and replaced via a temporary file. Unsupported/corrupt versions start a clean profile rather than granting access. No pharmacy is granted in a fresh profile. Version migration must be explicit before changing the schema version.

## Verification status and limitations

Repository/static inspection only so far. The environment has no Godot executable, so GDScript parsing and runtime integration are unverified. Existing learning tests are separate from this career service. In particular, mission assessment wiring and real pharmacy entry enforcement remain follow-up work; do not treat this increment as a complete game integration.

## Career ranks and encounter contract (2026-12 increment)

Rank gates are authored in `data/progression/career_ranks.json`; scenario/reference unlocks in `data/progression/scenario_gates.json`. The four Ghanaian education/practice contexts and thresholds are data, not script constants. Competencies are bounded four-step mastery tags (0–4); promotion requires all configured tags at level 2, plus both XP and safety gates. Sandbox access is an explicit `can_access(difficulty, true)` request and never writes ranks, XP, safety, competencies, or unlocks. Do not expose that boolean as a default-on scored-mode option.

`CareerProgression` is a `RefCounted` domain model, intentionally not an autoload under ADR-004. Instantiate where needed and pass the reference to consumers. `complete_encounter(assessment, mode, difficulty, scenario_id)` consumes the assessment service's normalized payload; unsafe or critical-failure runs earn no XP, but remain in the safety denominator and reset the zero-harm streak. Where supplied by assessment, dispensing accuracy is tracked separately and a red-flag catch rate is accumulated only for encounters marked `red_flag_present`; the published safety rating averages the encounter-safety mean with available accuracy and red-flag rates. XP formula: `round(score × mode_weight × difficulty_weight / 10)`; guided/independent weights are 1.0/1.5, and foundation/intermediate/advanced weights are 1.0/1.5/2.0. The service rejects invalid context, malformed score, and repeated non-empty attempt IDs.

Save: `user://saves/career_progress.json`, JSON schema version 1. Fields: `schema_version`, `clinical_xp`, `rank_id`, `safety_rating`, `safety_attempts`, `safety_total`, `accuracy_attempts`, `accuracy_total`, `red_flag_cases`, `red_flags_caught`, `safe_streak`, `zero_harm_streak`, `competencies` (tag → level 0–4), `encounters` (scenario/mode/difficulty/score/safe/xp and optional attempt ID), and `unlocks` (stable gate IDs). Missing/corrupt/unsupported saves use safe defaults with no advanced access. There is no migration from the separate legacy learning-attempt schema yet.

Signals: `xp_gained(amount,total)`, `rank_promoted(rank_id)`, `competency_leveled(tag,level)`, `unlock_achieved(unlock_id)`, and `state_changed(snapshot)`. The selector, Play menu, PlaySession submission seam, and result view now consume the same persisted CareerProgression schema without an autoload. Scenario selection gates by stable scenario ID/difficulty and can display unmet rank/XP/safety/competency requirements. Sandbox is explicit, saved with the encounter handoff, and skips all career writes. Important current limitation: patient/dialogue gameplay explicitly has no assessment/scoring completion pipeline (PatientSession documents this), so `PlaySession.submit_authoritative_assessment()` is a guarded integration seam for a future authoritative evaluator; no code currently calls it automatically. The UI must not fabricate scores, safety, or competency results. This is UI/service integration, not an end-to-end scoring claim.
