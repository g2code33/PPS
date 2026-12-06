# Medicine Database & Inventory

**Phase:** PROMPT 12 · **Status:** implemented, validated · **no clinical content is validated**
**Scope:** medicine definitions, stock ledger, validation, interaction hook.
**Out of scope by instruction:** prescription dispensing, clinical decision-making.

> **Read this first.** Nothing in this database is clinically validated. Every
> record carries `needs_review = true`; there are zero `clinically_reviewed`
> records; and the game **refuses** to show clinical text for anything else. The
> two "educational" records cite real sources and are marked `source_checked`,
> which means *the sentences are traceable to a citation* — not that a pharmacist
> has approved them.

---

## 1. What already existed, and what was not duplicated

Before writing anything:

- `data/medicines/` and `resources/schemas/` were **empty**.
- `docs/design/CLINICAL_CONTENT_SPEC.md` §2.1 already specified the `MedicineDef`
  field list and the review workflow.
- `docs/project/DECISIONS.md` ADR-003 already fixed the storage format
  (typed Resources, or JSON where a Resource is a poor fit).
- `docs/production/PRODUCT_PRODUCTION.md` already fixed the **blank-label policy**:
  packaging carries no medicine identity, and "the label is carried by form" with
  text to come from `data/medicines/*.tres`.

So this phase implements an existing specification rather than inventing one. The
field list below is derived from the spec, with the additions named in §2.

## 2. Deviations from CLINICAL_CONTENT_SPEC §2.1, and why

| Spec | Implemented | Why |
|---|---|---|
| `.tres` Resources | **JSON + typed runtime Resource** | ADR-003 explicitly allows JSON where a Resource is a poor fit. A pharmacist reviewing a diff is the stated workflow; JSON diffs line by line. The runtime still produces typed `MedicineRecord`s, so gameplay never touches a dictionary. |
| `strength: String` ("500 mg") | **structured `{value, unit, per}`** | A free string cannot be range-checked and is the field most likely to be wrong. The display string is *composed* from the structure (`strength_text`), so a label still reads "500 mg" while the data stays comparable. |
| `dose_rules` (required) | **deliberately absent** | Doses are the most dangerous field in the file. A dose rule in a record no pharmacist has signed is exactly the thing the brief forbids. Structure is defined and unused until a reviewer exists. |
| `source: String` | **`sources: [Source]`** | A list, because a record can legitimately rest on more than one reference, and because each needs its own locator. |
| — | **`record_type`** | Not in the spec, and the single most important addition: it is the wall between teaching content and filler (§6). |

## 3. The medicine record

Schema: `data/medicines/schema/medicine.schema.json`. Required fields are exactly
the brief's list. Two blocks deserve explanation:

### 3.1 `strength` is structured

```json
"strength": {"value": 500, "unit": "mg", "per": "unit"}
```

The validator rejects a 5000 mg tablet, a strength with no unit, an invented unit,
and a syrup whose strength is stated per tablet. None of those are clinical
judgements; they are typo guards. A 5000 mg tablet does not exist.

### 3.2 `verification` is a gate, not a flag

```json
"verification": {
  "status": "source_checked",
  "needs_review": true,
  "sources": [ {"citation": "...", "type": "formulary", "locator": "§4.3"} ],
  "reviewed_by": null,
  "date_checked": "2026-12-06"
}
```

| Status | Meaning | May show clinical text |
|---|---|---|
| `draft` | structure only | no |
| `source_checked` | every clinical statement traces to a cited source | no |
| `clinically_reviewed` | a named pharmacist signed it | yes |

`clinically_reviewed` requires `needs_review: false`, a non-empty `reviewed_by`
and a `date_checked`. The validator errors on any of the four ways that can be
faked. This is the enforcement behind the brief's *"do not invent clinical
information and present it as verified"*.

## 4. Inventory: stock is a ledger, not a counter

Schema: `data/inventory/schema/inventory.schema.json`.

**A batch's quantity is never stored.** It is derived from its movements:

```
quantity(batch) = Σ delta over movements(batch)
```

That one decision means a quantity bug is impossible to express — there is no
quantity to set, only movements to append — and it makes "how did we get to 12?"
answerable. Corrections are movements with `reason: "correction"`, never edits.

