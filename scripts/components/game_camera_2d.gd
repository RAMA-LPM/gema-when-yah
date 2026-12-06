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


func _exit_tree() -> void:
	if _zoom_tween != null and _zoom_tween.is_valid():
		_zoom_tween.kill()


func _ready() -> void:
	add_to_group(&"game_camera")
	_base_zoom = zoom


func get_base_zoom() -> Vector2:
	return _base_zoom


func focus_zoom(multiplier: float = 1.30, duration: float = 0.22) -> void:
	if _base_zoom == Vector2.ZERO:
		_base_zoom = zoom
	var target := _base_zoom * clampf(multiplier, 0.5, 2.5)
	if _zoom_tween != null and _zoom_tween.is_valid():
		_zoom_tween.kill()
	if duration <= 0.0 or not is_inside_tree():
		zoom = target
		return
	_zoom_tween = create_tween()
	_zoom_tween.set_ignore_time_scale(true)
	_zoom_tween.tween_property(self, "zoom", target, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func reset_focus_zoom(duration: float = 0.26) -> void:
	if _zoom_tween != null and _zoom_tween.is_valid():
		_zoom_tween.kill()
	if duration <= 0.0 or not is_inside_tree():
		zoom = _base_zoom
		return
	_zoom_tween = create_tween()
	_zoom_tween.set_ignore_time_scale(true)
	_zoom_tween.tween_property(self, "zoom", _base_zoom, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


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
