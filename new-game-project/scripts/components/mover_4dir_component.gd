class_name Mover4DirComponent
extends Node
## Reusable 4-directional CharacterBody2D movement and AnimatedSprite2D driver.

const _AXIS_HYSTERESIS := 0.01

@export var body: CharacterBody2D
@export var sprite: AnimatedSprite2D
@export_range(0.0, 1000.0, 1.0) var move_speed: float = 80.0
@export var initial_direction: Vector2 = Vector2.DOWN

@export_group("Animation")
@export var walk_prefix: String = "walk_"
@export var idle_prefix: String = "idle_"
@export var dir_up: String = "up"
@export var dir_down: String = "down"
@export var dir_left: String = "left"
@export var dir_right: String = "right"

var _move_direction: Vector2 = Vector2.ZERO
var _facing_dir: String = ""


func _ready() -> void:
	# Run after input/AI controllers (default priority 0) so movement & animation have zero 1-frame lag.
	process_physics_priority = 1
	if body == null:
		push_warning("Mover4DirComponent: 'body' is not assigned in Inspector.")
	_facing_dir = _resolve_facing(initial_direction if initial_direction != Vector2.ZERO else Vector2.DOWN)
	_update_animation(false)


func _physics_process(_delta: float) -> void:
	if body == null:
		return

	var is_moving := _move_direction != Vector2.ZERO
	if is_moving:
		_facing_dir = _resolve_facing(_move_direction)

	body.velocity = _move_direction * move_speed
	body.move_and_slide()
	_update_animation(is_moving)


func set_move_direction(direction: Vector2) -> void:
	if direction.length_squared() < 0.0001:
		_move_direction = Vector2.ZERO
		return
	_move_direction = direction.normalized() if direction.length_squared() > 1.0 else direction


func get_facing_name() -> StringName:
	return StringName(_facing_dir)


func _resolve_facing(dir: Vector2) -> String:
	var ax := absf(dir.x)
	var ay := absf(dir.y)
	if ax > ay + _AXIS_HYSTERESIS:
		return dir_right if dir.x > 0.0 else dir_left
	if ay > ax + _AXIS_HYSTERESIS:
		return dir_down if dir.y > 0.0 else dir_up
	if _facing_dir == dir_left or _facing_dir == dir_right:
		return dir_right if dir.x >= 0.0 else dir_left
	return dir_down if dir.y >= 0.0 else dir_up


func _update_animation(is_moving: bool) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	var anim_name := StringName((walk_prefix if is_moving else idle_prefix) + _facing_dir)
	if not sprite.sprite_frames.has_animation(anim_name):
		return
	if sprite.animation != anim_name or not sprite.is_playing():
		sprite.play(anim_name)
