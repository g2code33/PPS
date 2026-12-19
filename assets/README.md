Runtime assets imported into res://.
Populate by category only when an asset passes the pipeline gate.
Categories are documented in docs/ASSET_REGISTER.md and docs/3D_ASSET_PIPELINE.md.

## Official game logos

The official PPS game logos are stored here under stable, descriptive names:

- `PPS_OFFICIAL_LOGO_PRIMARY.png` — primary official logo (formerly `LOGO1.png`).
- `PPS_OFFICIAL_LOGO_SECONDARY.png` — secondary official logo (formerly `PPS01.png`).

Both files are approved brand artwork for use in the game UI and promotional materials.

`PPS_OFFICIAL_LOGO_SECONDARY.png` (the square variant) is the project icon:
`project.godot` `config/icon` and the iOS export preset point at it.
`PPS_OFFICIAL_LOGO_PRIMARY.png` (the wide variant) is the hero logo on the main
menu (`scenes/ui/main_menu.tscn`) and the splash screen (`scenes/ui/splash.tscn`).
The former `res://icon.svg` (mortar-and-pestle mark) was removed; do not
reintroduce it.
