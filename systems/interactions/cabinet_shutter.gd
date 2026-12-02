class_name CabinetShutter
extends Interactable
## Sliding cabinet cover. The panel owns the gating; this node just routes the
## prompt and the interaction to it.

@export var panel_path: NodePath

var _panel: BreakerPanel


func _ready() -> void:
	super()
	_panel = get_node_or_null(panel_path) as BreakerPanel
	if prompt_text == "INTERACT":
		prompt_text = "OPEN BREAKER CABINET"


func can_interact() -> bool:
	return super.can_interact() and _panel != null and not _panel.is_open() and _panel.can_unlock()


func interaction_prompt() -> String:
	if _panel == null:
		return "LOCKED"
	if _panel.is_open():
		return "CABINET OPEN"
	if not _panel.can_unlock():
		return _panel.locked_prompt()
	return prompt_text


func _on_interact(_actor: Node) -> bool:
	return _panel != null and _panel.open_cabinet()


func _on_denied(_actor: Node) -> void:
	if _panel != null:
		ProgressState.emit_notice(_panel.locked_prompt(), 3.5)
		AudioManager.play_ui(preload("res://assets/audio/ui_click.wav"), -10.0)
