# Asset Production Order

**Status:** v1.0 · production plan

Generated from `tools/assets/asset_inventory_data.py`.


Ten batches in dependency order. Each batch ends with a **gate**: a demonstrable result, not a checkbox.


---

## G1 — Architectural shell

**Why now:** Everything else sits on it; nothing can be placed until the room exists.

**Scope:** 18 unique assets, 66 instances.

| Asset ID | Name | Qty | Complexity | Method |
| --- | --- | --- | --- | --- |
| `PPS_ENV_PHARMACY_MAIN` | Pharmacy shell assembly | 1 | L | E |
| `PPS_ENV_WALL_NORTH` | Rear wall assembly | 1 | L | B |
| `PPS_ENV_WALL_SOUTH` | Street frontage wall assembly | 1 | L | B |
| `PPS_ENV_WALL_EAST` | East wall | 1 | L | B |
| `PPS_ENV_WALL_WEST` | West wall | 1 | L | B |
| `PPS_ENV_PARTITION_P1` | Clinical room east partition | 1 | L | B |
| `PPS_ENV_PARTITION_P2` | Clinical room south partition | 1 | L | B |
| `PPS_ENV_CEILING` | Ceiling assembly | 1 | L | B |
| `PPS_ENV_CEILING_SOFFIT` | Counter soffit / signage band | 1 | L | B |
| `PPS_ENV_FLOOR` | Finished floor | 1 | L | B |
| `PPS_ENV_MOD_WALL_600` | Wall module 600 | 26 | L | B |
| `PPS_ENV_MOD_WALL_1200` | Wall module 1200 | 12 | L | B |
| `PPS_ENV_MOD_WALL_DOOR` | Wall module with door opening | 2 | L | B |
| `PPS_ENV_MOD_WALL_CORNER` | Corner module | 4 | L | B |
| `PPS_ENV_MOD_CEILING_600` | Ceiling tile 600 | 1 | L | B |
| `PPS_ENV_MOD_SKIRTING_600` | Skirting board 600 | 1 | L | B |
| `PPS_ENV_DETAIL_SKIRTING_RUN` | Skirting perimeter runs | 1 | L | B |
| `PPS_ENV_MOD_ELECTRICAL` | Socket / switch / trunking set | 9 | L | B |

---

## G2 — Doors and windows

**Why now:** Closes the envelope and fixes the openings the player will walk through.

**Scope:** 7 unique assets, 10 instances.

| Asset ID | Name | Qty | Complexity | Method |
| --- | --- | --- | --- | --- |
| `PPS_ENV_DOOR_ENTRANCE` | Glazed entrance door leaf | 1 | M | C |
| `PPS_ENV_WINDOW_GLAZING` | Shopfront fixed glazing | 1 | M | C |
| `PPS_ENV_SHUTTER` | Security shutter | 1 | L | B |
| `PPS_ENV_DOOR_STAFF` | Rear service door | 1 | M | C |
| `PPS_ENV_DOOR_CLINICAL` | Clinical room door D1 | 1 | M | C |
| `PPS_ENV_WINDOW_WAITING` | Waiting-area shopfront window | 1 | M | C |
| `PPS_ENV_DOOR_HARDWARE` | Door hardware set | 4 | L | B |

---

## G3 — Fixed furniture

**Why now:** Shelving and gondolas define where stock goes and set the shelf dimensions products must fit.

**Scope:** 5 unique assets, 5 instances.

| Asset ID | Name | Qty | Complexity | Method |
| --- | --- | --- | --- | --- |
| `PPS_FURN_MEDICINE_SHELF` | OTC gondola, 3-tier | 1 | M | B |
| `PPS_FURN_SHELF_WALL` | Wall shelf unit | 1 | M | B |
| `PPS_FURN_STORAGE_SHELF` | Storage shelving, 4-tier | 1 | M | B |
| `PPS_FURN_MOD_SHELF_600` | Shelf bay module | 1 | L | B |
| `PPS_FURN_SHELF_UPRIGHT` | Shelf upright + bracket | 1 | L | B |

