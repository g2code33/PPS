# KRONUM COMMUNITY PHARMACY

Kronum Community Pharmacy is the fourth pharmacy environment in PPS. It is a late-night, PSX-style community drugstore environment integrated from the supplied assembled Night Drugstore GLB.

## Runtime entry

- Entry scene: `res://scenes/pharmacy_03/kronum_community_pharmacy_entry.tscn`
- Environment scene: `res://scenes/pharmacy_03/kronum_community_pharmacy_environment.tscn`
- Runtime asset: `res://assets/pharmacy_03/PPS_ENV_KRONUM_COMMUNITY_PHARMACY.glb`

The environment includes a storefront/night street, prescription counter, medicine gondolas, skincare endcap, baskets, register, drink case, waiting chairs, blood-pressure bench, sanitizer tray, aisle screen, help panel and open-hours plaque. The supplied model is static geometry; PPS supplies the walkable floor, boundary collision, lighting and player entry layer. The wrapper currently defines five explicit `CollisionShape3D` nodes (floor, left/right/rear boundaries, prescription counter) and no pharmacy-specific interaction anchor; see `ENVIRONMENT_MILESTONE_C_B_AUDIT_2026-12-20.md` for the static zone/fixture matrix. This is source inspection only, not a Godot movement test.

## Asset provenance

Source package: `AI109_NightDrugstore_v1.0.zip`, assembled source `Night_Drugstore.glb`, creator `geneshokai`. The source license is preserved at `docs/production/licenses/KRONUM_COMMUNITY_PHARMACY_ASSET_LICENSE.txt`. The asset register records owner-confirmed repository redistribution permission, but the repository does not contain a separate creator grant documenting an exception to the licence clause below.

### Public source-repository clearance — unresolved

The checked-in licence permits use inside a compiled/packaged product only when the model is not offered as a standalone file, and prohibits redistribution of raw or modified GLBs. Since the runtime GLB is itself tracked at `assets/pharmacy_03/PPS_ENV_KRONUM_COMMUNITY_PHARMACY.glb`, **direct public-repository hosting appears prohibited by the checked-in terms unless separate rights-holder permission explicitly covers it**. Treat public source distribution as clearance-required until that grant is documented. This is a text-based risk assessment, not legal advice; the GLB has not been removed in this documentation-only pass. See `docs/production/ENVIRONMENT_MILESTONE_C_B_AUDIT_2026-12-20.md`.

This environment is visual practice space only at this stage. Product labels, dispensing records, stock, clinical interactions and automatic-door behavior are not inferred from the artwork and must be implemented as separate reviewed PPS systems.
