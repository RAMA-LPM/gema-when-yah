class_name InteractButton
extends Area2D
## Modular 2D button supporting interact-key press or step-on pressure activation.

signal pressed(button: InteractButton)
signal toggled(is_pressed: bool)

@export var actor_group: StringName = &"player"
@export var interact_action: StringName = &"interact"
@export var require_interact_key: bool = true
@export var stay_pressed: bool = true
@export var reset_on_echo_loop: bool = true

@export_group("Visuals")
@export var sprite: Sprite2D
@export var prompt_node: CanvasItem
@export var prompt_key_label: String = "E"
@export var prompt_world_offset: Vector2 = Vector2(0.0, -16.0)
@export var step_hint_sprite: Sprite2D
@export var indicator_light: PointLight2D
@export var unpressed_light_color: Color = Color(1.0, 0.25, 0.25, 1.0)
@export var pressed_light_color: Color = Color(0.25, 1.0, 0.45, 1.0)

@export_group("Echo Effects")
@export var echo_enabled: bool = true
@export var echo_pulse_color: Color = Color(0.35, 0.95, 0.65, 0.92)
@export var release_pulse_color: Color = Color(1.0, 0.52, 0.22, 0.72)
@export var press_sfx: AudioStream

var _pressed: bool = false
var _actors_inside: Array[Node2D] = []
var _base_light_energy: float = 0.7
var _step_hint_base_pos: Vector2 = Vector2.ZERO
var _light_tween: Tween
var _hint_tween: Tween


func _ready() -> void:
	add_to_group(&"interact_button")
	if reset_on_echo_loop:
		add_to_group(&"echo_resettable")
	if sprite != null and sprite.material is ShaderMaterial and not sprite.material.resource_local_to_scene:
		sprite.material = (sprite.material as ShaderMaterial).duplicate()
	if indicator_light != null:
		_base_light_energy = indicator_light.energy
	if step_hint_sprite != null:
		_step_hint_base_pos = step_hint_sprite.position
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_sync_visuals()


func _exit_tree() -> void:
	if _light_tween != null and _light_tween.is_valid():
		_light_tween.kill()
	if _hint_tween != null and _hint_tween.is_valid():
		_hint_tween.kill()
	_clear_screen_prompt()


func _physics_process(_delta: float) -> void:
	if not require_interact_key and not stay_pressed and _pressed:
		if _prune_invalid_actors() and _actors_inside.is_empty():
			set_pressed(false)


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
		for actor in _actors_inside:
			if is_instance_valid(actor) and not actor.is_in_group(&"echo"):
				if interact_by_actor(actor):
					get_viewport().set_input_as_handled()
					return


func interact_by_actor(actor: Node2D) -> bool:
	if not is_instance_valid(actor):
		return false
	_prune_invalid_actors()
	if not _actors_inside.has(actor):
		return false
	if _pressed and stay_pressed:
		return false
	set_pressed(true if stay_pressed else not _pressed)
	return true


func set_pressed(value: bool, emit_echo_fx: bool = true) -> void:
	if _pressed == value:
		return
	_pressed = value
	_sync_visuals()
	if emit_echo_fx and echo_enabled:
		_play_echo_feedback(_pressed)
	if _pressed:
		pressed.emit(self)
	toggled.emit(_pressed)


func reset_for_echo_loop() -> void:
	if not reset_on_echo_loop:
		return
	_actors_inside.clear()
	set_pressed(false, false)


func is_pressed() -> bool:
	return _pressed


func _play_echo_feedback(is_pressed_state: bool) -> void:
	if not is_inside_tree():
		return
	if is_pressed_state:
		EchoEffects.spawn_button_echo(self, global_position, echo_pulse_color, press_sfx)
		_flare_indicator_light(maxf(_base_light_energy * 2.4, 1.8), 0.45)
	else:
		EchoEffects.spawn_echo_pulse(self, global_position, release_pulse_color, 30.0, 0.35, 0.85)
		_flare_indicator_light(maxf(_base_light_energy * 1.5, 1.1), 0.3)


func _flare_indicator_light(peak_energy: float, duration: float) -> void:
	if indicator_light == null:
		return
	if _light_tween != null and _light_tween.is_valid():
		_light_tween.kill()
	indicator_light.energy = peak_energy
	_light_tween = create_tween()
	_light_tween.tween_property(indicator_light, "energy", _base_light_energy, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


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
	if is_queued_for_deletion() or not is_inside_tree():
		return
	if not require_interact_key and not stay_pressed and _actors_inside.is_empty():
		set_pressed(false)
	else:
		_update_prompt()


func _prune_invalid_actors() -> bool:
	var before_count := _actors_inside.size()
	for i in range(_actors_inside.size() - 1, -1, -1):
		var actor: Variant = _actors_inside[i]
		if not is_instance_valid(actor) or (actor as Node).is_queued_for_deletion():
			_actors_inside.remove_at(i)
	return _actors_inside.size() != before_count


func _sync_visuals() -> void:
	if sprite != null:
		sprite.frame = 1 if _pressed else 0
		if sprite.material is ShaderMaterial:
			(sprite.material as ShaderMaterial).set_shader_parameter(&"is_active", 1.0 if _pressed else 0.0)
	if sprite != null and sprite.material is ShaderMaterial and not sprite.material.resource_local_to_scene:
		sprite.material = (sprite.material as ShaderMaterial).duplicate()
	if indicator_light != null:
		indicator_light.color = pressed_light_color if _pressed else unpressed_light_color
	_update_prompt()
	_update_step_hint()


func _update_step_hint() -> void:
	if step_hint_sprite == null:
		return
	var show_hint := not _pressed
	step_hint_sprite.visible = show_hint
	if not show_hint:
		if _hint_tween != null and _hint_tween.is_valid():
			_hint_tween.kill()
		step_hint_sprite.position = _step_hint_base_pos
		return
	if not is_inside_tree():
		return
	if _hint_tween != null and _hint_tween.is_valid():
		return
	step_hint_sprite.position = _step_hint_base_pos
	_hint_tween = create_tween().set_loops()
	_hint_tween.tween_property(step_hint_sprite, "position:y", _step_hint_base_pos.y - 2.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_hint_tween.tween_property(step_hint_sprite, "position:y", _step_hint_base_pos.y, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _update_prompt() -> void:
	var should_show := require_interact_key and _has_living_actor_inside() and not (_pressed and stay_pressed)
	if prompt_node != null:
		prompt_node.visible = should_show
	if not is_inside_tree():
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method(&"update_interact_prompt"):
		gm.call(&"update_interact_prompt", self, should_show, prompt_world_offset, prompt_key_label)


func _clear_screen_prompt() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method(&"clear_interact_prompt"):
		gm.call(&"clear_interact_prompt", self)


func _has_living_actor_inside() -> bool:
	for actor in _actors_inside:
		if is_instance_valid(actor) and not actor.is_in_group(&"echo"):
			return true
	return false