---

## G4 — Movable furniture

**Why now:** Counters and seating; depends on the shell and on shelving positions.

**Scope:** 14 unique assets, 19 instances.

| Asset ID | Name | Qty | Complexity | Method |
| --- | --- | --- | --- | --- |
| `PPS_FURN_DISPENSING_COUNTER` | Dispensing counter, main run | 1 | H | B+C |
| `PPS_FURN_COUNTER_END_RETURN` | Counter end return | 1 | M | B |
| `PPS_FURN_MOD_COUNTER_1200` | Counter bay module | 3 | M | B |
| `PPS_FURN_CONSULT_DESK` | Consultation desk | 1 | M | B |
| `PPS_FURN_WORKSTATION_DESK` | Pharmacist workstation desk | 1 | M | B |
| `PPS_FURN_MEASURE_TABLE` | Measurement table | 1 | L | B |
| `PPS_FURN_PREP_BENCH` | Preparation bench | 1 | M | B |
| `PPS_FURN_WAITING_BENCH` | Waiting bench, 3-seat | 1 | M | B |
| `PPS_FURN_WAITING_CHAIR` | Waiting chair | 3 | L | B |
| `PPS_FURN_CONSULT_CHAIR` | Consultation chair | 2 | L | B |
| `PPS_FURN_MEASURE_CHAIR` | Patient measurement chair | 1 | L | B |
| `PPS_FURN_OFFICE_CHAIR` | Task chair | 1 | M | B |
| `PPS_FURN_STAFF_LOCKER` | Staff lockers, 2-door | 1 | L | B |
| `PPS_FURN_MOD_DESK_1200` | Desk module (shared kit) | 1 | L | B |

---

## G5 — Clinical equipment

**Why now:** The interaction-heavy objects; needs surfaces (tables, desks) to stand on.

**Scope:** 17 unique assets, 18 instances.

| Asset ID | Name | Qty | Complexity | Method |
| --- | --- | --- | --- | --- |
| `PPS_EQUIP_BP_MONITOR` | BP monitor + cuff | 1 | H | C |
| `PPS_EQUIP_THERMOMETER` | Digital thermometer | 1 | M | C |
| `PPS_EQUIP_GLUCOMETER` | Glucometer + strips | 1 | H | C |
| `PPS_EQUIP_WEIGHING_SCALE` | Standing weighing scale | 1 | M | C |
| `PPS_EQUIP_STADIOMETER` | Stadiometer | 1 | M | C |
| `PPS_EQUIP_STETHOSCOPE` | Stethoscope | 1 | L | B |
| `PPS_EQUIP_BP_MANUAL` | Aneroid BP apparatus (manual) | 1 | M | C |
| `PPS_EQUIP_PULSE_OXIMETER` | Fingertip pulse oximeter | 1 | L | B |
| `PPS_EQUIP_REFRIGERATOR` | Pharmaceutical refrigerator | 1 | H | C |
| `PPS_EQUIP_COLD_BOX` | Vaccine carrier / cold box | 1 | L | B |
| `PPS_EQUIP_HAND_SANITISER` | Hand sanitiser dispenser | 2 | L | B |
| `PPS_EQUIP_MONITOR` | Monitor + keyboard + mouse | 1 | M | C |
| `PPS_EQUIP_PC_TOWER` | PC tower | 1 | L | B |
| `PPS_EQUIP_PHONE` | Desk telephone | 1 | M | C |
| `PPS_EQUIP_LABEL_PRINTER` | Label printer | 1 | H | C |
| `PPS_EQUIP_BARCODE_SCANNER` | Barcode scanner | 1 | M | C |
| `PPS_EQUIP_AC_CASSETTE` | Ceiling AC cassette | 1 | L | B |

---

## G6 — Medicine props

**Why now:** Products populate shelves; needs shelf geometry and packaging dimensions first.

**Scope:** 16 unique assets, 277 instances.

