class_name SprintWindVfx
extends Node2D
## Spawns subtle, tapered wind streaks trailing behind the player while sprinting.

@export var input_controller: PlayerInputController
@export var body: CharacterBody2D
@export_range(0.02, 0.25, 0.01) var spawn_interval: float = 0.055
@export_range(0.08, 0.6, 0.02) var streak_lifetime: float = 0.22
@export_range(0.3, 2.0, 0.05) var streak_width: float = 0.85
@export var streak_color: Color = Color(0.76, 0.93, 1.0, 0.34)
@export var unshaded: bool = true

var _spawn_timer: float = 0.0
var _taper_curve: Curve
var _unshaded_mat: CanvasItemMaterial


func _ready() -> void:
	# Run after Mover4DirComponent (priority 1) so body.velocity is current on the first sprint frame.
	process_physics_priority = 2
	_resolve_dependencies()
	_build_visual_resources()


func _physics_process(delta: float) -> void:
	if input_controller == null or body == null:
		return
	if not input_controller.is_sprinting() or not body.visible:
		_spawn_timer = 0.0
		return

	var vel := body.velocity
	if vel.length_squared() < 1.0:
		return

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = spawn_interval
		spawn_wind_streak(vel.normalized())


func spawn_wind_streak(move_dir: Vector2) -> Line2D:
	if body == null or not is_inside_tree():
		return null
	var dir := move_dir.normalized() if move_dir.length_squared() > 0.0001 else Vector2.DOWN
	var perp := Vector2(-dir.y, dir.x)

	var line := Line2D.new()
	line.top_level = true
	line.z_index = 1
	line.width = streak_width
	line.width_curve = _taper_curve
	line.default_color = streak_color
	line.antialiased = false
	if unshaded and _unshaded_mat != null:
		line.material = _unshaded_mat

	var side_offset := randf_range(-6.5, 6.5)
	var back_offset := randf_range(2.0, 5.5)
	var streak_len := randf_range(7.0, 12.0)
	var curve_bump := randf_range(-1.2, 1.2)

	var origin := body.global_position + Vector2(0.0, 1.0) + perp * side_offset - dir * back_offset
	line.global_position = origin
	line.points = PackedVector2Array([
		Vector2.ZERO,
		-dir * (streak_len * 0.5) + perp * curve_bump,
		-dir * streak_len,
	])
	add_child(line)

	var drift := -dir * randf_range(5.0, 9.0)
	var tw := line.create_tween().set_parallel(true)
	tw.tween_property(line, "global_position", origin + drift, streak_lifetime).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(line, "modulate:a", 0.0, streak_lifetime).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(line.queue_free)
	return line


func _resolve_dependencies() -> void:
	var parent := get_parent()
	if body == null and parent is CharacterBody2D:
		body = parent as CharacterBody2D
	if input_controller == null and parent != null:
		for child in parent.get_children():
			if child is PlayerInputController:
				input_controller = child as PlayerInputController
				break


func _build_visual_resources() -> void:
	_taper_curve = Curve.new()
	_taper_curve.add_point(Vector2(0.0, 0.1))
	_taper_curve.add_point(Vector2(0.45, 1.0))
	_taper_curve.add_point(Vector2(1.0, 0.0))

	_unshaded_mat = CanvasItemMaterial.new()
	_unshaded_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
