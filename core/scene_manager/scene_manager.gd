extends Node
## SceneManager
##
## Thin wrapper around scene changes with a fade so transitions never pop.
## Scenes are addressed by res:// path; the manager refuses to load a scene
## that is not registered as a known scene to catch typos early.
##
## Autoloaded as `SceneManager`.

signal scene_change_started(path: String)
signal scene_change_finished(path: String)

const KNOWN_SCENES: Dictionary = {
	&"main_menu": "res://UI/main_menu/main_menu.tscn",
	&"game": "res://world/main.tscn",
}

const FADE_SECONDS := 0.28

var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_fade_overlay()


func _build_fade_overlay() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 128
	add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.02, 0.025, 0.03, 1.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.modulate.a = 0.0
	_fade_rect.visible = false
	_fade_layer.add_child(_fade_rect)


func goto_scene_key(key: StringName) -> void:
	if not KNOWN_SCENES.has(key):
		push_error("SceneManager: unknown scene key '%s'." % key)
		return
	goto_scene(KNOWN_SCENES[key])


func goto_scene(path: String) -> void:
	if _busy:
		return
	if not ResourceLoader.exists(path):
		push_error("SceneManager: scene does not exist: %s" % path)
		return
	_busy = true
	scene_change_started.emit(path)
	await _fade_to(1.0)
	GameManager.set_state(GameManager.State.BOOT)
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("SceneManager: failed to change scene to %s (error %d)." % [path, err])
	await get_tree().process_frame
	await _fade_to(0.0)
	_busy = false
	scene_change_finished.emit(path)


func _fade_to(target_alpha: float) -> void:
	if _fade_rect == null:
		return
	if target_alpha > 0.0:
		_fade_rect.visible = true
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(_fade_rect, "modulate:a", target_alpha, FADE_SECONDS)
	await tween.finished
	if target_alpha <= 0.0:
		_fade_rect.visible = false
