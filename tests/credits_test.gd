extends SceneTree
## Credits attribution and duty-desk acknowledgement smoke test; run with Godot 4.7.2.

const UiSettings := preload("res://scripts/ui/ui_settings.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS ", label)
	else:
		failures.append(label)
		printerr("FAIL ", label)


func _run() -> void:
	var packed := load("res://scenes/ui/credits_screen.tscn") as PackedScene
	check(packed != null, "Detailed Credits scene loads")
	if packed != null:
		var screen := packed.instantiate()
		root.add_child(screen)
		await process_frame
		check(screen.get_node_or_null("SafeArea/Column/Header/Back") is Button,
			"Detailed Credits screen has a back button")
		var customer := screen.get_node_or_null(
			"SafeArea/Column/Scroll/Body/Customer") as RichTextLabel
		check(customer != null, "Detailed Credits screen has customer attribution")
		if customer != null:
			check("Raven67" in customer.text and "raven67.my.id" in customer.text,
				"Raven67 credit and link are visible")
			check("minusdegree-cho" in customer.text and "7804935" in customer.text,
				"mannequin creator and source ID are visible")
			check("https://www.cgtrader.com/" in customer.text,
				"mannequin source link is visible")
		var music := screen.get_node_or_null(
			"SafeArea/Column/Scroll/Body/Music") as RichTextLabel
		check(music != null and "GEN Z III" in music.text
			and "No licence to redistribute" in music.text,
			"supplied music credits and redistribution caveat are visible")
		screen.free()

	var menu_source := FileAccess.get_file_as_string("res://scripts/ui/main_menu.gd")
	check("func _on_credits_pressed() -> void:" in menu_source
		and "_open_credits_overlay()" in menu_source,
		"main-menu Credits action opens the acknowledgement overlay")
	check("Credits screen is not implemented yet" not in menu_source,
		"Credits action no longer emits the placeholder warning")

	# Exercise the actual in-place overlay; the duty-desk menu remains active.
	var previous_reduced_motion := UiSettings.reduced_motion()
	UiSettings.set_reduced_motion(true)
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	menu.call("_on_credits_pressed")
	await process_frame
	await process_frame
	await create_timer(0.2).timeout
	var overlay := menu.get_node_or_null("CreditsOverlay") as PanelContainer
	var overlay_title := overlay.find_child("CreditsTitle", true, false) as Label \
		if overlay != null else null
	var close_button := overlay.find_child("CloseButton", true, false) as Button \
		if overlay != null else null
	check(current_scene == menu and overlay != null
		and overlay_title != null and overlay_title.text == "CREDITS & ACKNOWLEDGEMENTS",
		"main-menu Credits action opens the acknowledgement overlay without leaving the duty desk")
	check(close_button != null and close_button.text == "[ESC] CLOSE"
		and root.gui_get_focus_owner() == close_button,
		"Credits overlay exposes and focuses its accessible close action")
	if close_button != null:
		close_button.pressed.emit()
	await create_timer(0.2).timeout
	check(menu.get_node_or_null("CreditsOverlay") == null and current_scene == menu
		and root.gui_get_focus_owner() == menu.get_node("MenuColumn/Credits"),
		"closing Credits returns focus to the duty desk")
	menu.queue_free()

	UiSettings.set_reduced_motion(previous_reduced_motion)
	var music_director := root.get_node_or_null("Music")
	if music_director != null:
		var theme := music_director.get("_music_player") as AudioStreamPlayer
		if theme != null:
			theme.stop()
			theme.stream = null
		music_director.free()
	await process_frame
	await process_frame
	print("CREDITS TESTS: ", checks, " checks, ", failures.size(), " failures")
	quit(0 if failures.is_empty() else 1)
