class_name GameCamera2D
extends Camera2D
## Camera2D with decaying trauma-based screen shake that respects GameManager accessibility settings.

@export_group("Screen Shake")
@export_range(0.1, 5.0, 0.1) var trauma_decay: float = 1.6
@export var max_offset: Vector2 = Vector2(7.0, 5.0)
@export_range(0.0, 0.25, 0.01) var max_roll_rad: float = 0.03

var _trauma: float = 0.0
var _sample_time: float = 0.0
var _base_zoom: Vector2 = Vector2.ONE
var _zoom_tween: Tween
var _pre_focus_position: Vector2 = Vector2.ZERO
var _has_focus_pan: bool = false


func _exit_tree() -> void:
	if _zoom_tween != null and _zoom_tween.is_valid():
		_zoom_tween.kill()


func _ready() -> void:
	add_to_group(&"game_camera")
	_base_zoom = zoom


func get_base_zoom() -> Vector2:
	return _base_zoom


## Zooms camera toward base * multiplier and pans to focus_world_pos if camera is detached from player.
func focus_zoom(multiplier: float = 1.30, duration: float = 0.22, focus_world_pos: Variant = null) -> void:
	if _base_zoom == Vector2.ZERO:
		_base_zoom = zoom
	var target_zoom: Vector2 = _base_zoom * clampf(multiplier, 0.5, 2.5)
	var target_world: Variant = _resolve_focus_target_world_pos(focus_world_pos)
	var should_pan: bool = target_world is Vector2 and is_inside_tree() and global_position.distance_to(target_world as Vector2) > 1.0
	if should_pan and not _has_focus_pan:
		_pre_focus_position = position
		_has_focus_pan = true

	if _zoom_tween != null and _zoom_tween.is_valid():
		_zoom_tween.kill()
	if duration <= 0.0 or not is_inside_tree():
		zoom = target_zoom
		if should_pan:
			global_position = target_world as Vector2
		return

	_zoom_tween = create_tween().set_parallel(true)
	_zoom_tween.set_ignore_time_scale(true)
	_zoom_tween.tween_property(self, "zoom", target_zoom, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if should_pan:
		_zoom_tween.tween_property(self, "global_position", target_world as Vector2, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Restores base zoom and returns any temporary focus pan back to the camera's prior position.
func reset_focus_zoom(duration: float = 0.26) -> void:
	if _zoom_tween != null and _zoom_tween.is_valid():
		_zoom_tween.kill()
	var restore_pan: bool = _has_focus_pan
	var restore_pos: Vector2 = _pre_focus_position
	if duration <= 0.0 or not is_inside_tree():
		zoom = _base_zoom
		if restore_pan:
			position = restore_pos
			_has_focus_pan = false
		return

	_zoom_tween = create_tween().set_parallel(true)
	_zoom_tween.set_ignore_time_scale(true)
	_zoom_tween.tween_property(self, "zoom", _base_zoom, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if restore_pan:
		_zoom_tween.tween_property(self, "position", restore_pos, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_zoom_tween.chain().tween_callback(func() -> void:
			_has_focus_pan = false
		)


func _resolve_focus_target_world_pos(explicit_pos: Variant) -> Variant:
	if explicit_pos is Vector2:
		return explicit_pos
	if not is_inside_tree():
		return null
	var tree := get_tree()
	if tree == null:
		return null
	var player := tree.get_first_node_in_group(&"player") as Node2D
	if player != null and is_instance_valid(player):
		return player.global_position
	return null


func add_trauma(amount: float) -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and bool(gm.get("reduce_screen_shake")):
		return
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func get_trauma() -> float:
	return _trauma


func _process(delta: float) -> void:
	if _trauma <= 0.0:
		if offset != Vector2.ZERO:
			offset = Vector2.ZERO
		if not is_zero_approx(rotation):
			rotation = 0.0
		return

	_trauma = maxf(0.0, _trauma - trauma_decay * delta)
	if _trauma <= 0.0:
		offset = Vector2.ZERO
		rotation = 0.0
		return

	var shake := _trauma * _trauma
	_sample_time += delta * 34.0
	offset = Vector2(
		max_offset.x * shake * sin(_sample_time * 1.7),
		max_offset.y * shake * sin(_sample_time * 2.3)
	)
	rotation = max_roll_rad * shake * sin(_sample_time * 1.1)
