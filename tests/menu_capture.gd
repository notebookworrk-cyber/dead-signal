extends Node
## One-off capture of the main menu for visual verification.

func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://screenshots"))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var packed := load("res://UI/main_menu/main_menu.tscn") as PackedScene
	var menu = packed.instantiate()
	add_child(menu)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.7).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://screenshots/ui_main_menu.png")
	print("MENU_CAPTURE_OK")
	get_tree().quit(0)
