extends Node
## Headless flow test: boots the main menu, presses "New Expedition", and waits
## for the world scene to become current. Prints PASS when the world is live and
## FAIL on timeout so the menu -> loading -> world path is verified automatically.

const TIMEOUT := 90.0

var _elapsed := 0.0
var _menu: Control = null
var _started := false

func _ready() -> void:
	var scene := load("res://UI/main_menu/main_menu.tscn") as PackedScene
	_menu = scene.instantiate()
	add_child(_menu)
	# Trigger the same code path the NEW EXPEDITION button calls.
	_menu.call_deferred("_begin", true)
	print("FLOW: menu instanced, starting load")

func _process(delta: float) -> void:
	_elapsed += delta
	var world = get_tree().get_root().get_node_or_null("Main")
	if world != null and world.is_inside_tree():
		print("FLOW_PASS: world scene live after %.1fs" % _elapsed)
		get_tree().quit(0)
		return
	if _elapsed >= TIMEOUT:
		print("FLOW_FAIL: world did not load within %.1fs" % TIMEOUT)
		get_tree().quit(1)