```
storage_locations   LOC_* → an IX_* interaction anchor the player can walk to
batches             BAT_<medicine>_<nnn>: batch number, expiry, location,
                    reorder_threshold, reorder_quantity, fixture?
movements           MOV_00001…: append-only, delta + reason + when
```

**Multiple batches of one medicine** are first-class: `deduct_from_medicine()`
walks them in first-expiry-first-out order, which is how a real shelf is worked.

**Reorder flags are derived** from `quantity <= reorder_threshold`, never stored —
a stored flag goes stale the moment anything is dispensed.

### 4.1 Expiry: a month is not a day

An expiry of `2026-03` is valid **through 2026-03-31**. Treating it as 1 March
pulls stock a month early, which is a real classification error with real
consequences. The arithmetic is pinned by tests on both sides (Python and
GDScript assert the same literal dates).

### 4.2 `today` lives in the ledger

The ledger carries its own reading date. An expiry test that passes in March and
fails in April is worse than no test, so "now" is data, not the machine clock
(null means use the clock at runtime).

## 5. Interaction hook

`shelf.gd` was **replaced** by `scripts/interaction/medicine_display.gd` rather
than kept alongside it: a shelf whose contents are real inventory *is* a medicine
display, and two classes both promising "browse a shelf" is the duplication the
brief's first instruction warns against.

| Verb | What it does |
|---|---|
| Browse | lists medicines with stock at this location (real ledger, not a table) |
| Read the label | generic name, strength, form, pack, storage — carton text only |
| Read the leaflet | clinical fields — **refused** unless `is_teachable()` |
| Check stock | quantity and batches at this location, from the ledger |
| Check expiry | expired and expiring batches, from the ledger |

The leaflet refusal is the honest part. A student who cannot read the leaflet is
told *"awaiting pharmacist review"*, which is true, rather than being shown a
draft as if it were fact.

Services are injected by the interaction director on a capability check, so a
future medicine-aware object needs no edit to the director.

## 6. Data quality: the wall between teaching and filler

| | `educational` | `demonstration` |
|---|---|---|
| Clinical block | allowed, must be sourced | **must be empty** |
| Category | a real therapeutic class | must be `demonstration` |
| Verification | `draft` / `source_checked` | must be `draft` |
| Purpose | teaching content pending review | system testing |

The validator forces all three rows. A demonstration record therefore cannot
claim a therapeutic class, carry clinical prose, or pass as reviewed — which is
what stops filler leaking into a lesson.

**Currently 2 educational + 2 demonstration records.** The demonstration pair
exists so inventory, batch and expiry paths can be exercised without touching
clinical data.

## 7. Validation

`tools/medicine/validate_medicine_data.py` — **PASS, 0 errors**, writing
`docs/production/MEDICINE_VALIDATION.json`.

Includes a small JSON-Schema evaluator (draft-07 subset) rather than adding a
dependency, plus a **keyword guard**: if a schema uses a keyword the evaluator does
not implement, validation fails. Without that, adding `oneOf` would silently stop
validating that section.

`tools/medicine/test_medicine_data.py` — **66 checks, PASS**. Covers all eight
items in the brief's §7 list against the real data:

| Brief §7 item | Covered by |
|---|---|
| Medicine lookup | id resolution, filename==id, search |
| Duplicate IDs | on-disk duplicate files, simulated duplicate |
| Invalid strengths | 5000 mg, negative, no unit, invented unit, syrup-per-tablet |
| Stock updates | deduct, receive, over-deduction refused, zero refused |
| Batch handling | two batches, FEFO ordering, per-batch quantities |
| Expiry identification | seeded expired batch, month-end semantics, empty batches excluded |
| Missing fields | ten required fields removed one at a time; empty strings |
| Data loading | ledger consistency, cold-chain both directions, location anchors |

## 8. What is not verified

1. **`tests/medicine_database_test.gd` has never run.** No Godot binary. It
   asserts the same literal totals as the Python suite (166 units of paracetamol,
   `BAT_demo_placeholder_syrup_001` expired) so a divergence appears on the first
   engine run.
2. **The GDScript loaders have never parsed a file.** The JSON *content* is
   validated; the code that reads it is reviewed, not executed.
3. **Export packaging is untested.** There is no export preset; JSON under
   `res://` will be dropped from a packaged build unless `*.json` is added to the
   non-resource export filter. Recorded in `data/README.md`.
4. **No clinical content is validated** — see the banner.
