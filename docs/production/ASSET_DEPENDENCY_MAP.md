# Asset Dependency Map

**Status:** v1.0 · production plan

Generated from `tools/assets/asset_inventory_data.py`.


What must exist before what. A dependency here is a **hard** dependency: the dependent asset cannot be validated without it.


## 1. Dependency roots

Assets with no upstream dependency. These can be produced in any order.

63 roots: `PPS_ENV_FLOOR`, `PPS_ENV_MOD_WALL_600`, `PPS_ENV_MOD_WALL_1200`, `PPS_ENV_MOD_WALL_DOOR`, `PPS_ENV_MOD_WALL_CORNER`, `PPS_ENV_MOD_CEILING_600`, `PPS_ENV_MOD_SKIRTING_600`, `PPS_ENV_DETAIL_SKIRTING_RUN`, `PPS_ENV_MOD_ELECTRICAL`, `PPS_ENV_WINDOW_GLAZING`, `PPS_ENV_SHUTTER`, `PPS_ENV_WINDOW_WAITING`, `PPS_ENV_DOOR_HARDWARE`, `PPS_FURN_MOD_COUNTER_1200`, `PPS_FURN_PREP_BENCH`, `PPS_FURN_OFFICE_CHAIR`, `PPS_FURN_STAFF_LOCKER`, `PPS_FURN_MOD_DESK_1200`, `PPS_FURN_MOD_SHELF_600`, `PPS_FURN_SHELF_UPRIGHT`, `PPS_PROD_BLISTER`, `PPS_PROD_BOTTLE_CAPSULE`, `PPS_PROD_SUSPENSION_BOTTLE`, `PPS_PROD_EYEDROP`, `PPS_PROD_INHALER`, `PPS_PROD_ORAL_SYRINGE`, `PPS_PROD_MEASURING_SPOON`, `PPS_PROD_STORAGE_CONTAINER`, `PPS_PROD_DISPENSED_BAG`, `PPS_EQUIP_STETHOSCOPE`, `PPS_EQUIP_BP_MANUAL`, `PPS_EQUIP_PULSE_OXIMETER`, `PPS_EQUIP_COLD_BOX`, `PPS_EQUIP_HAND_SANITISER`, `PPS_EQUIP_MONITOR`, `PPS_EQUIP_PC_TOWER`, `PPS_EQUIP_PHONE`, `PPS_EQUIP_BARCODE_SCANNER`, `PPS_EQUIP_AC_CASSETTE`, `PPS_CHAR_RIG`, `PPS_PROP_NOTICE_BOARD`, `PPS_PROP_QUEUE_POST`, `PPS_PROP_MAGAZINE_RACK`, `PPS_PROP_BIN_GENERAL`, `PPS_PROP_BIN_SHARPS`, `PPS_PROP_SINK`, `PPS_PROP_DISPENSING_TRAY`, `PPS_PROP_CASH_TRAY`, `PPS_PROP_CASE_NOTES`, `PPS_PROP_CLOCK`, `PPS_PROP_STATIONERY`, `PPS_PROP_STOCK_BOX`, `PPS_SIGN_GREEN_CROSS`, `PPS_SIGN_NHIS_PLATE`, `PPS_SIGN_DOOR_PLATES`, `PPS_SIGN_WAYFINDING`, `PPS_ENV_LIGHT_SUN`, `PPS_ENV_LIGHT_CEILING`, `PPS_ENV_LIGHT_DISPENSING`, `PPS_ENV_LIGHT_CLINICAL`, `PPS_ENV_LIGHT_FRIDGE`, `PPS_ENV_LIGHT_SCREENS`, `PPS_ENV_LIGHT_WORLD`


## 2. Dependency tree

