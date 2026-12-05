class_name ToxicZone
extends Area2D
## Zona bocoran radioaktif di sekitar tong: membunuh MC jika terpapar melewati exposure_limit,
## tetapi aman ditembus dan ditahan oleh EchoClone.

signal player_poisoned(body: Node2D)

const DEFAULT_HURT_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/06_Hits_Damage/hit_damage_hurt_01.wav")

@export var target_group: StringName = &"player"
@export_range(0.1, 10.0, 0.1) var exposure_limit: float = 1.0
@export_range(0.2, 10.0, 0.1) var decay_rate: float = 1.5
@export var reset_on_echo_loop: bool = true

@export_group("Visuals & Audio")
@export var barrel_sprite: AnimatedSprite2D
@export var toxic_light: PointLight2D
@export var hurt_sfx: AudioStream = DEFAULT_HURT_SFX

var _tracked_player: Node2D = null
var _exposure_timer: float = 0.0
var _base_light_energy: float = 0.85
var _elapsed: float = 0.0


func _ready() -> void:
	if reset_on_echo_loop:
		add_to_group(&"echo_resettable")
	if toxic_light != null:
		_base_light_energy = toxic_light.energy
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _physics_process(delta: float) -> void:
	_elapsed += delta

	if _tracked_player != null:
		if not is_instance_valid(_tracked_player) or _tracked_player.is_queued_for_deletion():
			_tracked_player = null
			_exposure_timer = 0.0
		else:
			var recorder := _find_echo_recorder(_tracked_player)
			if recorder != null and (recorder.is_dead() or recorder.is_invincible()):
				_exposure_timer = 0.0
			else:
				_exposure_timer += delta
				if _exposure_timer >= exposure_limit:
					var victim := _tracked_player
					_exposure_timer = 0.0
					_tracked_player = null
					_trigger_toxic_kill(victim, recorder)
	else:
		_exposure_timer = maxf(0.0, _exposure_timer - decay_rate * delta)

	if toxic_light != null:
		var danger_ratio := clampf(_exposure_timer / maxf(exposure_limit, 0.01), 0.0, 1.0)
		var pulse := 0.88 + 0.14 * sin(_elapsed * 3.5)
		toxic_light.energy = _base_light_energy * pulse * (1.0 + danger_ratio * 0.9)


func get_exposure_ratio() -> float:
	return clampf(_exposure_timer / maxf(exposure_limit, 0.01), 0.0, 1.0)


func reset_for_echo_loop() -> void:
	if not reset_on_echo_loop:
		return
	_tracked_player = null
	_exposure_timer = 0.0


func _on_body_entered(body: Node2D) -> void:
	if not is_instance_valid(body) or body.is_queued_for_deletion():
		return
	if not body.is_in_group(target_group) or body.is_in_group(&"echo"):
		return
	_tracked_player = body


func _on_body_exited(body: Node2D) -> void:
	if body == _tracked_player:
		_tracked_player = null


func _trigger_toxic_kill(body: Node2D, recorder: EchoRecorderComponent) -> void:
	if is_inside_tree():
		EchoEffects.spawn_echo_pulse(self, body.global_position, Color(0.35, 0.95, 0.55, 0.85), 34.0, 0.4, 1.2)
		if hurt_sfx != null:
			EchoEffects.play_world_sfx(self, body.global_position, hurt_sfx, -6.0, 0.9)
	player_poisoned.emit(body)
	if recorder != null:
		recorder.die()
	elif body.has_method(&"die"):
		body.call(&"die")


func _find_echo_recorder(body: Node) -> EchoRecorderComponent:
	for child in body.get_children():
		if child is EchoRecorderComponent:
			return child as EchoRecorderComponent
	return null
