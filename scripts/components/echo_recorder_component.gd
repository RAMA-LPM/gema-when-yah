class_name EchoRecorderComponent
extends Node
## Records a player's movement and button interactions, triggering death echo bursts and spawning EchoClones.

signal died(death_position: Vector2)
signal respawned(spawn_position: Vector2)
signal echo_spawned(echo: EchoClone)
signal invincibility_started(duration: float)
signal invincibility_ended

const DEFAULT_ECHO_SCENE := preload("res://scenes/characters/echo_clone.tscn")

@export var body: CharacterBody2D
@export var sprite: AnimatedSprite2D
@export var disable_nodes_on_death: Array[Node] = []
@export var echo_scene: PackedScene
@export var interact_action: StringName = &"interact"
@export var self_sacrifice_action: StringName = &"sacrifice"
@export var allow_self_sacrifice: bool = true
@export_range(1, 10, 1) var max_echoes: int = 1
@export var loop_echoes: bool = true
@export var reset_world_on_death: bool = true
@export var spawn_node_name: StringName = &"Spawn"
@export_range(0.0, 2.0, 0.05) var respawn_delay: float = 0.35
@export_range(0.0, 10.0, 0.1) var respawn_invincibility_duration: float = 2.0
@export var death_sfx: AudioStream

var _recording: Array[Dictionary] = []
var _active_echoes: Array[EchoClone] = []
var _interact_queued: bool = false
var _is_dead: bool = false
var _invincible_timer: float = 0.0
var _base_sprite_modulate: Color = Color.WHITE
var _spawn_position: Vector2 = Vector2.ZERO


func _ready() -> void:
	EchoEffects.ensure_echo_bus()
	if sprite != null:
		_base_sprite_modulate = sprite.modulate
	if body == null:
		push_warning("EchoRecorderComponent: 'body' is not assigned in Inspector.")
		return

	_spawn_position = _resolve_spawn_position()


func _input(event: InputEvent) -> void:
	if _is_dead or interact_action == &"" or not InputMap.has_action(interact_action):
		return
	if event.is_action_pressed(interact_action):
		_interact_queued = true


func _unhandled_input(event: InputEvent) -> void:
	if _is_dead or not allow_self_sacrifice:
		return
	if _is_sacrifice_pressed(event):
		get_viewport().set_input_as_handled()
		die(true)


func _physics_process(delta: float) -> void:
	if body == null or _is_dead:
		return

	_update_invincibility(delta)

	_recording.append({
		"pos": body.global_position,
		"anim": sprite.animation if sprite != null else &"idle_down",
		"frame": sprite.frame if sprite != null else 0,
		"interact": _interact_queued,
	})
	_interact_queued = false


func is_dead() -> bool:
	return _is_dead


func is_invincible() -> bool:
	return _invincible_timer > 0.0


func die(bypass_invincibility: bool = false) -> void:
	if _is_dead or (not bypass_invincibility and is_invincible()) or body == null or not is_inside_tree():
		return

	_is_dead = true
	_clear_invincibility(false)
	var death_pos := body.global_position
	var recorded_attempt := _recording.duplicate()
	_recording.clear()
	_interact_queued = false

	_set_player_active(false)

	var frames := sprite.sprite_frames if sprite != null else null
	var anim := sprite.animation if sprite != null else &"idle_down"
	var frame_idx := sprite.frame if sprite != null else 0
	EchoEffects.spawn_death_echo_burst(body, death_pos, frames, anim, frame_idx, death_sfx)
	died.emit(death_pos)

	if respawn_delay > 0.0:
		await get_tree().create_timer(respawn_delay).timeout
	if not is_instance_valid(self) or not is_inside_tree() or not is_instance_valid(body):
		return

	if reset_world_on_death:
		_reset_world_for_echo_loop()

	_spawn_echo_from_attempt(recorded_attempt, frames)
	_restart_all_echoes()

	body.global_position = _spawn_position
	_set_player_active(true)
	EchoEffects.spawn_echo_pulse(body, _spawn_position, Color(0.55, 0.92, 1.0, 0.72), 38.0, 0.45, 0.95)
	_is_dead = false
	_start_respawn_invincibility()
	respawned.emit(_spawn_position)


