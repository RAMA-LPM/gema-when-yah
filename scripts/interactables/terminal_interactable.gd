class_name TerminalInteractable
extends InteractButton
## Facility control terminal emitting narrative logs and optionally unlocking gates.

signal log_triggered(log_text: String)

@export_multiline var log_lines: PackedStringArray = PackedStringArray([
	"[TERMINAL // ECHO_01] Rekonstruksi memori stabil."
])
@export var log_duration: float = 4.2
@export var allow_reread: bool = true


func interact_by_actor(actor: Node2D) -> bool:
	if not is_instance_valid(actor) or actor.is_in_group(&"echo"):
		return false
	_prune_invalid_actors()
	if not _actors_inside.has(actor):
		return false

	_emit_log_toast()

	if _pressed and stay_pressed:
		return allow_reread
	set_pressed(true if stay_pressed else not _pressed)
	return true


func _emit_log_toast() -> void:
	if log_lines.is_empty():
		return
	var message := " ".join(log_lines)
	log_triggered.emit(message)
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.call(&"request_toast", message, log_duration)
