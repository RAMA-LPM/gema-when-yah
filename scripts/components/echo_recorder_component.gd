class_name EchoRecorderComponent
extends Node
## Records a player's movement and button interactions, triggering death echo bursts and spawning EchoClones.

signal died(death_position: Vector2)
signal respawned(spawn_position: Vector2)
signal echo_spawned(echo: EchoClone)
signal echo_count_changed(active_count: int, max_count: int)
signal cycle_incremented(cycle_count: int)
signal invincibility_started(duration: float)
signal invincibility_ended
signal echo_cooldown_started(duration: float)
signal echo_cooldown_updated(remaining: float, duration: float)
signal echo_cooldown_finished
signal sacrifice_blocked_by_cooldown(remaining: float)

const DEFAULT_ECHO_SCENE := preload("res://scenes/characters/echo_clone.tscn")
const DEFAULT_BLOCKED_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/10_Foley_Shields_Alarms/combat_fx_block_01.wav")

@export var body: CharacterBody2D
@export var sprite: AnimatedSprite2D
@export var disable_nodes_on_death: Array[Node] = []
@export var echo_scene: PackedScene
@export var interact_action: StringName = &"interact"
@export var self_sacrifice_action: StringName = &"sacrifice"
@export var allow_self_sacrifice: bool = true
@export_range(1, 10, 1) var max_echoes: int = 1
@export var echo_replay_mode: EchoClone.ReplayMode = EchoClone.ReplayMode.HOLD_FINAL
@export_range(0.0, 60.0, 0.5) var echo_hold_duration: float = 5.0
@export var reset_world_on_death: bool = true
@export var spawn_node_name: StringName = &"Spawn"
@export_range(0.0, 2.0, 0.05) var respawn_delay: float = 0.35
@export_range(0.0, 10.0, 0.1) var respawn_invincibility_duration: float = 2.0
@export var play_hazard_death_effects: bool = true
@export var death_sfx: AudioStream

@export_group("Echo Cooldown")
@export_range(0.0, 30.0, 0.5) var echo_cooldown_duration: float = 3.0
@export var clear_existing_echoes_on_cooldown_death: bool = true
@export var cooldown_blocked_sfx: AudioStream = DEFAULT_BLOCKED_SFX

@export_group("Suicide Animation")
@export var suicide_anim_prefix: String = "shoot_"
@export_range(0, 32, 1) var suicide_shot_frame: int = 3
@export var idle_anim_prefix: String = "idle_"
@export var suicide_flesh_explosion_sfx: AudioStream = EchoEffects.DEFAULT_SUICIDE_FLESH_SFX

@export_group("Suicide Drama")
@export var suicide_slowmo_enabled: bool = true
@export_range(0.1, 1.0, 0.05) var suicide_slowmo_scale: float = 0.35
@export_range(0.1, 1.0, 0.05) var suicide_followthrough_scale: float = 0.55
@export_range(1.0, 2.5, 0.05) var suicide_camera_zoom_multiplier: float = 1.50
@export_range(0.05, 0.6, 0.02) var suicide_zoom_in_duration: float = 0.22
@export_range(0.05, 0.6, 0.02) var suicide_zoom_out_duration: float = 0.26

@export_group("Spawn Effect")
@export var play_initial_spawn_effect: bool = true
@export var play_respawn_effect: bool = true
@export_range(0.1, 1.5, 0.05) var spawn_effect_duration: float = 0.42
@export var spawn_sfx: AudioStream = EchoEffects.DEFAULT_DEATH_SFX
@export var spawn_primary_color: Color = Color(0.35, 0.90, 0.95, 1.0)
@export var spawn_secondary_color: Color = Color(0.784, 0.616, 0.329, 1.0)

var _recording: Array[Dictionary] = []
var _active_echoes: Array[EchoClone] = []
var _interact_queued: bool = false
var _is_dead: bool = false
var _invincible_timer: float = 0.0
var _cooldown_timer: float = 0.0
var _cycle_count: int = 0
var _base_sprite_modulate: Color = Color.WHITE
var _spawn_position: Vector2 = Vector2.ZERO
var _blocked_tween: Tween
var _spawn_tween: Tween
var _waiting_for_reveal: bool = false
var _suicide_drama_active: bool = false


func _exit_tree() -> void:
	if _blocked_tween != null and _blocked_tween.is_valid():
		_blocked_tween.kill()
	cancel_spawn_effect()
	_end_suicide_drama(true)


