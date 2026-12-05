class_name EchoClone
extends CharacterBody2D
## Pale-blue holographic echo that replays recorded positions, holds final pose, and expires after idling.

enum ReplayMode { HOLD_FINAL, LOOP_CYCLE }

signal expired(echo: EchoClone)

@export var sprite: AnimatedSprite2D
@export var echo_light: PointLight2D
@export var path_trail: Line2D
@export var replay_mode: ReplayMode = ReplayMode.HOLD_FINAL
@export var collide_with_world: bool = true

@export_group("Lifetime & Idle Decay")
@export_range(0.0, 60.0, 0.5) var idle_disappear_duration: float = 5.0
@export_range(0.2, 5.0, 0.1) var fade_warning_duration: float = 1.2

@export_group("Visual Pulse")
@export var emit_visual_pulses: bool = true
@export_range(0.3, 5.0, 0.1) var visual_pulse_interval: float = 1.6

var _recording: Array[Dictionary] = []
var _replay_index: int = 0
var _holding: bool = false
var _pulse_timer: float = 0.0
var _idle_hold_timer: float = 0.0
var _is_expiring: bool = false
var _base_sprite_modulate: Color = Color.WHITE


func _ready() -> void:
	add_to_group(&"player")
	add_to_group(&"echo")
	if sprite != null:
		_base_sprite_modulate = sprite.modulate


func setup(
	recording_data: Array[Dictionary],
	frames: SpriteFrames = null,
	mode: ReplayMode = ReplayMode.HOLD_FINAL
) -> void:
	_recording = recording_data.duplicate()
	replay_mode = mode
	_replay_index = 0
	_holding = false
	_pulse_timer = visual_pulse_interval
	_idle_hold_timer = 0.0
	_is_expiring = false

	if sprite != null:
		if frames != null:
			sprite.sprite_frames = frames
		sprite.modulate = _base_sprite_modulate

	_rebuild_path_trail()

	if not _recording.is_empty():
		_apply_sample(_recording[0], false, false)


func restart_replay() -> void:
	_replay_index = 0
	_holding = false
	_pulse_timer = visual_pulse_interval
	_idle_hold_timer = 0.0
	_is_expiring = false
	if sprite != null:
		sprite.modulate = _base_sprite_modulate
	if not _recording.is_empty():
		_apply_sample(_recording[0], false, false)


func is_holding() -> bool:
	return _holding


func _physics_process(delta: float) -> void:
	if _recording.is_empty() or _is_expiring:
		return

	if _holding:
		_tick_visual_pulse(delta)
		_tick_idle_lifetime(delta)
		return

	if _replay_index >= _recording.size():
		if _recording.size() == 1 or replay_mode == ReplayMode.HOLD_FINAL:
			_enter_hold_state()
			_tick_visual_pulse(delta)
			_tick_idle_lifetime(delta)
			return
		if _recording.size() >= 20:
			EchoEffects.spawn_echo_pulse(self, global_position, Color(0.42, 0.85, 1.0, 0.45), 26.0, 0.35, 0.4)
		_replay_index = 0

	_apply_sample(_recording[_replay_index], true, true)
	_replay_index += 1


func _enter_hold_state() -> void:
	_holding = true
	_pulse_timer = visual_pulse_interval * 0.5
	_idle_hold_timer = idle_disappear_duration
	var last_sample: Dictionary = _recording[_recording.size() - 1]
	_apply_sample(last_sample, false, true)
	if sprite != null and sprite.sprite_frames != null:
		var anim_str := String(last_sample.get("anim", &"idle_down"))
		if anim_str.begins_with("walk_"):
			var idle_anim := StringName("idle_" + anim_str.substr(5))
			if sprite.sprite_frames.has_animation(idle_anim):
				sprite.animation = idle_anim
				sprite.frame = 0
				sprite.pause()


func _tick_idle_lifetime(delta: float) -> void:
	if idle_disappear_duration <= 0.0 or _is_expiring:
		return
	_idle_hold_timer -= delta
	if _idle_hold_timer <= 0.0:
		_expire_echo()
		return
	if sprite != null and fade_warning_duration > 0.0 and _idle_hold_timer <= fade_warning_duration:
		var warn_ratio := clampf(_idle_hold_timer / fade_warning_duration, 0.15, 1.0)
		var blink := 0.35 + 0.65 * absf(sin(_idle_hold_timer * 11.0))
		sprite.modulate = Color(
			_base_sprite_modulate.r,
			_base_sprite_modulate.g,
			_base_sprite_modulate.b,
			_base_sprite_modulate.a * warn_ratio * blink
		)


func _expire_echo() -> void:
	if _is_expiring:
		return
	_is_expiring = true
	if is_inside_tree():
		EchoEffects.spawn_echo_pulse(self, global_position, Color(0.42, 0.85, 1.0, 0.55), 34.0, 0.4, 0.7)
	expired.emit(self)
	queue_free()


func _tick_visual_pulse(delta: float) -> void:
	if not emit_visual_pulses or not is_inside_tree():
		return
	_pulse_timer -= delta
	if _pulse_timer <= 0.0:
		_pulse_timer = visual_pulse_interval
		EchoEffects.spawn_echo_pulse(self, global_position, Color(0.42, 0.85, 1.0, 0.42), 24.0, 0.4, 0.4)


func _apply_sample(sample: Dictionary, allow_interact: bool = true, use_physics_move: bool = true) -> void:
	var target_pos: Vector2 = sample.get("pos", global_position)
	if use_physics_move and collide_with_world and collision_mask != 0 and is_inside_tree():
		_move_respecting_world(target_pos)
	else:
		global_position = target_pos

	if sprite != null and sprite.sprite_frames != null:
		var anim_name: StringName = sample.get("anim", &"idle_down")
		if sprite.sprite_frames.has_animation(anim_name):
			sprite.animation = anim_name
		sprite.frame = int(sample.get("frame", 0))
		sprite.pause()

	if allow_interact and bool(sample.get("interact", false)):
		_trigger_overlapping_buttons()


func _move_respecting_world(target_pos: Vector2) -> void:
	var motion := target_pos - global_position
	if motion.is_zero_approx():
		global_position = target_pos
		return
	var collision := move_and_collide(motion)
	if collision == null:
		global_position = target_pos
		return
	var slide_motion := collision.get_remainder().slide(collision.get_normal())
	if not slide_motion.is_zero_approx():
		move_and_collide(slide_motion)


func _trigger_overlapping_buttons() -> void:
	var tree := get_tree()
	if tree == null:
		return
	for node in tree.get_nodes_in_group(&"interact_button"):
		if node is InteractButton:
			(node as InteractButton).interact_by_actor(self)


func _rebuild_path_trail() -> void:
	if path_trail == null:
		return
	path_trail.clear_points()
	if _recording.size() < 2:
		return
	var step := maxi(1, _recording.size() / 32)
	for i in range(0, _recording.size(), step):
		path_trail.add_point(_recording[i].get("pos", Vector2.ZERO))
	var last_pos: Vector2 = _recording[_recording.size() - 1].get("pos", Vector2.ZERO)
	if path_trail.get_point_count() == 0 or path_trail.get_point_position(path_trail.get_point_count() - 1).distance_squared_to(last_pos) > 1.0:
		path_trail.add_point(last_pos)
