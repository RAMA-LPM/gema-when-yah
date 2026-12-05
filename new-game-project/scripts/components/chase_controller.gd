class_name ChaseController
extends Node
## Drives Mover4DirComponent toward a target node detected via Area2D or target group.

@export var mover: Mover4DirComponent
@export var detection_zone: Area2D
@export var target_group: StringName = &"player"
@export_range(0.0, 256.0, 1.0) var stop_distance: float = 14.0
@export var chase_always: bool = false

var _target: Node2D = null


func _ready() -> void:
	if mover == null:
		push_warning("ChaseController: 'mover' is not assigned in Inspector.")
	if detection_zone != null:
		detection_zone.body_entered.connect(_on_body_entered)
		detection_zone.body_exited.connect(_on_body_exited)


func _physics_process(_delta: float) -> void:
	if mover == null or mover.body == null:
		return

	var target := _resolve_target()
	if target == null:
		mover.set_move_direction(Vector2.ZERO)
		return

	var to_target := target.global_position - mover.body.global_position
	if to_target.length() <= stop_distance:
		mover.set_move_direction(Vector2.ZERO)
		return

	mover.set_move_direction(to_target.normalized())


func _is_valid_target(node: Node2D) -> bool:
	return is_instance_valid(node) and not node.is_queued_for_deletion() and node.is_in_group(target_group)


func _resolve_target() -> Node2D:
	if _is_valid_target(_target):
		if chase_always or (detection_zone != null and detection_zone.overlaps_body(_target)):
			return _target
	_target = null

	if chase_always:
		var first_target := get_tree().get_first_node_in_group(target_group)
		if first_target is Node2D and _is_valid_target(first_target):
			_target = first_target
		return _target

	if detection_zone == null:
		return null

	for body in detection_zone.get_overlapping_bodies():
		if body is Node2D and _is_valid_target(body):
			_target = body
			return _target

	return null


func _on_body_entered(body: Node2D) -> void:
	if not _is_valid_target(_target) and _is_valid_target(body):
		_target = body


func _on_body_exited(body: Node2D) -> void:
	if body == _target:
		_target = null
