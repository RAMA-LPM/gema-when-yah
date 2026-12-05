class_name BulkheadGate
extends StaticBody2D
## Physical bulkhead or laser barrier that blocks passage and sightlines until linked triggers activate.

signal opened
signal closed

const DEFAULT_OPEN_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/05_Powerups_LevelUp/powerup_fx_unlock_01.wav")
const DEFAULT_CLOSE_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/10_Foley_Shields_Alarms/combat_fx_block_01.wav")

@export var trigger_buttons: Array[InteractButton] = []
@export var require_all: bool = true
@export var start_open: bool = false
@export var reset_on_echo_loop: bool = true

@export_group("References")
@export var sprite: Sprite2D
@export var collider: CollisionShape2D
@export var occluder: LightOccluder2D
@export var gate_light: PointLight2D

@export_group("Audio")
@export var open_sfx: AudioStream = DEFAULT_OPEN_SFX
@export var close_sfx: AudioStream = DEFAULT_CLOSE_SFX

var _is_open: bool = false
var _closed_modulate: Color = Color(1.0, 1.0, 1.0, 1.0)
var _open_modulate: Color = Color(0.45, 0.85, 1.0, 0.22)


func _ready() -> void:
	if reset_on_echo_loop:
		add_to_group(&"echo_resettable")
	for btn in trigger_buttons:
		if is_instance_valid(btn) and not btn.toggled.is_connected(_on_trigger_toggled):
			btn.toggled.connect(_on_trigger_toggled)

	_is_open = start_open or _evaluate_triggers()
	_apply_visuals_and_collision()


func is_open() -> bool:
	return _is_open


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
	_apply_visuals_and_collision()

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


func _apply_visuals_and_collision() -> void:
	if collider != null:
		if Engine.is_in_physics_frame():
			collider.set_deferred(&"disabled", _is_open)
		else:
			collider.disabled = _is_open
	if occluder != null:
		occluder.visible = not _is_open
	if sprite != null:
		sprite.modulate = _open_modulate if _is_open else _closed_modulate
	if gate_light != null:
		gate_light.color = Color(0.28, 0.92, 0.55, 1.0) if _is_open else Color(0.95, 0.30, 0.24, 1.0)
		gate_light.energy = 0.55 if _is_open else 0.85
