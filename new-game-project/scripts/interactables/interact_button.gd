class_name InteractButton
extends Area2D
## Modular 2D button supporting interact-key press or step-on pressure activation.

signal pressed(button: InteractButton)
signal toggled(is_pressed: bool)

@export var actor_group: StringName = &"player"
@export var interact_action: StringName = &"interact"
@export var require_interact_key: bool = true
@export var stay_pressed: bool = true

@export_group("Visuals")
@export var sprite: Sprite2D
@export var prompt_node: CanvasItem
@export var indicator_light: PointLight2D
@export var unpressed_light_color: Color = Color(1.0, 0.25, 0.25, 1.0)
@export var pressed_light_color: Color = Color(0.25, 1.0, 0.45, 1.0)

var _pressed: bool = false
var _actors_inside: Array[Node2D] = []


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_sync_visuals()


func _unhandled_input(event: InputEvent) -> void:
	if not require_interact_key or _actors_inside.is_empty():
		return
	if _prune_invalid_actors():
		_update_prompt()
	if _actors_inside.is_empty() or (_pressed and stay_pressed):
		return
	if interact_action == &"" or not InputMap.has_action(interact_action):
		return
	if event.is_action_pressed(interact_action):
		set_pressed(true if stay_pressed else not _pressed)
		get_viewport().set_input_as_handled()


func set_pressed(value: bool) -> void:
	if _pressed == value:
		return
	_pressed = value
	_sync_visuals()
	if _pressed:
		pressed.emit(self)
	toggled.emit(_pressed)


func is_pressed() -> bool:
	return _pressed


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group(actor_group):
		return
	if not _actors_inside.has(body):
		_actors_inside.append(body)
	if not require_interact_key:
		set_pressed(true)
	else:
		_update_prompt()


func _on_body_exited(body: Node2D) -> void:
	_actors_inside.erase(body)
	_prune_invalid_actors()
	if not require_interact_key and not stay_pressed and _actors_inside.is_empty():
		set_pressed(false)
	else:
		_update_prompt()


func _prune_invalid_actors() -> bool:
	var before_count := _actors_inside.size()
	_actors_inside = _actors_inside.filter(
		func(n: Node2D) -> bool: return is_instance_valid(n) and not n.is_queued_for_deletion()
	)
	return _actors_inside.size() != before_count


func _sync_visuals() -> void:
	if sprite != null:
		sprite.frame = 1 if _pressed else 0
	if indicator_light != null:
		indicator_light.color = pressed_light_color if _pressed else unpressed_light_color
	_update_prompt()


func _update_prompt() -> void:
	if prompt_node == null:
		return
	prompt_node.visible = require_interact_key and not _actors_inside.is_empty() and not (_pressed and stay_pressed)
