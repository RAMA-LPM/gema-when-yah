class_name PortalGate
extends Area2D
## Modular portal gate unlocked when all linked InteractButtons are pressed.

signal opened
signal closed
signal portal_entered(body: Node2D)

@export var trigger_buttons: Array[InteractButton] = []
@export var start_open: bool = false
@export var actor_group: StringName = &"player"
@export var next_scene: PackedScene
@export_file("*.tscn") var next_scene_path: String = ""
@export var ending_id: StringName = &""
@export var use_fade_transition: bool = true

@export_group("Visuals")
@export var sprite: AnimatedSprite2D
@export var portal_light: PointLight2D
@export var closed_modulate: Color = Color(0.35, 0.35, 0.4, 0.45)
@export var open_modulate: Color = Color(1.0, 1.0, 1.0, 1.0)

var _is_open: bool = false
var _transitioning: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	for btn in trigger_buttons:
		if is_instance_valid(btn) and not btn.toggled.is_connected(_on_button_toggled):
			btn.toggled.connect(_on_button_toggled)

	_is_open = start_open or _all_buttons_pressed()
	_apply_open_visuals()


func is_open() -> bool:
	return _is_open


func _on_button_toggled(_pressed: bool) -> void:
	_set_open(_all_buttons_pressed())


func _all_buttons_pressed() -> bool:
	var has_valid := false
	for btn in trigger_buttons:
		if is_instance_valid(btn):
			has_valid = true
			if not btn.is_pressed():
				return false
	return has_valid


func _set_open(open_state: bool) -> void:
	if _is_open == open_state:
		return
	_is_open = open_state
	_apply_open_visuals()
	if _is_open:
		opened.emit()
		_check_overlapping_actors()
	else:
		closed.emit()


func _apply_open_visuals() -> void:
	if sprite != null:
		sprite.modulate = open_modulate if _is_open else closed_modulate
		if _is_open:
			sprite.play()
		else:
			sprite.pause()
	if portal_light != null:
		portal_light.enabled = _is_open


func _check_overlapping_actors() -> void:
	if not is_inside_tree():
		return
	for body in get_overlapping_bodies():
		if body is Node2D:
			_trigger_portal_entry(body)
			if _transitioning or not is_inside_tree():
				return


func _on_body_entered(body: Node2D) -> void:
	_trigger_portal_entry(body)


func _trigger_portal_entry(body: Node2D) -> void:
	if not _is_open or _transitioning:
		return
	if not is_instance_valid(body) or body.is_queued_for_deletion() or not body.is_in_group(actor_group) or body.is_in_group(&"echo"):
		return
	var has_packed := next_scene != null and next_scene.can_instantiate()
	var has_path := not next_scene_path.is_empty() and ResourceLoader.exists(next_scene_path)
	if has_packed or has_path:
		_transitioning = true
	portal_entered.emit(body)
	if not is_inside_tree():
		return
	var gm := get_node_or_null("/root/GameManager")
	if has_packed:
		if use_fade_transition and gm != null:
			gm.call_deferred(&"transition_to_packed", next_scene)
		else:
			get_tree().call_deferred("change_scene_to_packed", next_scene)
	elif has_path:
		if use_fade_transition and gm != null:
			gm.call_deferred(&"transition_to_scene", next_scene_path)
		else:
			get_tree().call_deferred("change_scene_to_file", next_scene_path)
