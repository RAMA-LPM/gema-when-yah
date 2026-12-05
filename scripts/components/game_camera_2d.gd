class_name GameCamera2D
extends Camera2D
## Camera2D with decaying trauma-based screen shake that respects GameManager accessibility settings.

@export_group("Screen Shake")
@export_range(0.1, 5.0, 0.1) var trauma_decay: float = 1.6
@export var max_offset: Vector2 = Vector2(7.0, 5.0)
@export_range(0.0, 0.25, 0.01) var max_roll_rad: float = 0.03

var _trauma: float = 0.0
var _sample_time: float = 0.0


func _ready() -> void:
	add_to_group(&"game_camera")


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
