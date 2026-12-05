class_name PortalGate
extends Area2D
## Modular portal gate unlocked when all linked InteractButtons are pressed.

signal opened
signal closed
signal portal_entered(body: Node2D)

const DEFAULT_OPEN_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/08_UI_Chimes_Confirm/ui_chime_ready_01.wav")
const DEFAULT_ENTER_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/09_SciFi_Portals_Magic/scifi_magic_portal_01.wav")

@export var trigger_buttons: Array[InteractButton] = []
@export var start_open: bool = false
@export var actor_group: StringName = &"player"
@export var next_scene: PackedScene
@export_file("*.tscn") var next_scene_path: String = ""
@export var ending_id: StringName = &""
@export var use_fade_transition: bool = true

@export_group("Visuals")
@export var sprite: AnimatedSprite2D
@export var portal_light: PointLight2D
@export var closed_modulate: Color = Color(0.35, 0.35, 0.4, 0.45)
@export var open_modulate: Color = Color(1.0, 1.0, 1.0, 1.0)

@export_group("Effects & Audio")
@export var emit_idle_pulses: bool = true
@export_range(0.5, 5.0, 0.1) var idle_pulse_interval: float = 1.8
@export var open_sfx: AudioStream = DEFAULT_OPEN_SFX
@export var enter_sfx: AudioStream = DEFAULT_ENTER_SFX

var _is_open: bool = false
var _transitioning: bool = false
var _base_light_energy: float = 1.2
var _base_sprite_scale: Vector2 = Vector2.ONE
var _elapsed: float = 0.0
var _idle_pulse_timer: float = 0.6


func _ready() -> void:
	EchoEffects.ensure_echo_bus()
	if portal_light != null:
		_base_light_energy = portal_light.energy
	if sprite != null:
		_base_sprite_scale = sprite.scale

	body_entered.connect(_on_body_entered)
	for btn in trigger_buttons:
		if is_instance_valid(btn) and not btn.toggled.is_connected(_on_button_toggled):
			btn.toggled.connect(_on_button_toggled)

	_is_open = start_open or _all_buttons_pressed()
	_apply_open_visuals()


func _process(delta: float) -> void:
	if not _is_open or _transitioning:
		return

	_elapsed += delta
	if portal_light != null:
		portal_light.energy = _base_light_energy * (0.86 + 0.22 * sin(_elapsed * 3.2))

	if emit_idle_pulses:
		_idle_pulse_timer -= delta
		if _idle_pulse_timer <= 0.0:
			_idle_pulse_timer = idle_pulse_interval
			var pulse_col := _get_portal_accent_color()
			EchoEffects.spawn_echo_pulse(self, global_position, Color(pulse_col.r, pulse_col.g, pulse_col.b, 0.55), 28.0, 0.7, 0.55)


func is_open() -> bool:
	return _is_open


func _on_button_toggled(_pressed: bool) -> void:
	_set_open(_all_buttons_pressed())


func _all_buttons_pressed() -> bool:
	var has_valid := false
	for btn in trigger_buttons:
		if is_instance_valid(btn):
			has_valid = true
			if not btn.is_pressed():
				return false
	return has_valid


func _set_open(open_state: bool) -> void:
	if _is_open == open_state:
		return
	_is_open = open_state
	_apply_open_visuals()
	if _is_open:
		_play_open_feedback()
		opened.emit()
		_check_overlapping_actors()
	else:
		closed.emit()


func _apply_open_visuals() -> void:
	if sprite != null:
		sprite.modulate = open_modulate if _is_open else closed_modulate
		if _is_open:
			sprite.play()
		else:
			sprite.pause()
	if portal_light != null:
		portal_light.enabled = _is_open
		if _is_open:
			portal_light.energy = _base_light_energy


func _play_open_feedback() -> void:
	if not is_inside_tree():
		return
	var pulse_col := _get_portal_accent_color()
	EchoEffects.spawn_echo_pulse(self, global_position, Color(pulse_col.r, pulse_col.g, pulse_col.b, 0.85), 42.0, 0.55, 1.35)
	if open_sfx != null:
		EchoEffects.play_echo_sfx(self, global_position, open_sfx, -6.0, 1.0)


func _play_enter_feedback() -> void:
	if not is_inside_tree():
		return
	var pulse_col := _get_portal_accent_color()
	EchoEffects.spawn_echo_pulse(self, global_position, Color(pulse_col.r, pulse_col.g, pulse_col.b, 0.95), 58.0, 0.5, 1.85)
	if enter_sfx != null:
		var gm := get_node_or_null("/root/GameManager")
		if gm != null:
			var player := AudioStreamPlayer.new()
			player.stream = enter_sfx
			player.bus = &"Master"
			player.volume_db = -4.0
			player.process_mode = Node.PROCESS_MODE_ALWAYS
			player.finished.connect(player.queue_free)
			gm.add_child(player)
			player.play()
		else:
			EchoEffects.play_ui_sfx(self, enter_sfx, -4.0, 1.0)
	get_tree().call_group(&"game_camera", &"add_trauma", 0.24)
	if sprite != null:
		var tw := create_tween()
		tw.tween_property(sprite, "scale", _base_sprite_scale * 1.35, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(sprite, "scale", _base_sprite_scale, 0.14).set_ease(Tween.EASE_IN_OUT)


func _get_portal_accent_color() -> Color:
	if portal_light != null:
		return portal_light.color
	return Color(0.95, 0.25, 0.45, 1.0)


func _check_overlapping_actors() -> void:
	if not is_inside_tree():
		return
	for body in get_overlapping_bodies():
		if body is Node2D:
			_trigger_portal_entry(body)
			if _transitioning or not is_inside_tree():
				return


func _on_body_entered(body: Node2D) -> void:
	_trigger_portal_entry(body)


func _trigger_portal_entry(body: Node2D) -> void:
	if not _is_open or _transitioning:
		return
	if not is_instance_valid(body) or body.is_queued_for_deletion() or not body.is_in_group(actor_group) or body.is_in_group(&"echo"):
		return
	var has_packed := next_scene != null and next_scene.can_instantiate()
	var has_path := not next_scene_path.is_empty() and ResourceLoader.exists(next_scene_path)
	if has_packed or has_path:
		_transitioning = true
	_play_enter_feedback()
	portal_entered.emit(body)
	if not is_inside_tree():
		return
	var gm := get_node_or_null("/root/GameManager")
	if ending_id != &"" and gm != null and gm.has_method(&"trigger_ending"):
		_transitioning = true
		var target_ending_scene := next_scene_path if has_path else ""
		gm.call_deferred(&"trigger_ending", ending_id, target_ending_scene)
		return
	if has_packed:
		if use_fade_transition and gm != null:
			gm.call_deferred(&"transition_to_packed", next_scene)
		else:
			get_tree().call_deferred("change_scene_to_packed", next_scene)
	elif has_path:
		if use_fade_transition and gm != null:
			gm.call_deferred(&"transition_to_scene", next_scene_path)
		else:
			get_tree().call_deferred("change_scene_to_file", next_scene_path)
