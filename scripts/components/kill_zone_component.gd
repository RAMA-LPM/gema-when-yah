class_name KillZoneComponent
extends Area2D
## Kills living player bodies on contact by triggering their EchoRecorderComponent.

@export var target_group: StringName = &"player"
@export var ignore_group: StringName = &"echo"


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _physics_process(_delta: float) -> void:
	if not monitoring:
		return
	for body in get_overlapping_bodies():
		if body is Node2D:
			_try_kill_body(body as Node2D)


func _on_body_entered(body: Node2D) -> void:
	_try_kill_body(body)


func _try_kill_body(body: Node2D) -> void:
	if not is_instance_valid(body) or body.is_queued_for_deletion():
		return
	if not body.is_in_group(target_group):
		return
	if ignore_group != &"" and body.is_in_group(ignore_group):
		return

	var recorder := _find_echo_recorder(body)
	if recorder != null:
		if not recorder.is_invincible():
			recorder.die()
	elif body.has_method(&"die"):
		body.call(&"die")


func _find_echo_recorder(body: Node) -> EchoRecorderComponent:
	for child in body.get_children():
		if child is EchoRecorderComponent:
			return child as EchoRecorderComponent
	return null
