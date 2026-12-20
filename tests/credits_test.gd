extends SceneTree
## Focused Credits-screen smoke test; run with Godot 4.7.2.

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
	check(packed != null, "Credits scene loads")
	if packed != null:
		var screen := packed.instantiate()
		root.add_child(screen)
		await process_frame
		check(screen.get_node_or_null("SafeArea/Column/Header/Back") is Button,
			"Credits screen has a back button")
		var customer := screen.get_node_or_null(
			"SafeArea/Column/Scroll/Body/Customer") as RichTextLabel
		check(customer != null, "Credits screen has customer attribution")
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
	check("const CREDITS := \"res://scenes/ui/credits_screen.tscn\"" in menu_source
		and "_go(CREDITS)" in menu_source,
		"main-menu Credits action routes to the real screen")
	check("Credits screen is not implemented yet" not in menu_source,
		"Credits action no longer emits the placeholder warning")

	# Exercise the actual scene transition, not just the presence of a constant.
	var previous_reduced_motion := UiSettings.reduced_motion()
	UiSettings.set_reduced_motion(true)
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	menu.call("_on_credits_pressed")
	await process_frame
	await process_frame
	await create_timer(0.3).timeout
	check(current_scene != null
		and current_scene.scene_file_path == "res://scenes/ui/credits_screen.tscn",
		"main-menu Credits action opens the Credits scene")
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
