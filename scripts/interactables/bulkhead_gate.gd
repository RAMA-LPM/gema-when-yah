class_name BulkheadGate
extends StaticBody2D
## Physical sliding bulkhead door that blocks passage and sightlines until linked triggers activate.

signal opened
signal closed

const DEFAULT_OPEN_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/05_Powerups_LevelUp/powerup_fx_unlock_01.wav")
const DEFAULT_CLOSE_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/10_Foley_Shields_Alarms/combat_fx_block_01.wav")

@export var trigger_buttons: Array[InteractButton] = []
@export var require_all: bool = true
@export var start_open: bool = false
@export var reset_on_echo_loop: bool = true

@export_group("Animation")
@export var slide_offset: Vector2 = Vector2(0.0, -14.0)
@export_range(0.05, 1.0, 0.02) var slide_duration: float = 0.22

@export_group("References")
@export var sprite: Sprite2D
@export var collider: CollisionShape2D
@export var occluder: LightOccluder2D
@export var gate_light: PointLight2D

@export_group("Audio")
@export var open_sfx: AudioStream = DEFAULT_OPEN_SFX
@export var close_sfx: AudioStream = DEFAULT_CLOSE_SFX

var _is_open: bool = false
var _closed_collision_layer: int = 1
var _closed_sprite_pos: Vector2 = Vector2.ZERO
var _closed_modulate: Color = Color(1.0, 1.0, 1.0, 1.0)
var _open_modulate: Color = Color(0.55, 0.95, 0.72, 0.42)
var _slide_tween: Tween


func _ready() -> void:
	add_to_group(&"bulkhead_gates")
	_closed_collision_layer = collision_layer
	if reset_on_echo_loop:
		add_to_group(&"echo_resettable")
	if sprite != null:
		_closed_sprite_pos = sprite.position
	for btn in trigger_buttons:
		if is_instance_valid(btn) and not btn.toggled.is_connected(_on_trigger_toggled):
			btn.toggled.connect(_on_trigger_toggled)

	_is_open = start_open or _evaluate_triggers()
	_apply_visuals_and_collision(false, true)


func is_open() -> bool:
	return _is_open


func contains_world_point(world_pos: Vector2) -> bool:
	if collider == null or collider.shape == null:
		return global_position.distance_to(world_pos) <= 8.0
	var local_pt := collider.to_local(world_pos)
	if collider.shape is RectangleShape2D:
		var half := (collider.shape as RectangleShape2D).size * 0.5
		return absf(local_pt.x) <= half.x + 0.5 and absf(local_pt.y) <= half.y + 0.5
	if collider.shape is CircleShape2D:
		var radius := (collider.shape as CircleShape2D).radius
		return local_pt.length() <= radius + 0.5
	return global_position.distance_to(world_pos) <= 8.0


func reset_for_echo_loop() -> void:
	if not reset_on_echo_loop:
		return
	_set_open(start_open or _evaluate_triggers(), false)


func _on_trigger_toggled(_pressed: bool) -> void:
	_set_open(_evaluate_triggers(), true)


func _evaluate_triggers() -> bool:
	if trigger_buttons.is_empty():
		return start_open
	var has_valid := false
	for btn in trigger_buttons:
		if not is_instance_valid(btn):
			continue
		has_valid = true
		if require_all and not btn.is_pressed():
			return false
		if not require_all and btn.is_pressed():
			return true
	return has_valid if require_all else false


func _set_open(open_state: bool, with_feedback: bool) -> void:
	if _is_open == open_state:
		return
	_is_open = open_state
	_apply_visuals_and_collision(with_feedback)

	if is_inside_tree():
		get_tree().call_group(&"navigation_agents", &"refresh_navigation_grid")
		if with_feedback:
			var sfx := open_sfx if _is_open else close_sfx
			EchoEffects.play_echo_sfx(self, global_position, sfx, -8.0, randf_range(0.96, 1.04))
			get_tree().call_group(&"game_camera", &"add_trauma", 0.14 if _is_open else 0.18)

	if _is_open:
		opened.emit()
	else:
		closed.emit()


func _apply_visuals_and_collision(animate: bool, immediate_physics: bool = false) -> void:
	if not _is_open and animate:
		_nudge_overlapping_players_out()
	if immediate_physics:
		collision_layer = 0 if _is_open else _closed_collision_layer
		if collider != null:
			collider.disabled = _is_open
	else:
		set_deferred(&"collision_layer", 0 if _is_open else _closed_collision_layer)
		if collider != null:
			collider.set_deferred(&"disabled", _is_open)
	if occluder != null:
		occluder.visible = not _is_open
	if gate_light != null:
		gate_light.color = Color(0.28, 0.92, 0.55, 1.0) if _is_open else Color(0.95, 0.22, 0.28, 1.0)
		gate_light.energy = 0.45 if _is_open else 0.38

	if sprite == null:
		return
	sprite.z_index = -1 if _is_open else 0
	var target_pos := _closed_sprite_pos + slide_offset if _is_open else _closed_sprite_pos
	var target_mod := _open_modulate if _is_open else _closed_modulate
	if _slide_tween != null and _slide_tween.is_valid():
		_slide_tween.kill()
	if not animate or not is_inside_tree():
		sprite.position = target_pos
		sprite.modulate = target_mod
		return

	_slide_tween = create_tween().set_parallel(true)
	_slide_tween.tween_property(sprite, "position", target_pos, slide_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide_tween.tween_property(sprite, "modulate", target_mod, slide_duration).set_ease(Tween.EASE_OUT)


func _nudge_overlapping_players_out() -> void:
	if not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group(&"player"):
		if not (node is CharacterBody2D) or node.is_in_group(&"echo"):
			continue
		var body := node as CharacterBody2D
		var delta := body.global_position - global_position
		if absf(delta.x) < 12.0 and absf(delta.y) < 12.0:
			var world_slide := global_transform.basis_xform(slide_offset)
			var push_dir := Vector2.RIGHT if delta.x >= 0.0 else Vector2.LEFT
			if absf(world_slide.x) > absf(world_slide.y):
				push_dir = Vector2.DOWN if delta.y >= 0.0 else Vector2.UP
			body.global_position += push_dir * 12.0
