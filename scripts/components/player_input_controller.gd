class_name PlayerInputController
extends Node
## Reads directional and sprint inputs, manages 2s sprint stamina with 4s cooldown, and drives Mover4DirComponent.

signal stamina_changed(stamina_ratio: float, is_sprinting: bool, is_on_cooldown: bool, cooldown_remaining: float)
signal sprint_started
signal sprint_ended(exhausted: bool)
signal sprint_cooldown_finished

const DEFAULT_SPRINT_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/04_Jumps_Movement/jump_move_dash_01.wav")

@export var mover: Mover4DirComponent
@export var echo_recorder: EchoRecorderComponent

@export_group("Input Actions")
@export var action_left: StringName = &"move_left"
@export var action_right: StringName = &"move_right"
@export var action_up: StringName = &"move_up"
@export var action_down: StringName = &"move_down"
@export var action_sprint: StringName = &"sprint"

@export_group("Sprint")
@export var sprint_enabled: bool = true
@export_range(1.0, 3.0, 0.05) var sprint_speed_multiplier: float = 1.45
@export_range(0.1, 10.0, 0.1) var sprint_duration: float = 2.0
@export_range(0.1, 15.0, 0.1) var sprint_cooldown: float = 4.0
@export var sprint_start_sfx: AudioStream = DEFAULT_SPRINT_SFX

var _stamina: float = 2.0
var _is_sprinting: bool = false
var _is_on_cooldown: bool = false
var _cooldown_timer: float = 0.0
var _last_emitted_ratio: float = -1.0
var _last_emitted_sprinting: bool = false
var _last_emitted_cooldown: bool = false


func _ready() -> void:
	_stamina = sprint_duration
	if mover == null:
		push_warning("PlayerInputController: 'mover' is not assigned in Inspector.")
	_connect_echo_recorder()
	call_deferred("_emit_stamina_changed", true)


func _physics_process(delta: float) -> void:
	if mover == null:
		return

	var input_dir := Input.get_vector(action_left, action_right, action_up, action_down)
	var is_moving := input_dir.length_squared() > 0.0001
	var wants_sprint := sprint_enabled and is_moving and _is_sprint_pressed()

	_update_sprint_state(delta, wants_sprint)

	mover.set_speed_multiplier(sprint_speed_multiplier if _is_sprinting else 1.0)
	mover.set_move_direction(input_dir)
	_emit_stamina_changed(false)


func get_stamina_ratio() -> float:
	if sprint_duration <= 0.0:
		return 0.0
	return clampf(_stamina / sprint_duration, 0.0, 1.0)


func is_sprinting() -> bool:
	return _is_sprinting


func is_on_cooldown() -> bool:
	return _is_on_cooldown


func get_cooldown_remaining() -> float:
	return _cooldown_timer if _is_on_cooldown else 0.0


func reset_stamina() -> void:
	_is_sprinting = false
	_is_on_cooldown = false
	_cooldown_timer = 0.0
	_stamina = sprint_duration
	if mover != null:
		mover.set_speed_multiplier(1.0)
	_emit_stamina_changed(true)


func _update_sprint_state(delta: float, wants_sprint: bool) -> void:
	if _is_on_cooldown:
		_is_sprinting = false
		_cooldown_timer = maxf(0.0, _cooldown_timer - delta)
		var progress := 1.0 - (_cooldown_timer / maxf(sprint_cooldown, 0.001))
		_stamina = clampf(sprint_duration * progress, 0.0, sprint_duration)
		if _cooldown_timer <= 0.0:
			_is_on_cooldown = false
			_stamina = sprint_duration
			sprint_cooldown_finished.emit()
		return

	if wants_sprint and _stamina > 0.0:
		if not _is_sprinting:
			_is_sprinting = true
			sprint_started.emit()
			if sprint_start_sfx != null and mover != null and mover.body != null:
				EchoEffects.play_world_sfx(mover.body, mover.body.global_position, sprint_start_sfx, -15.0, randf_range(0.95, 1.05))
		_stamina = maxf(0.0, _stamina - delta)
		if _stamina <= 0.0:
			_is_sprinting = false
			_is_on_cooldown = true
			_cooldown_timer = sprint_cooldown
			sprint_ended.emit(true)
		return

	if _is_sprinting:
		_is_sprinting = false
		sprint_ended.emit(false)

	if _stamina < sprint_duration:
		var regen_rate := sprint_duration / maxf(sprint_cooldown, 0.001)
		_stamina = minf(sprint_duration, _stamina + regen_rate * delta)


func _is_sprint_pressed() -> bool:
	if action_sprint != &"" and InputMap.has_action(action_sprint):
		return Input.is_action_pressed(action_sprint)
	return Input.is_key_pressed(KEY_SHIFT)


func _connect_echo_recorder() -> void:
	var recorder := echo_recorder
	if recorder == null and get_parent() != null:
		for child in get_parent().get_children():
			if child is EchoRecorderComponent:
				recorder = child as EchoRecorderComponent
				break
	if recorder != null:
		if not recorder.died.is_connected(_on_player_died):
			recorder.died.connect(_on_player_died)
		if not recorder.respawned.is_connected(_on_player_respawned):
			recorder.respawned.connect(_on_player_respawned)


func _on_player_died(_death_pos: Vector2) -> void:
	_is_sprinting = false
	if mover != null:
		mover.set_speed_multiplier(1.0)
	_emit_stamina_changed(true)


func _on_player_respawned(_spawn_pos: Vector2) -> void:
	reset_stamina()


func _emit_stamina_changed(force: bool) -> void:
	var ratio := get_stamina_ratio()
	var changed := (
		force
		or not is_equal_approx(ratio, _last_emitted_ratio)
		or _is_sprinting != _last_emitted_sprinting
		or _is_on_cooldown != _last_emitted_cooldown
	)
	if not changed:
		return
	_last_emitted_ratio = ratio
	_last_emitted_sprinting = _is_sprinting
	_last_emitted_cooldown = _is_on_cooldown
	stamina_changed.emit(ratio, _is_sprinting, _is_on_cooldown, get_cooldown_remaining())
