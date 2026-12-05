class_name LaserTrap
extends Node2D
## Jebakan laser 2D yang mematikan bagi MC hidup (memicu Echo), tetapi aman ditembus oleh EchoClone.
## Mendukung mode TIMED (nyala-mati periodik dengan kedipan peringatan) dan SWITCH_CONTROLLED.

enum Mode { TIMED, SWITCH_CONTROLLED }
enum BeamOrientation { BEAM_VERTICAL, BEAM_HORIZONTAL }
enum State { OFF, WARNING, ON }

signal activated
signal deactivated
signal warning_started

const DEFAULT_ACTIVATE_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/02_Lasers_Weapons/laser_weapon_pulse_01.wav")

@export var mode: Mode = Mode.TIMED
@export var orientation: BeamOrientation = BeamOrientation.BEAM_VERTICAL
@export var start_active: bool = true
@export var reset_on_echo_loop: bool = true

@export_group("Timing (Mode TIMED)")
@export_range(0.2, 20.0, 0.1) var on_duration: float = 2.0
@export_range(0.2, 20.0, 0.1) var off_duration: float = 2.0
@export_range(0.0, 3.0, 0.05) var warning_duration: float = 0.45
@export_range(0.0, 20.0, 0.1) var initial_phase_offset: float = 0.0

@export_group("Switch Control (Mode SWITCH_CONTROLLED)")
@export var trigger_buttons: Array[InteractButton] = []
@export var require_all: bool = true
@export var invert_trigger: bool = true # true = laser nyala default, mati saat tombol ditekan

@export_group("Visuals & Audio")
@export var beam_sprite: AnimatedSprite2D
@export var kill_zone: KillZoneComponent
@export var laser_light: PointLight2D
@export var beam_on_color: Color = Color(1.0, 0.35, 0.30, 1.0)
@export var warning_color: Color = Color(1.0, 0.72, 0.25, 0.90)
@export var off_color: Color = Color(0.70, 0.74, 0.80, 0.85)
@export var play_sfx: bool = true
@export var activate_sfx: AudioStream = DEFAULT_ACTIVATE_SFX

var _state: State = State.OFF
var _state_timer: float = 0.0
var _blink_elapsed: float = 0.0
var _base_light_energy: float = 1.0


func _ready() -> void:
	if reset_on_echo_loop:
		add_to_group(&"echo_resettable")
	if laser_light != null:
		_base_light_energy = laser_light.energy

	_apply_orientation()

	for btn in trigger_buttons:
		if is_instance_valid(btn) and not btn.toggled.is_connected(_on_trigger_toggled):
			btn.toggled.connect(_on_trigger_toggled)

	_init_state(false)


func _process(delta: float) -> void:
	if mode == Mode.TIMED:
		_state_timer -= delta
		if _state_timer <= 0.0:
			_advance_timed_state()

	if _state == State.WARNING:
		_blink_elapsed += delta
		var blink_on := sin(_blink_elapsed * 38.0) >= 0.0
		if beam_sprite != null:
			beam_sprite.modulate = warning_color if blink_on else Color(warning_color.r, warning_color.g, warning_color.b, 0.22)
		if laser_light != null:
			laser_light.enabled = blink_on
			laser_light.color = warning_color
			laser_light.energy = _base_light_energy * 0.65
	elif _state == State.ON and laser_light != null:
		_blink_elapsed += delta
		laser_light.energy = _base_light_energy * (0.9 + 0.14 * sin(_blink_elapsed * 24.0))


func is_active() -> bool:
	return _state == State.ON


func get_state() -> State:
	return _state


func reset_for_echo_loop() -> void:
	if not reset_on_echo_loop:
		return
	_init_state(false)


func _apply_orientation() -> void:
	var target_rot := PI * 0.5 if orientation == BeamOrientation.BEAM_VERTICAL else 0.0
	if beam_sprite != null:
		beam_sprite.rotation = target_rot
	if kill_zone != null:
		kill_zone.rotation = target_rot