func _ready() -> void:
	EchoEffects.ensure_echo_bus()
	if sprite != null:
		_base_sprite_modulate = sprite.modulate
		EchoEffects.cache_spawn_sprite_state(sprite)
	if body == null:
		push_warning("EchoRecorderComponent: 'body' is not assigned in Inspector.")
		return

	_spawn_position = _resolve_spawn_position()
	call_deferred("_emit_echo_status")
	if play_initial_spawn_effect:
		_schedule_initial_spawn_effect()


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
		if is_on_cooldown():
			_notify_cooldown_blocked()
			return
		die(true)


func _physics_process(delta: float) -> void:
	_update_cooldown(delta)
	if _waiting_for_reveal:
		var gm := get_node_or_null("/root/GameManager")
		if gm == null or not gm.has_method(&"is_transitioning") or not bool(gm.call(&"is_transitioning")):
			_on_scene_reveal_started("")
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


func get_spawn_position() -> Vector2:
	return _spawn_position


func set_spawn_position(new_pos: Vector2, reset_recording: bool = true, clear_existing_echoes: bool = true) -> void:
	_spawn_position = new_pos
	if reset_recording:
		_recording.clear()
		_interact_queued = false
	if clear_existing_echoes:
		clear_echoes()


func is_on_cooldown() -> bool:
	return _cooldown_timer > 0.0


func get_cooldown_remaining() -> float:
	return _cooldown_timer


func get_cooldown_duration() -> float:
	return echo_cooldown_duration


func reset_cooldown() -> void:
	if _cooldown_timer <= 0.0:
		return
	_cooldown_timer = 0.0
	echo_cooldown_updated.emit(0.0, echo_cooldown_duration)
	echo_cooldown_finished.emit()


func get_active_echo_count() -> int:
	_prune_invalid_echoes()
	return _active_echoes.size()


func get_cycle_count() -> int:
	return _cycle_count


func clear_echoes() -> void:
	for echo in _active_echoes:
		if is_instance_valid(echo):
			echo.queue_free()
	_active_echoes.clear()
	_emit_echo_status()


func die(bypass_invincibility: bool = false) -> void:
	var died_during_cooldown := is_on_cooldown()
	if bypass_invincibility and died_during_cooldown:
		_notify_cooldown_blocked()
		return
	if _is_dead or (not bypass_invincibility and is_invincible()) or body == null or not is_inside_tree():
		return

	cancel_spawn_effect()
	_is_dead = true
	if _blocked_tween != null and _blocked_tween.is_valid():
		_blocked_tween.kill()
	_clear_invincibility(false)
	var death_pos := body.global_position
	var recorded_attempt := _recording.duplicate()
	_recording.clear()
	_interact_queued = false

	var frames: SpriteFrames = sprite.sprite_frames if sprite != null else null
	var anim := sprite.animation if sprite != null else &"idle_down"
	var frame_idx := sprite.frame if sprite != null else 0
	var facing := _resolve_facing_suffix(anim)
	var shoot_anim := StringName(suicide_anim_prefix + facing) if not suicide_anim_prefix.is_empty() else &""
	var has_shoot_anim := (
		bypass_invincibility
		and sprite != null
		and frames != null
		and shoot_anim != &""
		and frames.has_animation(shoot_anim)
	)

	var gm := get_node_or_null("/root/GameManager")
	if gm != null and not bypass_invincibility:
		gm.call(&"register_player_death")

	if has_shoot_anim and respawn_delay > 0.0:
		_set_player_active(false, true)
		died.emit(death_pos)
		_begin_suicide_drama(death_pos)
		var played_ok: bool = await _play_suicide_shoot_sequence(death_pos, frames, shoot_anim)
		if not is_instance_valid(self) or not is_inside_tree() or not is_instance_valid(body):
			_end_suicide_drama(true)
			return
		if played_ok:
			var last_frame := maxi(0, frames.get_frame_count(shoot_anim) - 1)
			EchoEffects.spawn_suicide_corpse_dissolve(body, death_pos, frames, shoot_anim, last_frame)
		body.visible = false
		_restore_idle_pose(facing)
		_end_suicide_drama(false)
	else:
		_set_player_active(false)
		if bypass_invincibility:
			get_tree().call_group(&"game_camera", &"add_trauma", 0.36)
			EchoEffects.hit_stop(body, 0.06, 0.06)
			EchoEffects.spawn_suicide_echo_burst(
				body,
				death_pos,
				frames,
				anim,
				frame_idx,
				death_sfx,
				suicide_anim_prefix,
				suicide_shot_frame,
				suicide_flesh_explosion_sfx
			)
		elif play_hazard_death_effects:
			get_tree().call_group(&"game_camera", &"add_trauma", 0.48)
			EchoEffects.hit_stop(body, 0.05, 0.08)
			EchoEffects.spawn_death_echo_burst(body, death_pos, frames, anim, frame_idx, death_sfx, false)
		died.emit(death_pos)

		if respawn_delay > 0.0:
			await get_tree().create_timer(respawn_delay).timeout
		if not is_instance_valid(self) or not is_inside_tree() or not is_instance_valid(body):
			return

	if reset_world_on_death:
		_reset_world_for_echo_loop()

	if died_during_cooldown:
		if clear_existing_echoes_on_cooldown_death:
			clear_echoes()
	else:
		var spawned_echo := _spawn_echo_from_attempt(recorded_attempt, frames)
		_restart_all_echoes()
		if spawned_echo != null:
			_start_echo_cooldown()
	_cycle_count += 1
	cycle_incremented.emit(_cycle_count)
	_emit_echo_status()

	body.global_position = _spawn_position
	_set_player_active(true)
	play_spawn_effect(true)
	_is_dead = false
	_start_respawn_invincibility()
	respawned.emit(_spawn_position)


