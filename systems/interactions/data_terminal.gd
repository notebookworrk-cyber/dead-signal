class_name DataTerminal
extends Interactable
## A readable terminal. Holding the interact key downloads a log into the field
## log and sets any flags the terminal carries (access codes, hints).

const AUDIO_TAG := preload("res://assets/audio/tag.wav")

@export var terminal_id: String = "terminal"
@export var log_title: String = "LOG"
@export_multiline var log_body: String = ""
## Flags set when the log is read; PackedStringArray keeps the .tscn readable.
@export var sets_flags: PackedStringArray = []
@export var archived_prompt: String = "LOG ARCHIVED"


func _ready() -> void:
	super()
	if prompt_text == "INTERACT":
		prompt_text = "READ TERMINAL"


func _can_interact() -> bool:
	return not ProgressState.has_log(terminal_id)


func interaction_prompt() -> String:
	if ProgressState.has_log(terminal_id):
		return archived_prompt
	if not can_interact():
		return blocked_prompt if not blocked_prompt.is_empty() else "LOCKED"
	return prompt_text


func _on_interact(_actor: Node) -> bool:
	if not ProgressState.add_log(terminal_id, log_title, log_body):
		return false
	for flag: String in sets_flags:
		ProgressState.set_flag(StringName(flag), true)
	AudioManager.play_ui(AUDIO_TAG, -4.0)
	return true


func _on_denied(_actor: Node) -> void:
	if not blocked_prompt.is_empty():
		ProgressState.emit_notice(blocked_prompt, 3.0)
	AudioManager.play_ui(AUDIO_TAG, -10.0)
