extends Control
class_name MainMenu
## Main menu / home screen.
##
## Buttons show a loading overlay, load the world behind it, then remove the
## menu. All state lives on this node (no static helpers), which keeps the
## script a plain Control and avoids global-class and autoload name clashes.

const TARGET_SCENE := "res://world/main.tscn"
const SAVE_PATH := "user://dead_signal.cfg"

@onready var _signal_rect: ColorRect = $Background/SignalOverlay
@onready var _play_button: Button = $UI/Menu/PlayButton
@onready var _continue_button: Button = $UI/Menu/ContinueButton
@onready var _quit_button: Button = $UI/Menu/QuitButton

var _loading: Control = null
var _load_started := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# A save file only counts as progress if it exists on disk.
	_continue_button.disabled = not FileAccess.file_exists(SAVE_PATH)
	_play_button.pressed.connect(_on_new_game)
	_continue_button.pressed.connect(_on_continue)
	_quit_button.pressed.connect(_on_quit)
	_play_button.grab_focus()


func _on_new_game() -> void:
	_begin(true)


func _on_continue() -> void:
	_begin(false)


func _begin(new_game: bool) -> void:
	if _load_started:
		return
	_load_started = true
	if new_game:
		ProgressState.reset()
		ProgressState.save()
		SaveSystem.save_to_disk()
		# Start signal triangulation run
		SignalAnalyzer.begin_daily_run(DailyRunManager.get_today_seed()["date"])

	var overlay := load("res://UI/loading/loading_screen.tscn") as PackedScene
	if overlay != null:
		_loading = overlay.instantiate()
		add_child(_loading)
		_set_loading_progress(0.12)
		# Let the overlay lay out and draw before the blocking load below.
		await get_tree().process_frame
		await get_tree().process_frame

	# Load on the main thread. ResourceLoader.load_threaded_request() intermittently
	# fails to resolve this scene's dependencies on this machine (random
	# "Could not preload resource" errors), which left the game stuck on a black
	# screen. The synchronous load takes about a second behind the overlay.
	_set_loading_progress(0.45)
	var world := load(TARGET_SCENE) as PackedScene
	if world == null:
		push_error("MainMenu: failed to load %s." % TARGET_SCENE)
		_set_loading_progress(1.0)
		if _loading != null:
			_loading.queue_free()
			_loading = null
		_load_started = false
		return
	_set_loading_progress(1.0)
	await get_tree().process_frame
	_swap_world(world)


func _set_loading_progress(value: float) -> void:
	if _loading != null and _loading.has_method("update_progress"):
		_loading.update_progress(value)


func _swap_world(packed: PackedScene) -> void:
	if packed == null:
		push_error("MainMenu: world scene is null.")
		return
	var tree := get_tree()
	var new_scene := packed.instantiate()
	tree.get_root().add_child(new_scene)
	tree.current_scene = new_scene
	if _loading != null:
		_loading.queue_free()
		_loading = null
	GameManager.set_state(GameManager.State.PLAYING)
	queue_free()


func _on_quit() -> void:
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_on_quit()