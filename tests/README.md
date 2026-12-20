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
python3 tools/validate_assets.py
python3 tools/validate_assets.py --assets production_assets/exports/characters
python3 tools/test_validate_assets.py
```

Run Godot 4.7.2 or newer for the behavioral checks:

```sh
godot --headless --path . --script res://tests/patient_dialogue_test.gd
godot --headless --path . --script res://tests/ui_test.gd
godot --headless --path . --script res://tests/credits_test.gd
godot --headless --path . --script res://tests/dispensing_test.gd
godot --headless --path . --quit-after 180 res://scenes/tests/medicine_test_room.tscn
godot --headless --path . --quit-after 5000 res://scenes/tests/interaction_test_room.tscn
godot --headless --path . --quit-after 600 res://scenes/tests/player_test_room.tscn
```

The interaction scene is asynchronous; allow enough frames for its report. The patient test covers dialogue, staging, model compatibility, and timed talk/listen animation. The UI test covers the splash flow, repeat-input guard, reduced motion, focus, settings, and screen instantiation. The dispensing test defers its setup until the SceneTree is ready so medicine and inventory services load before rule evaluation.

## Rendered visual/input harness

`tests/visual_input_test.gd` checks menu focus, the patient-console shortcut, and pause-menu shortcuts through Godot input dispatch. Headless mode runs those checks but skips PNG capture because the dummy renderer has no framebuffer:

```sh
godot --headless --path . --script res://tests/visual_input_test.gd
```

On a display-equipped machine, require actual screenshots:

```sh
godot --path . --script res://tests/visual_input_test.gd -- --require-visual
```

The default output is `build/visual/`, which is ignored by Git. `--output=PATH` changes it. Under Xvfb with Mesa, the equivalent command is:

```sh
xvfb-run -a -s "-screen 0 1280x720x24" \
  godot --path . --audio-driver Dummy --rendering-method gl_compatibility \
  --rendering-driver opengl3 --script res://tests/visual_input_test.gd -- --require-visual
```

A headless `--require-visual` run intentionally exits nonzero; it is not a visual pass.

`clinical_reasoning_test.gd` and `learning_assessment_test.gd` are lint-only mirrors. They have no executable test harness and should not be passed to Godot with `--script`.