## Triggers the portal materialization spawn effect at the player's current position.
func play_spawn_effect(is_respawn: bool) -> void:
	cancel_spawn_effect()
	if body == null or not is_inside_tree():
		return
	var pos: Vector2 = body.global_position
	var should_emerge: bool = play_respawn_effect if is_respawn else play_initial_spawn_effect
	if not should_emerge:
		if sprite != null:
			sprite.visible = true
		if is_respawn:
			EchoEffects.spawn_echo_pulse(body, pos, Color(0.55, 0.92, 1.0, 0.72), 38.0, 0.45, 0.95)
		return
	_spawn_tween = EchoEffects.spawn_portal_emerge(
		body,
		sprite,
		pos,
		spawn_primary_color,
		spawn_secondary_color,
		spawn_effect_duration,
		spawn_sfx,
		true
	)


func _schedule_initial_spawn_effect() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method(&"is_transitioning") and bool(gm.call(&"is_transitioning")) and gm.has_signal(&"scene_reveal_started"):
		_waiting_for_reveal = true
		if sprite != null:
			sprite.visible = false
		if not gm.scene_reveal_started.is_connected(_on_scene_reveal_started):
			gm.scene_reveal_started.connect(_on_scene_reveal_started, CONNECT_ONE_SHOT)
		return
	call_deferred(&"_trigger_initial_spawn_effect")


func _on_scene_reveal_started(_scene_path: String) -> void:
	if not _waiting_for_reveal:
		return
	_waiting_for_reveal = false
	if _is_dead or not is_inside_tree() or body == null:
		return
	play_spawn_effect(false)


func _trigger_initial_spawn_effect() -> void:
	if _is_dead or not is_inside_tree() or body == null or not body.visible:
		return
	play_spawn_effect(false)


## Stops any pending or running spawn effect and restores the sprite to rest state.
func cancel_spawn_effect() -> void:
	if _waiting_for_reveal:
		_waiting_for_reveal = false
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and gm.has_signal(&"scene_reveal_started") and gm.scene_reveal_started.is_connected(_on_scene_reveal_started):
			gm.scene_reveal_started.disconnect(_on_scene_reveal_started)
	if _spawn_tween != null and _spawn_tween.is_valid():
		_spawn_tween.kill()
	_spawn_tween = null
	if sprite != null:
		EchoEffects.restore_spawn_sprite_state(sprite)


func _start_respawn_invincibility() -> void:
	if respawn_invincibility_duration <= 0.0:
		return
	_invincible_timer = respawn_invincibility_duration
	invincibility_started.emit(_invincible_timer)


func _start_echo_cooldown() -> void:
	if echo_cooldown_duration <= 0.0:
		return
	_cooldown_timer = echo_cooldown_duration
	echo_cooldown_started.emit(echo_cooldown_duration)
	echo_cooldown_updated.emit(_cooldown_timer, echo_cooldown_duration)


