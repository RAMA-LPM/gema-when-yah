class_name NoiseTrap
extends Area2D
## Sensor alarm lantai yang memanggil Guard terdekat saat diinjak MC atau EchoClone.
## Berbahaya saat stealth, tetapi bisa dimanfaatkan EchoClone sebagai alat umpan jarak jauh.

signal triggered(actor: Node2D)

const DEFAULT_ALARM_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/10_Foley_Shields_Alarms/combat_fx_alarm_01.wav")

@export var actor_group: StringName = &"player"
@export var trigger_on_echo: bool = true
@export_range(32.0, 480.0, 8.0) var alert_radius: float = 160.0
@export_range(0.5, 15.0, 0.25) var cooldown_duration: float = 3.0
@export var reset_on_echo_loop: bool = true

@export_group("Visuals & Audio")
@export var sprite: AnimatedSprite2D
@export var alert_light: PointLight2D
@export var idle_light_color: Color = Color(0.784, 0.616, 0.329, 1.0)
@export var active_light_color: Color = Color(1.0, 0.32, 0.22, 1.0)
@export var alarm_sfx: AudioStream = DEFAULT_ALARM_SFX

var _cooldown_timer: float = 0.0
var _base_light_energy: float = 0.55


func _ready() -> void:
	if reset_on_echo_loop:
		add_to_group(&"echo_resettable")
	if alert_light != null:
		_base_light_energy = alert_light.energy
	body_entered.connect(_on_body_entered)
	_apply_idle_visuals()


func _process(delta: float) -> void:
	if _cooldown_timer <= 0.0:
		return
	_cooldown_timer = maxf(0.0, _cooldown_timer - delta)
	if _cooldown_timer <= 0.0:
		_apply_idle_visuals()


func is_on_cooldown() -> bool:
	return _cooldown_timer > 0.0


func reset_for_echo_loop() -> void:
	if not reset_on_echo_loop:
		return
	_cooldown_timer = 0.0
	_apply_idle_visuals()


func trigger_alarm(actor: Node2D = null) -> bool:
	if _cooldown_timer > 0.0:
		return false
	_cooldown_timer = cooldown_duration

	if sprite != null:
		sprite.play(&"trigger")
	if alert_light != null:
		alert_light.color = active_light_color
		alert_light.energy = maxf(_base_light_energy * 2.4, 1.5)

	if is_inside_tree():
		var pulse_r := clampf(alert_radius * 0.5, 40.0, 96.0)
		EchoEffects.spawn_echo_pulse(self, global_position, Color(1.0, 0.45, 0.22, 0.92), pulse_r, 0.65, 1.45)
		if alarm_sfx != null:
			EchoEffects.play_echo_sfx(self, global_position, alarm_sfx, -6.0, randf_range(0.96, 1.04))
		get_tree().call_group(&"sound_listeners", &"on_acoustic_pulse", global_position, alert_radius, self)

	triggered.emit(actor)
	return true


func _on_body_entered(body: Node2D) -> void:
	if not is_instance_valid(body) or body.is_queued_for_deletion():
		return
	if not body.is_in_group(actor_group):
		return
	if not trigger_on_echo and body.is_in_group(&"echo"):
		return
	trigger_alarm(body)


func _apply_idle_visuals() -> void:
	if sprite != null:
		sprite.play(&"idle")
	if alert_light != null:
		alert_light.color = idle_light_color
		alert_light.energy = _base_light_energy