func _init_state(with_sfx: bool) -> void:
	_blink_elapsed = 0.0
	if mode == Mode.SWITCH_CONTROLLED:
		var active := _evaluate_switch_active()
		_set_state(State.ON if active else State.OFF, with_sfx)
		return

	var cycle_total := maxf(on_duration + off_duration + warning_duration, 0.1)
	var offset := fposmod(initial_phase_offset, cycle_total)
	if start_active:
		if offset < on_duration:
			_state_timer = on_duration - offset
			_set_state(State.ON, with_sfx)
		elif offset < on_duration + off_duration:
			_state_timer = (on_duration + off_duration) - offset
			_set_state(State.OFF, with_sfx)
		else:
			_state_timer = cycle_total - offset
			_set_state(State.WARNING, with_sfx)
	else:
		if offset < off_duration:
			_state_timer = off_duration - offset
			_set_state(State.OFF, with_sfx)
		elif offset < off_duration + warning_duration:
			_state_timer = (off_duration + warning_duration) - offset
			_set_state(State.WARNING, with_sfx)
		else:
			_state_timer = cycle_total - offset
			_set_state(State.ON, with_sfx)


func _advance_timed_state() -> void:
	match _state:
		State.ON:
			_state_timer = off_duration
			_set_state(State.OFF, true)
		State.OFF:
			if warning_duration > 0.0:
				_state_timer = warning_duration
				_set_state(State.WARNING, true)
			else:
				_state_timer = on_duration
				_set_state(State.ON, true)
		State.WARNING:
			_state_timer = on_duration
			_set_state(State.ON, true)


func _on_trigger_toggled(_pressed: bool) -> void:
	if mode != Mode.SWITCH_CONTROLLED:
		return
	var active := _evaluate_switch_active()
	_set_state(State.ON if active else State.OFF, true)


func _evaluate_switch_active() -> bool:
	if trigger_buttons.is_empty():
		return start_active
	var has_valid := false
	var triggered := false
	if require_all:
		triggered = true
		for btn in trigger_buttons:
			if not is_instance_valid(btn):
				continue
			has_valid = true
			if not btn.is_pressed():
				triggered = false
				break
	else:
		for btn in trigger_buttons:
			if not is_instance_valid(btn):
				continue
			has_valid = true
			if btn.is_pressed():
				triggered = true
				break
	if not has_valid:
		return start_active
	return (not triggered) if invert_trigger else triggered


func _set_state(new_state: State, with_sfx: bool) -> void:
	var changed := _state != new_state
	_state = new_state
	_blink_elapsed = 0.0

	var is_deadly := (_state == State.ON)
	if kill_zone != null:
		if Engine.is_in_physics_frame():
			kill_zone.set_deferred(&"monitoring", is_deadly)
		else:
			kill_zone.monitoring = is_deadly

	if beam_sprite != null:
		match _state:
			State.ON:
				beam_sprite.play(&"on")
				beam_sprite.modulate = beam_on_color
			State.WARNING:
				beam_sprite.play(&"on")
				beam_sprite.modulate = warning_color
			State.OFF:
				beam_sprite.play(&"off")
				beam_sprite.modulate = off_color

	if laser_light != null:
		match _state:
			State.ON:
				laser_light.enabled = true
				laser_light.color = beam_on_color
				laser_light.energy = _base_light_energy
			State.WARNING:
				laser_light.enabled = true
				laser_light.color = warning_color
				laser_light.energy = _base_light_energy * 0.65
			State.OFF:
				laser_light.enabled = false

	if not changed:
		return

	match _state:
		State.ON:
			activated.emit()
			if with_sfx and play_sfx and activate_sfx != null and is_inside_tree():
				EchoEffects.play_world_sfx(self, global_position, activate_sfx, -14.0, randf_range(0.95, 1.05))
		State.WARNING:
			warning_started.emit()
		State.OFF:
			deactivated.emit()