```
STANDARDS & DATA (must be true before any asset is validated)
├── docs/production/ASSET_STANDARD.md      naming, scale, budgets, export
├── tools/floorplan/plan_data.py           every coordinate
├── data/medicines/                        clinical facts for labels
└── 11 shared materials                   see ASSET_STANDARD 3.3

TIER 0 — no upstream dependency
  PPS_ENV_FLOOR                      Finished floor
  PPS_ENV_MOD_WALL_600               Wall module 600
  PPS_ENV_MOD_WALL_1200              Wall module 1200
  PPS_ENV_MOD_WALL_DOOR              Wall module with door opening
  PPS_ENV_MOD_WALL_CORNER            Corner module
  PPS_ENV_MOD_CEILING_600            Ceiling tile 600
  PPS_ENV_MOD_SKIRTING_600           Skirting board 600
  PPS_ENV_DETAIL_SKIRTING_RUN        Skirting perimeter runs
  PPS_ENV_MOD_ELECTRICAL             Socket / switch / trunking set
  PPS_ENV_WINDOW_GLAZING             Shopfront fixed glazing
  PPS_ENV_SHUTTER                    Security shutter
  PPS_ENV_WINDOW_WAITING             Waiting-area shopfront window
  PPS_ENV_DOOR_HARDWARE              Door hardware set
  PPS_FURN_MOD_COUNTER_1200          Counter bay module
  PPS_FURN_PREP_BENCH                Preparation bench
  PPS_FURN_OFFICE_CHAIR              Task chair
  PPS_FURN_STAFF_LOCKER              Staff lockers, 2-door
  PPS_FURN_MOD_DESK_1200             Desk module (shared kit)
  PPS_FURN_MOD_SHELF_600             Shelf bay module
  PPS_FURN_SHELF_UPRIGHT             Shelf upright + bracket
  PPS_PROD_BLISTER                   Blister pack
  PPS_PROD_BOTTLE_CAPSULE            Capsule bottle 200 ml
  PPS_PROD_SUSPENSION_BOTTLE         Oral suspension bottle, wide mouth
  PPS_PROD_EYEDROP                   Eye-drop bottle 10 ml
  PPS_PROD_INHALER                   Metered-dose inhaler
  PPS_PROD_ORAL_SYRINGE              Oral dosing syringe
  PPS_PROD_MEASURING_SPOON           Double-ended medicine spoon
  PPS_PROD_STORAGE_CONTAINER         Stackable medicine bin
  PPS_PROD_DISPENSED_BAG             Dispensing bag
  PPS_EQUIP_STETHOSCOPE              Stethoscope
  PPS_EQUIP_BP_MANUAL                Aneroid BP apparatus (manual)
  PPS_EQUIP_PULSE_OXIMETER           Fingertip pulse oximeter
  PPS_EQUIP_COLD_BOX                 Vaccine carrier / cold box
  PPS_EQUIP_HAND_SANITISER           Hand sanitiser dispenser
  PPS_EQUIP_MONITOR                  Monitor + keyboard + mouse
  PPS_EQUIP_PC_TOWER                 PC tower
  PPS_EQUIP_PHONE                    Desk telephone
  PPS_EQUIP_BARCODE_SCANNER          Barcode scanner
  PPS_EQUIP_AC_CASSETTE              Ceiling AC cassette
  PPS_CHAR_RIG                       Shared humanoid rig
  PPS_PROP_NOTICE_BOARD              Community notice board
  PPS_PROP_QUEUE_POST                Queue post + belt
  PPS_PROP_MAGAZINE_RACK             Magazine rack
  PPS_PROP_BIN_GENERAL               General waste bin
  PPS_PROP_BIN_SHARPS                Sharps container
  PPS_PROP_SINK                      Hand-wash sink + tap
  PPS_PROP_DISPENSING_TRAY           Dispensing tray + spatula
  PPS_PROP_CASH_TRAY                 Cash tray
  PPS_PROP_CASE_NOTES                Case notes folder
  PPS_PROP_CLOCK                     Wall clock
  PPS_PROP_STATIONERY                Stationery set
  PPS_PROP_STOCK_BOX                 Cardboard stock carton
  PPS_SIGN_GREEN_CROSS               Illuminated green cross
  PPS_SIGN_NHIS_PLATE                NHIS accreditation plate
  PPS_SIGN_DOOR_PLATES               Door plates
  PPS_SIGN_WAYFINDING                Interior wayfinding
  PPS_ENV_LIGHT_SUN                  Daylight directional light
  PPS_ENV_LIGHT_CEILING              Ceiling panel lights
  PPS_ENV_LIGHT_DISPENSING           Dispensing ceiling light
  PPS_ENV_LIGHT_CLINICAL             Clinical room spot
  PPS_ENV_LIGHT_FRIDGE               Fridge interior emissive
  PPS_ENV_LIGHT_SCREENS              Screen emissives
  PPS_ENV_LIGHT_WORLD                WorldEnvironment resource

TIER 1 — depends on tier 0
  PPS_ENV_PHARMACY_MAIN              <- all ENV modules
  PPS_ENV_WALL_NORTH                 <- WALL_600/1200, DOOR
  PPS_ENV_WALL_SOUTH                 <- WALL_600/1200, DOOR
  PPS_ENV_WALL_EAST                  <- WALL_600/1200
  PPS_ENV_WALL_WEST                  <- WALL_600/1200
  PPS_ENV_PARTITION_P1               <- WALL modules
  PPS_ENV_PARTITION_P2               <- WALL modules, DOOR_CLINICAL
  PPS_ENV_CEILING                    <- CEILING_600, SOFFIT_1200
  PPS_ENV_CEILING_SOFFIT             <- CEILING
  PPS_ENV_DOOR_ENTRANCE              <- DOOR hardware
  PPS_ENV_DOOR_STAFF                 <- door hardware
  PPS_ENV_DOOR_CLINICAL              <- door hardware
  PPS_FURN_DISPENSING_COUNTER        <- COUNTER_1200 modules
  PPS_FURN_COUNTER_END_RETURN        <- COUNTER modules
  PPS_FURN_CONSULT_DESK              <- DESK modules
  PPS_FURN_WORKSTATION_DESK          <- DESK modules
  PPS_FURN_MEASURE_TABLE             <- DESK modules
  PPS_FURN_WAITING_BENCH             <- CHAIR frame
  PPS_FURN_WAITING_CHAIR             <- CHAIR frame
  PPS_FURN_CONSULT_CHAIR             <- CHAIR frame
  PPS_FURN_MEASURE_CHAIR             <- CHAIR frame
  PPS_FURN_MEDICINE_SHELF            <- SHELF_UPRIGHT, PRODUCTS
  PPS_FURN_SHELF_WALL                <- SHELF_UPRIGHT
  PPS_FURN_STORAGE_SHELF             <- SHELF_UPRIGHT
  PPS_PROD_CARTON_A                  <- CARTON_ATLAS
  PPS_PROD_CARTON_B                  <- CARTON_ATLAS
  PPS_PROD_BOTTLE_A                  <- BOTTLE_LABEL
  PPS_PROD_SYRUP_BOTTLE              <- BOTTLE_LABEL
  PPS_PROD_CREAM_TUBE                <- TUBE_LABEL
  PPS_PROD_SACHET                    <- SACHET_ART
  PPS_PROD_CARTON_ATLAS              <- clinical data
  PPS_EQUIP_BP_MONITOR               <- clinical data
  PPS_EQUIP_THERMOMETER              <- clinical data
  PPS_EQUIP_GLUCOMETER               <- clinical data
  PPS_EQUIP_WEIGHING_SCALE           <- clinical data
  PPS_EQUIP_STADIOMETER              <- clinical data
  PPS_EQUIP_REFRIGERATOR             <- clinical data
  PPS_EQUIP_LABEL_PRINTER            <- clinical data
  PPS_CHAR_PHARMACIST                <- CHAR_RIG, animations
  PPS_CHAR_PATIENT_ADULT             <- CHAR_RIG, animations
  PPS_CHAR_PATIENT_ELDERLY           <- CHAR_RIG, animations
  PPS_CHAR_PATIENT_CHILD             <- CHAR_RIG, animations
  PPS_CHAR_STAFF_TECH                <- CHAR_RIG, animations
  PPS_CHAR_ANIM_IDLE                 <- CHAR_RIG
  PPS_CHAR_ANIM_TALK                 <- CHAR_RIG
  PPS_CHAR_ANIM_WALK                 <- CHAR_RIG
  PPS_CHAR_ANIM_SIT                  <- CHAR_RIG
  PPS_PROP_POSTER_FRAME              <- clinical data
  PPS_PROP_PRESCRIPTION_PAD          <- clinical data
  PPS_PROP_REFERENCE_BOOK            <- clinical data
  PPS_PROP_LEAFLET                   <- clinical data
  PPS_PROP_TEMP_LOG                  <- clinical data
  PPS_SIGN_EXTERIOR_FASCIA           <- font, artwork
  PPS_SIGN_SHELF_LABELS              <- clinical data
```