func _start_respawn_invincibility() -> void:
	if respawn_invincibility_duration <= 0.0:
		return
	_invincible_timer = respawn_invincibility_duration
	invincibility_started.emit(_invincible_timer)


func _update_invincibility(delta: float) -> void:
	if _invincible_timer <= 0.0:
		return
	_invincible_timer = maxf(0.0, _invincible_timer - delta)
	if _invincible_timer <= 0.0:
		_clear_invincibility(true)
		return
	if sprite != null:
		var blink_alpha := 0.4 + 0.6 * absf(sin(_invincible_timer * 15.0))
		sprite.modulate = Color(
			_base_sprite_modulate.r * 0.72,
			_base_sprite_modulate.g * 0.95,
			_base_sprite_modulate.b,
			_base_sprite_modulate.a * blink_alpha
		)


func _clear_invincibility(emit_signal_if_active: bool) -> void:
	var was_active := _invincible_timer > 0.0
	_invincible_timer = 0.0
	if sprite != null:
		sprite.modulate = _base_sprite_modulate
	if emit_signal_if_active and was_active:
		invincibility_ended.emit()


func _resolve_spawn_position() -> Vector2:
	if spawn_node_name != &"":
		var scene_root := get_tree().current_scene
		if scene_root != null:
			var spawn_node := scene_root.find_child(String(spawn_node_name), true, false)
			if spawn_node is Node2D:
				return (spawn_node as Node2D).global_position
		var parent_node := body.get_parent()
		if parent_node != null:
			var spawn_node := parent_node.find_child(String(spawn_node_name), true, false)
			if spawn_node is Node2D:
				return (spawn_node as Node2D).global_position
	return body.global_position


func _set_player_active(active: bool) -> void:
	body.visible = active
	body.velocity = Vector2.ZERO
	if active:
		if not body.is_in_group(&"player"):
			body.add_to_group(&"player")
	else:
		if body.is_in_group(&"player"):
			body.remove_from_group(&"player")

	for node in disable_nodes_on_death:
		if is_instance_valid(node):
			node.set_physics_process(active)


func _is_sacrifice_pressed(event: InputEvent) -> bool:
	if self_sacrifice_action != &"" and InputMap.has_action(self_sacrifice_action):
		return event.is_action_pressed(self_sacrifice_action) and not event.is_echo()
	if event is InputEventKey:
		var key_event := event as InputEventKey
		return key_event.pressed and not key_event.echo and key_event.physical_keycode == KEY_Q
	return false


func _spawn_echo_from_attempt(attempt: Array[Dictionary], frames: SpriteFrames) -> void:
	if attempt.is_empty():
		return

	_prune_invalid_echoes()
	while _active_echoes.size() >= max_echoes:
		var oldest := _active_echoes.pop_front() as EchoClone
		if is_instance_valid(oldest):
			oldest.queue_free()

	var scene_to_spawn := echo_scene if echo_scene != null else DEFAULT_ECHO_SCENE
	if scene_to_spawn == null:
		return
	var echo := scene_to_spawn.instantiate() as EchoClone
	if echo == null:
		return

	var parent_node := get_tree().current_scene if get_tree().current_scene != null else body.get_parent()
	if parent_node == null:
		echo.queue_free()
		return

	parent_node.add_child(echo)
	echo.setup(attempt, frames, loop_echoes)
	_active_echoes.append(echo)
	echo_spawned.emit(echo)


func _restart_all_echoes() -> void:
	_prune_invalid_echoes()
	for echo in _active_echoes:
		echo.restart_replay()


func _prune_invalid_echoes() -> void:
	_active_echoes = _active_echoes.filter(
		func(e: EchoClone) -> bool: return is_instance_valid(e) and not e.is_queued_for_deletion()
	)


func _reset_world_for_echo_loop() -> void:
	for node in get_tree().get_nodes_in_group(&"echo_resettable"):
		if is_instance_valid(node) and node.has_method(&"reset_for_echo_loop"):
			node.call(&"reset_for_echo_loop")
