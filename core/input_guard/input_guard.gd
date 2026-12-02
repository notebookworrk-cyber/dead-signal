class_name InputGuard
extends RefCounted
## Joypad input filter.
##
## Some Windows machines expose a defunct virtual HID controller (a broken vJoy
## or similar driver). It keeps streaming axis and button events while Godot
## reports no connected joypad, so actions bound to "all devices" (`device: -1`)
## see phantom input: the player walks off spawn on its own, the camera turns by
## itself and pause can fire unprompted.
##
## While `Input.get_connected_joypads()` is empty, joypad events and joypad
## action strengths are ignored and only keyboard/mouse bindings are read. The
## moment a real controller is listed, the normal `Input` path is used unchanged,
## so analogue sticks keep their deadzone and sensitivity.
##
## Use the polled helpers from gameplay code instead of `Input.get_vector()` and
## `Input.is_action_pressed()`, and start `_unhandled_input()` with
## `if InputGuard.event_is_phantom(event): return`.

## Test hook: when true the guard defers to the engine's own `Input` state.
## The headless smoke test drives movement with `Input.action_press()`, which
## writes action state without touching keyboard or joypad devices.
static var accept_synthetic_input: bool = false

## True when at least one joypad is reported as connected.
static func pad_connected() -> bool:
	return not Input.get_connected_joypads().is_empty()


## True when polled input should come from the engine rather than the guard.
static func _engine_path() -> bool:
	return accept_synthetic_input or pad_connected()


## True for a joypad event that cannot belong to a connected device.
static func event_is_phantom(event: InputEvent) -> bool:
	if not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return false
	if accept_synthetic_input:
		return false
	if not pad_connected():
		return true
	return not Input.get_connected_joypads().has(event.device)


## `Input.get_action_strength`, with phantom joypad values dropped.
static func action_strength(action: StringName) -> float:
	if _engine_path():
		return Input.get_action_strength(action)
	return _keyboard_strength(action)


## `Input.is_action_pressed`, with phantom joypad values dropped.
static func is_pressed(action: StringName) -> bool:
	return action_strength(action) > 0.5


## `Input.get_vector`, with phantom joypad values dropped.
static func get_vector(
	negative_x: StringName,
	positive_x: StringName,
	negative_y: StringName,
	positive_y: StringName,
) -> Vector2:
	if _engine_path():
		return Input.get_vector(negative_x, positive_x, negative_y, positive_y)
	var x := action_strength(positive_x) - action_strength(negative_x)
	var y := action_strength(positive_y) - action_strength(negative_y)
	return Vector2(x, y).limit_length(1.0)


## Strength of an action from its keyboard and mouse bindings only. Keyboard
## keys are binary, which matches the engine's own strength for non-analogue
## events, and the result is normalised by the vector helper for diagonals.
static func _keyboard_strength(action: StringName) -> float:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key := event as InputEventKey
			if key.physical_keycode != 0 and Input.is_physical_key_pressed(key.physical_keycode):
				return 1.0
			if key.keycode != 0 and Input.is_key_pressed(key.keycode):
				return 1.0
		elif event is InputEventMouseButton:
			var button := event as InputEventMouseButton
			if Input.is_mouse_button_pressed(button.button_index):
				return 1.0
	return 0.0
