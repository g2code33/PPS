# Project checks

Run the data, reference, and domain validators from the repository root:

```sh
python3 tools/patient/validate_scenarios.py
python3 tools/patient/test_dialogue.py
python3 tools/player/check_gdscript_refs.py
python3 tools/player/validate_player_rig.py
python3 tools/environment/verify_environment.py
python3 tools/interaction/validate_interaction.py
python3 tools/medicine/validate_medicine_data.py
python3 tools/medicine/test_medicine_data.py
python3 tools/dispensing/validate_dispensing.py
python3 tools/dispensing/test_dispensing.py
python3 tools/ui/test_validate_ui.py
python3 tools/clinical/validate_clinical.py
python3 tools/clinical/test_clinical.py
python3 tools/learning/validate_learning.py
python3 tools/learning/test_learning.py
python3 tools/qa/validate_scenes.py
python3 tools/validate_assets.py
```

`tools/qa/validate_scenes.py` is the repo-wide scene-graph check: every
`.tscn`/`.tres` outside `addons/` gets its ext_resource paths, declared types,
node parent paths, connection paths/methods, `res://` literals and `.gd.uid`
sidecars verified, regardless of which specialist owns the scene.

Run Godot 4.7.2 or newer for the behavioral checks:

```sh
godot --headless --path . --script res://tests/patient_dialogue_test.gd
godot --headless --path . --script res://tests/ui_test.gd
godot --headless --path . --script res://tests/dispensing_test.gd
godot --headless --path . --quit-after 180 res://scenes/tests/medicine_test_room.tscn
godot --headless --path . --quit-after 600 res://scenes/tests/interaction_test_room.tscn
godot --headless --path . --quit-after 600 res://scenes/tests/player_test_room.tscn
```

The patient test covers dialogue, staging, model compatibility, and timed talk/listen animation. The UI test covers the splash flow, repeat-input guard, reduced motion, focus, settings, and screen instantiation. The dispensing test defers its setup until the SceneTree is ready so medicine and inventory services load before rule evaluation.

`clinical_reasoning_test.gd` and `learning_assessment_test.gd` are lint-only mirrors. They have no executable test harness and should not be passed to Godot with `--script`.
