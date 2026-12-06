# Medicine Database, Inventory & Stock Management — Production Report

**Phase:** PROMPT 12
**Date:** 2026-12-06
**Branch:** `arena/e4d6821e-pps`
**Status:** database + inventory implemented · validator and 66 data tests passing · **no clinical content validated**

---

## 1. Delivered

| Deliverable | Path |
|---|---|
| Medicine schema | `data/medicines/schema/medicine.schema.json` |
| Inventory schema | `data/inventory/schema/inventory.schema.json` |
| Medicine records (4) | `data/medicines/records/*.json` |
| Stock ledger | `data/inventory/ledger.json` |
| Runtime record | `scripts/medicine/medicine_record.gd` |
| Database loader | `scripts/medicine/medicine_database.gd` |
| Inventory service | `scripts/medicine/inventory_service.gd` |
| Interaction hook | `scripts/interaction/medicine_display.gd` |
| Validator | `tools/medicine/validate_medicine_data.py` |
| Data tests (66) | `tools/medicine/test_medicine_data.py` |
| Runtime tests (not run) | `tests/medicine_database_test.gd` |
| Documentation | `docs/technical/MEDICINE_DATABASE.md` |

## 2. Inspection first: nothing was duplicated

The brief's first instruction was the useful one. Before writing:

- `data/medicines/` and `resources/schemas/` were **empty** — no existing database.
- `CLINICAL_CONTENT_SPEC.md` §2.1 **already specified** the MedicineDef field list,
  the sourcing standard, and the review workflow.
- `ADR-003` already fixed the storage format.
- `PRODUCT_PRODUCTION_REPORT` already fixed the **blank-label policy**, with
  runtime label text to come from medicine records.

So this phase implements an existing specification. Four deviations are
documented with reasons (`MEDICINE_DATABASE.md` §2); the important ones are:

- **JSON, not `.tres`** — ADR-003 permits it where a Resource is a poor fit, and
  the stated workflow is a pharmacist reviewing a diff.
- **Structured strength, not a string** — `{value, unit, per}` can be range-checked;
  "500 mg" cannot.
- **`dose_rules` deliberately absent.** Doses are the most dangerous field in the
  file. A dose rule in a record no pharmacist has signed is precisely what the
  brief forbids.
- **`record_type` added** — not in the spec, and the most important addition here.

## 3. The central design decision: stock is a ledger

A batch's quantity is **never stored**; it is derived from its movements.

```
quantity(batch) = Σ delta over movements(batch)
```

Three consequences, all of which are the point:

1. A quantity bug cannot be expressed — there is no quantity to set.
2. "How did we get to 12?" is always answerable.
3. Corrections are movements with `reason: "correction"`, never edits. An edited
   ledger cannot be audited.

**Reorder flags are derived** too (`quantity <= reorder_threshold`), because a
stored flag goes stale the moment anything is dispensed. **Expiry** is classified
against the ledger's own `today`, so a test cannot start failing next month.

### Note: an expiry month is not a day

`2026-03` is valid through **31 March**. Treating it as 1 March pulls stock a
month early — a real classification error. Both test suites pin the same literal
dates so the two implementations cannot silently diverge.

## 4. Data quality: the wall between teaching and filler

| | `educational` | `demonstration` |
|---|---|---|
| Clinical block | allowed, must be sourced | **must be empty** (schema enforces) |
| Category | real therapeutic class | must be `demonstration` |
| Verification | `draft` / `source_checked` | must be `draft` |

**Current contents: 2 educational, 2 demonstration, 0 clinically reviewed.**

The two educational records — paracetamol 500 mg tablets and oral rehydration
salts — carry real citations (NAFDAC SmPC, WHO/UNICEF ORS production document,
Perth Children's Hospital monograph) and are marked `source_checked`, which means
*the sentences trace to a citation*, **not** that a pharmacist approved them.

Three things were deliberately left empty rather than filled:

- **No dosing.** No dose appears in any record.
- **ORS contraindications and adverse effects are empty.** Neither cited source
  lists any, and an invented contraindication is as harmful as a missing one.
- **ORS reconstitution volume is not stated** — sachet sizes vary by manufacturer.

## 5. Validation

| Check | Result |
|---|---|
| `tools/medicine/validate_medicine_data.py` | **PASS** — 0 errors |
| `tools/medicine/test_medicine_data.py` | **PASS** — 66 checks |
| `tools/interaction/validate_interaction.py` | **PASS** — 0 errors |
| `tools/player/check_gdscript_refs.py` | **PASS** — 0 errors, 25 scripts |
| `tools/player/validate_player_rig.py` | **PASS** |
| `tools/environment/verify_environment.py` | **PASS** |
| `tools/validate_assets.py` | **PASS** — 220 carried warnings |
| `gdlint` | clean on all 25 `.gd` files |

The schema evaluator is in-repo (no `jsonschema` dependency) and carries a
**keyword guard**: a schema using a keyword it does not implement fails
validation. Without it, adding `oneOf` would silently stop validating.

### Negative tests — five mutations, all caught

| Mutation | Caught by |
|---|---|
| Mark paracetamol `clinically_reviewed` with no reviewer | schema + semantic rule |
| Strip sources from a record with clinical prose | unsourced-clinical rule |
| Append a movement driving a batch to −9959 | negative-stock rule |
| Add clinical prose to a demonstration record | schema `maxProperties` + demonstration rule |
| Flag a cold-chain medicine on a warm shelf | cold-chain consistency rule |

## 6. Three bugs found by validating rather than assuming

1. **`inventory.call("batches")`** — `batches` is a property; `call()` would have
   thrown at runtime the first time a student checked expiry on a bound shelf.
   The existing cross-file checker caught it.
2. **`shelf.gd` and `medicine_display.gd` both promised "browse a shelf"** — exactly
   the duplication the brief warns against. `shelf.gd` was **removed** and the
   shelf rows repointed, rather than keeping two implementations.
3. **The first `check_schema_keywords` implementation reported 79 false errors** —
   it treated every *field name* under `properties` as a schema keyword.

A fourth was a test bug worth naming: my test helper ran only the schema, so it
reported two real semantic rules as missing. The fix was to the test, not the
validator.

## 7. Restrictions observed

- **No dispensing, no clinical decision-making.** `deduct()` takes an amount and a
  reason; it does not know whether the reason is clinically appropriate. Nothing
  in this phase can act on a patient.
- **No clinical data presented as verified.** Zero records are
  `clinically_reviewed`; the game's `is_teachable()` returns false for everything
  and the leaflet action **refuses** with a reason.
- **No new dependencies.** Pure standard library; the JSON-Schema subset is in-repo.
- **Nothing committed or pushed.**

## 8. Outstanding

1. **`tests/medicine_database_test.gd` has never run.** It asserts the same
   literal numbers as the Python suite (166 units of paracetamol,
   `BAT_demo_placeholder_syrup_001` expired) so a divergence surfaces on the first
   engine run.
2. **A named pharmacist reviewer is still the hard blocker** for any clinical
   content, per `CLINICAL_CONTENT_SPEC` §5 and §9. Nothing here changes that.
3. **Export packaging untested** — JSON under `res://` needs `*.json` in the
   non-resource export filter or a build ships an empty database. No export preset
   exists yet; recorded in `data/README.md`.
4. **The library is small on purpose** (2 educational agents). The spec asks for
   ~15–25 *well-sourced* agents, which is later work requiring reviewer time.
5. **ADR-007 still open** — `run/main_scene` remains `foundation_check.tscn`.