func _update_cooldown(delta: float) -> void:
	if _cooldown_timer <= 0.0:
		return
	_cooldown_timer = maxf(0.0, _cooldown_timer - delta)
	echo_cooldown_updated.emit(_cooldown_timer, echo_cooldown_duration)
	if _cooldown_timer <= 0.0:
		echo_cooldown_finished.emit()


func _notify_cooldown_blocked() -> void:
	if is_inside_tree() and cooldown_blocked_sfx != null:
		EchoEffects.play_ui_sfx(self, cooldown_blocked_sfx, -8.0, 0.85)
	if sprite != null and is_inside_tree() and not is_invincible():
		if _blocked_tween != null and _blocked_tween.is_valid():
			_blocked_tween.kill()
		sprite.modulate = Color(1.0, 0.45, 0.38, 1.0)
		_blocked_tween = create_tween()
		_blocked_tween.tween_property(sprite, "modulate", _base_sprite_modulate, 0.16).set_ease(Tween.EASE_OUT)
	sacrifice_blocked_by_cooldown.emit(_cooldown_timer)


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


func _set_player_active(active: bool, keep_visible: bool = false) -> void:
	body.visible = active or keep_visible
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


func _resolve_facing_suffix(anim_name: StringName) -> String:
	var suffix := EchoEffects.resolve_facing_suffix(anim_name, "")
	if not suffix.is_empty():
		return suffix
	if body != null:
		for child in body.get_children():
			if child is Mover4DirComponent:
				var mover_dir := String((child as Mover4DirComponent).get_facing_name())
				if not mover_dir.is_empty():
					return mover_dir
	return "down"


func _restore_idle_pose(facing: String) -> void:
	if sprite == null or not is_instance_valid(sprite) or sprite.sprite_frames == null:
		return
	sprite.speed_scale = 1.0
	var idle_anim := StringName(idle_anim_prefix + facing)
	if sprite.sprite_frames.has_animation(idle_anim):
		sprite.play(idle_anim)


func _begin_suicide_drama(focus_pos: Variant = null) -> void:
	if not suicide_slowmo_enabled or not is_inside_tree():
		return
	_suicide_drama_active = true
	Engine.time_scale = clampf(suicide_slowmo_scale, 0.1, 1.0)
	if suicide_camera_zoom_multiplier > 1.001:
		get_tree().call_group(&"game_camera", &"focus_zoom", suicide_camera_zoom_multiplier, suicide_zoom_in_duration, focus_pos)


func _end_suicide_drama(instant_zoom: bool = false) -> void:
	if not _suicide_drama_active:
		return
	_suicide_drama_active = false
	EchoEffects.cancel_time_scale_effects()
	var tree := get_tree()
	if tree != null:
		var zoom_dur := 0.0 if instant_zoom else suicide_zoom_out_duration
		tree.call_group(&"game_camera", &"reset_focus_zoom", zoom_dur)


