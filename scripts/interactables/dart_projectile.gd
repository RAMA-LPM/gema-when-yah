class_name DartProjectile
extends Area2D
## Proyektil dart dari DartTurret: membunuh MC hidup, pecah di dinding/crate, dan opsional dapat ditahan EchoClone.

@export var speed: float = 110.0
@export var max_lifetime: float = 4.0
@export var blocked_by_echo: bool = true
@export var target_group: StringName = &"player"

var direction: Vector2 = Vector2.RIGHT
var _life_timer: float = 0.0
var _hit: bool = false


func _ready() -> void:
	add_to_group(&"echo_resettable")
	body_entered.connect(_on_body_entered)
	if direction != Vector2.ZERO:
		direction = direction.normalized()
		rotation = direction.angle()


func setup(move_dir: Vector2, move_speed: float, echo_blocks: bool = true) -> void:
	direction = move_dir.normalized() if move_dir != Vector2.ZERO else Vector2.RIGHT
	speed = move_speed
	blocked_by_echo = echo_blocks
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	if _hit:
		return
	global_position += direction * speed * delta
	_life_timer += delta
	if _life_timer >= max_lifetime:
		queue_free()


func reset_for_echo_loop() -> void:
	queue_free()


func _on_body_entered(body: Node2D) -> void:
	if _hit or not is_instance_valid(body) or body.is_queued_for_deletion():
		return

	if body.is_in_group(&"echo"):
		if blocked_by_echo:
			_despawn_with_spark(Color(0.45, 0.88, 1.0, 0.85))
		return

	if body.is_in_group(target_group):
		var recorder := _find_echo_recorder(body)
		if recorder != null:
			if recorder.is_invincible() or recorder.is_dead():
				return
			_hit = true
			recorder.die()
			queue_free()
			return
		if body.has_method(&"die"):
			_hit = true
			body.call(&"die")
			queue_free()
			return

	# Menabrak dinding TileMapLayer, FacilityCrate, atau BulkheadGate
	_despawn_with_spark(Color(1.0, 0.55, 0.30, 0.75))


func _despawn_with_spark(col: Color) -> void:
	_hit = true
	if is_inside_tree():
		EchoEffects.spawn_echo_pulse(self, global_position, col, 14.0, 0.22, 0.5)
	queue_free()


func _find_echo_recorder(body: Node) -> EchoRecorderComponent:
	for child in body.get_children():
		if child is EchoRecorderComponent:
			return child as EchoRecorderComponent
	return null