| Asset ID | Name | Qty | Complexity | Method |
| --- | --- | --- | --- | --- |
| `PPS_PROD_CARTON_A` | Carton, small (10-20 tab) | 60 | L | B |
| `PPS_PROD_CARTON_B` | Carton, medium (blister box) | 40 | L | B |
| `PPS_PROD_BOTTLE_A` | HDPE tablet bottle 100 ml | 30 | L | B |
| `PPS_PROD_SYRUP_BOTTLE` | Syrup bottle 100 ml + carton | 18 | L | B |
| `PPS_PROD_CREAM_TUBE` | Cream / ointment tube | 20 | L | B |
| `PPS_PROD_BLISTER` | Blister pack | 25 | L | B |
| `PPS_PROD_SACHET` | Sachet (foil laminate) | 20 | L | B |
| `PPS_PROD_BOTTLE_CAPSULE` | Capsule bottle 200 ml | 12 | L | B |
| `PPS_PROD_SUSPENSION_BOTTLE` | Oral suspension bottle, wide mouth | 8 | L | B |
| `PPS_PROD_EYEDROP` | Eye-drop bottle 10 ml | 10 | L | B |
| `PPS_PROD_INHALER` | Metered-dose inhaler | 6 | L | B |
| `PPS_PROD_ORAL_SYRINGE` | Oral dosing syringe | 6 | L | B |
| `PPS_PROD_MEASURING_SPOON` | Double-ended medicine spoon | 4 | L | B |
| `PPS_PROD_STORAGE_CONTAINER` | Stackable medicine bin | 12 | L | B |
| `PPS_PROD_CARTON_ATLAS` | Packaging artwork atlas | 1 | M | B |
| `PPS_PROD_DISPENSED_BAG` | Dispensing bag | 5 | L | B |

---

## G7 — Characters

**Why now:** Needs floors, doors and seating to occupy; independent of products.

**Scope:** 10 unique assets, 10 instances.

| Asset ID | Name | Qty | Complexity | Method |
| --- | --- | --- | --- | --- |
| `PPS_CHAR_PHARMACIST` | Pharmacist | 1 | H | C |
| `PPS_CHAR_PATIENT_ADULT` | Adult patient | 1 | H | C |
| `PPS_CHAR_PATIENT_ELDERLY` | Elderly patient | 1 | H | C |
| `PPS_CHAR_PATIENT_CHILD` | Child patient (accompanied) | 1 | H | C |
| `PPS_CHAR_STAFF_TECH` | Pharmacy technician | 1 | H | C |
| `PPS_CHAR_RIG` | Shared humanoid rig | 1 | H | C |
| `PPS_CHAR_ANIM_IDLE` | Animation: idle / shift weight | 1 | M | D |
| `PPS_CHAR_ANIM_TALK` | Animation: conversational gesture | 1 | M | D |
| `PPS_CHAR_ANIM_WALK` | Animation: walk | 1 | M | D |
| `PPS_CHAR_ANIM_SIT` | Animation: sit / stand | 1 | M | D |

---

## G8 — Decorative props

**Why now:** Clutter and realism last; cut first if budget is tight.

**Scope:** 17 unique assets, 31 instances.