## 3. Critical path

The longest chain from nothing to a playable interaction:

```
PPS_ENV_FLOOR / WALL modules
  -> PPS_ENV_WALL_* assemblies  ->  PPS_ENV_PHARMACY_MAIN
  -> PPS_FURN_MEDICINE_SHELF    (needs a wall to mount or a floor to stand on)
  -> PPS_PROD_CARTON_A/B        (needs shelf tier heights to size packaging)
  -> shelf populated            ->  IP07 select_medicine is testable
```

**This chain is why the shell must be first and why product sizes follow shelf tiers, not the other way round.**


## 4. Dependants by asset

| Asset | Blocks (dependants) |
| --- | --- |

## 5. Soft dependencies (quality, not validity)

| Asset | Improves | Why not hard |
| --- | --- | --- |
| `PPS_ENV_SHUTTER` | Exterior realism | The room reads fine without it |
| `PPS_PROP_STATIONERY` | Surface realism | A bare counter still works |
| `PPS_SIGN_WAYFINDING` | Navigation clarity | Objectives UI covers it functionally |
| `PPS_EQUIP_BARCODE_SCANNER` | Dispensing realism | Scanning can be a UI action |
| `PPS_CHAR_STAFF_TECH` | Two-person scenarios | One pharmacist can run the room |
| `PPS_EQUIP_COLD_BOX` | Cold-chain realism | The fridge carries the teaching point |

## 6. External dependencies (outside this repository)

| Dependency | Needed by | Status |
| --- | --- | --- |
| Reference photography of real Ghanaian pharmacies | All visual assets | ❌ outstanding |
| Clinical reviewer sign-off | Packaging labels, prescription, leaflets | ❌ outstanding |
| Blender installation | All B/C assets | assumed present |
| Mixamo account (free) | Character animations | conditional — see TOOL_LICENSING_REGISTER |
| CC0 texture sources (Poly Haven / ambientCG) | 11 shared materials | ✅ licence-cleared |