func _play_suicide_shoot_sequence(death_pos: Vector2, frames: SpriteFrames, shoot_anim: StringName) -> bool:
	if sprite == null or not is_instance_valid(sprite) or frames == null:
		return false
	var frame_count := frames.get_frame_count(shoot_anim)
	if frame_count <= 0:
		return false

	var trigger_frame := clampi(suicide_shot_frame, 0, frame_count - 1)
	var is_looping := frames.get_animation_loop(shoot_anim)
	var active_scale := clampf(suicide_slowmo_scale, 0.1, 1.0) if (_suicide_drama_active and suicide_slowmo_enabled) else 1.0
	var base_anim_dur := float(frame_count) / maxf(frames.get_animation_speed(shoot_anim), 1.0)
	var max_duration := maxf(2.5, (base_anim_dur / active_scale) * 1.8)
	var start_ms := Time.get_ticks_msec()
	var state := {"shot_fired": false, "anim_done": false}

	var fire_shot := func() -> void:
		if state["shot_fired"]:
			return
		state["shot_fired"] = true
		if not is_instance_valid(self) or not is_inside_tree() or not is_instance_valid(body):
			return
		get_tree().call_group(&"game_camera", &"add_trauma", 0.36)
		var restore_scale := clampf(suicide_followthrough_scale, 0.1, 1.0) if (_suicide_drama_active and suicide_slowmo_enabled) else 1.0
		EchoEffects.hit_stop(body, 0.06, 0.06, restore_scale)
		EchoEffects.spawn_suicide_shot_impact(body, death_pos, death_sfx, suicide_flesh_explosion_sfx)

	var on_frame_changed := func() -> void:
		if is_instance_valid(sprite) and sprite.animation == shoot_anim and sprite.frame >= trigger_frame:
			fire_shot.call()

	var on_anim_finished := func() -> void:
		state["anim_done"] = true

	sprite.speed_scale = 1.0
	sprite.stop()
	sprite.frame = 0
	sprite.frame_changed.connect(on_frame_changed)
	sprite.animation_finished.connect(on_anim_finished, CONNECT_ONE_SHOT)
	sprite.play(shoot_anim)

	if sprite.frame >= trigger_frame:
		fire_shot.call()

	var prev_frame := sprite.frame
	while not state["anim_done"]:
		if not is_instance_valid(self) or not is_inside_tree() or not is_instance_valid(body) or not is_instance_valid(sprite):
			return false
		if sprite.animation != shoot_anim or not sprite.is_playing():
			break
		if is_looping and sprite.frame < prev_frame:
			break
		if float(Time.get_ticks_msec() - start_ms) / 1000.0 > max_duration:
			break
		if sprite.frame >= trigger_frame:
			fire_shot.call()
		prev_frame = sprite.frame
		await get_tree().process_frame

	if is_instance_valid(sprite):
		if sprite.frame_changed.is_connected(on_frame_changed):
			sprite.frame_changed.disconnect(on_frame_changed)
		if sprite.animation_finished.is_connected(on_anim_finished):
			sprite.animation_finished.disconnect(on_anim_finished)
		if sprite.animation == shoot_anim:
			sprite.pause()
			sprite.frame = frame_count - 1

	fire_shot.call()

	var elapsed_sec := float(Time.get_ticks_msec() - start_ms) / 1000.0
	var remaining_delay := respawn_delay - elapsed_sec
	if remaining_delay > 0.0:
		await get_tree().create_timer(remaining_delay, true, false, true).timeout
	return true


func _is_sacrifice_pressed(event: InputEvent) -> bool:
	if self_sacrifice_action != &"" and InputMap.has_action(self_sacrifice_action):
		return event.is_action_pressed(self_sacrifice_action) and not event.is_echo()
	if event is InputEventKey:
		var key_event := event as InputEventKey
		return key_event.pressed and not key_event.echo and key_event.physical_keycode == KEY_Q
	return false


func _spawn_echo_from_attempt(attempt: Array[Dictionary], frames: SpriteFrames) -> EchoClone:
	if attempt.is_empty():
		return null

	_prune_invalid_echoes()
	while _active_echoes.size() >= max_echoes:
		var oldest := _active_echoes.pop_front() as EchoClone
		if is_instance_valid(oldest):
			oldest.queue_free()

	var scene_to_spawn := echo_scene if echo_scene != null else DEFAULT_ECHO_SCENE
	if scene_to_spawn == null:
		return null
	var echo := scene_to_spawn.instantiate() as EchoClone
	if echo == null:
		return null

	var parent_node := get_tree().current_scene if get_tree().current_scene != null else body.get_parent()
	if parent_node == null:
		echo.queue_free()
		return null

	parent_node.add_child(echo)
	echo.idle_disappear_duration = echo_hold_duration
	echo.setup(attempt, frames, echo_replay_mode)
	echo.expired.connect(_on_echo_expired)
	_active_echoes.append(echo)
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.call(&"register_echo_created")
	echo_spawned.emit(echo)
	return echo


func _on_echo_expired(echo: EchoClone) -> void:
	_active_echoes.erase(echo)
	_emit_echo_status()


func _emit_echo_status() -> void:
	var count := get_active_echo_count()
	echo_count_changed.emit(count, max_echoes)
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.call(&"notify_echo_status", count, max_echoes)


func _restart_all_echoes() -> void:
	_prune_invalid_echoes()
	for echo in _active_echoes:
		echo.restart_replay()


func _prune_invalid_echoes() -> void:
	for i in range(_active_echoes.size() - 1, -1, -1):
		var echo: Variant = _active_echoes[i]
		if not is_instance_valid(echo) or (echo as Node).is_queued_for_deletion():
			_active_echoes.remove_at(i)


func _reset_world_for_echo_loop() -> void:
	for node in get_tree().get_nodes_in_group(&"echo_resettable"):
		if is_instance_valid(node) and node.has_method(&"reset_for_echo_loop"):
			node.call(&"reset_for_echo_loop")