| Asset ID | Name | Qty | Complexity | Method |
| --- | --- | --- | --- | --- |
| `PPS_PROP_POSTER_FRAME` | Health poster set | 4 | L | B |
| `PPS_PROP_NOTICE_BOARD` | Community notice board | 1 | L | B |
| `PPS_PROP_QUEUE_POST` | Queue post + belt | 1 | L | B |
| `PPS_PROP_MAGAZINE_RACK` | Magazine rack | 1 | L | B |
| `PPS_PROP_BIN_GENERAL` | General waste bin | 2 | L | B |
| `PPS_PROP_BIN_SHARPS` | Sharps container | 1 | L | B |
| `PPS_PROP_SINK` | Hand-wash sink + tap | 1 | M | C |
| `PPS_PROP_DISPENSING_TRAY` | Dispensing tray + spatula | 1 | L | B |
| `PPS_PROP_CASH_TRAY` | Cash tray | 1 | L | B |
| `PPS_PROP_PRESCRIPTION_PAD` | Prescription form | 1 | L | B |
| `PPS_PROP_REFERENCE_BOOK` | Formulary / reference set | 3 | L | B |
| `PPS_PROP_CASE_NOTES` | Case notes folder | 2 | L | B |
| `PPS_PROP_LEAFLET` | Patient information leaflet | 3 | L | B |
| `PPS_PROP_CLOCK` | Wall clock | 1 | L | B |
| `PPS_PROP_STATIONERY` | Stationery set | 1 | L | B |
| `PPS_PROP_STOCK_BOX` | Cardboard stock carton | 6 | L | B |
| `PPS_PROP_TEMP_LOG` | Temperature log sheet | 1 | L | B |

---

## G9 — Signs and labels

**Why now:** Depends on zones and categories being final; cheap to make, hard to redo well.

**Scope:** 6 unique assets, 17 instances.

| Asset ID | Name | Qty | Complexity | Method |
| --- | --- | --- | --- | --- |
| `PPS_SIGN_EXTERIOR_FASCIA` | Exterior fascia sign | 1 | M | C |
| `PPS_SIGN_GREEN_CROSS` | Illuminated green cross | 1 | L | B |
| `PPS_SIGN_NHIS_PLATE` | NHIS accreditation plate | 1 | L | B |
| `PPS_SIGN_SHELF_LABELS` | Shelf-edge category labels | 8 | L | B |
| `PPS_SIGN_DOOR_PLATES` | Door plates | 3 | L | B |
| `PPS_SIGN_WAYFINDING` | Interior wayfinding | 3 | L | B |

---

## G10 — Lighting

**Why now:** Configured in-engine after geometry exists; the shadow budget is set against real geometry.

**Scope:** 7 unique assets, 10 instances.

| Asset ID | Name | Qty | Complexity | Method |
| --- | --- | --- | --- | --- |
| `PPS_ENV_LIGHT_SUN` | Daylight directional light | 1 | L | E |
| `PPS_ENV_LIGHT_CEILING` | Ceiling panel lights | 3 | L | E |
| `PPS_ENV_LIGHT_DISPENSING` | Dispensing ceiling light | 1 | L | E |
| `PPS_ENV_LIGHT_CLINICAL` | Clinical room spot | 1 | L | E |
| `PPS_ENV_LIGHT_FRIDGE` | Fridge interior emissive | 1 | L | E |
| `PPS_ENV_LIGHT_SCREENS` | Screen emissives | 2 | L | E |
| `PPS_ENV_LIGHT_WORLD` | WorldEnvironment resource | 1 | L | E |

---

## Gates

| Batch | Gate (must be demonstrated, not assumed) |
| --- | --- |
| G1 | Player walks the shell at 1.62 m eye height; every dimension matches the blueprint; validator passes |
| G2 | Every opening is the specified size; doors open/close; no gap into the void |
| G3 | Shelves are at 0.40/0.90/1.50 m and accept a 110 mm carton without clipping |
| G4 | Counter is 1.05 m; the player can stand at it and see over it; 1.1 m staff aisle is walkable |
| G5 | Each measurement device produces a value from scenario data, legible at 1 m |
| G6 | A shelf reads as stocked from 2 m; instancing holds draw calls under budget |
| G7 | A patient walks in, sits, talks and leaves with no T-pose |
| G8 | Room reads as used, not staged; still inside triangle budget |
| G9 | Every sign is spelled correctly and legible at its working distance |
| G10 | Three lighting zones are perceptible; one shadow caster; ≥60 fps measured |

## First recommended batch

**G1 — Architectural shell, 17 unique assets (65 instances).**

It is the only batch that cannot be reordered, it is entirely procedural (method B, no AI licence risk), and it is the batch that proves the whole pipeline works: Blender → GLB → validator → Godot → walkable room.
