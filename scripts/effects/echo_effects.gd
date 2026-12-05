class_name EchoEffects
extends RefCounted
## Shared helper for Echo audio bus setup, reverberating SFX playback, and visual echo bursts.

const ECHO_BUS_NAME := &"Echo"
const PULSE_VFX_SCENE := preload("res://scenes/effects/echo_pulse_vfx.tscn")
const DISSOLVE_SHADER := preload("res://addons/offlineforge_2d_shaders/shaders/01_Combat_HitFX/dissolve_burn_edge.gdshader")
const DEFAULT_BUTTON_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/08_UI_Chimes_Confirm/ui_chime_confirm_01.wav")
const DEFAULT_DEATH_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/09_SciFi_Portals_Magic/scifi_magic_teleport_01.wav")
const DEFAULT_DEATH_HIT_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/06_Hits_Damage/hit_damage_hurt_01.wav")

static var _hit_stop_token: int = 0


static func ensure_echo_bus() -> StringName:
	if AudioServer.get_bus_index(ECHO_BUS_NAME) != -1:
		return ECHO_BUS_NAME

	var bus_idx := AudioServer.bus_count
	AudioServer.add_bus(bus_idx)
	AudioServer.set_bus_name(bus_idx, ECHO_BUS_NAME)
	AudioServer.set_bus_send(bus_idx, &"Master")

	var delay := AudioEffectDelay.new()
	delay.tap1_active = true
	delay.tap1_delay_ms = 135.0
	delay.tap1_level_db = -7.0
	delay.tap2_active = true
	delay.tap2_delay_ms = 270.0
	delay.tap2_level_db = -13.0
	delay.feedback_active = true
	delay.feedback_delay_ms = 200.0
	delay.feedback_level_db = -16.0
	AudioServer.add_bus_effect(bus_idx, delay)

	var reverb := AudioEffectReverb.new()
	reverb.room_size = 0.65
	reverb.damping = 0.55
	reverb.spread = 0.85
	reverb.wet = 0.35
	reverb.dry = 0.85
	AudioServer.add_bus_effect(bus_idx, reverb)

	return ECHO_BUS_NAME


static func play_echo_sfx(
	host: Node,
	world_pos: Vector2,
	stream: AudioStream,
	volume_db: float = -4.0,
	pitch_scale: float = 1.0
) -> void:
	_spawn_audio_2d(host, world_pos, stream, ensure_echo_bus(), volume_db, pitch_scale)


static func play_world_sfx(
	host: Node,
	world_pos: Vector2,
	stream: AudioStream,
	volume_db: float = -12.0,
	pitch_scale: float = 1.0
) -> void:
	_spawn_audio_2d(host, world_pos, stream, &"Master", volume_db, pitch_scale)


static func _spawn_audio_2d(
	host: Node,
	world_pos: Vector2,
	stream: AudioStream,
	bus_name: StringName,
	volume_db: float,
	pitch_scale: float
) -> void:
	if host == null or not host.is_inside_tree() or stream == null:
		return
	var container := _resolve_effect_parent(host)
	if container == null:
		return

	var player := AudioStreamPlayer2D.new()
	player.stream = stream
	player.bus = bus_name
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.global_position = world_pos
	player.finished.connect(player.queue_free)
	player.ready.connect(player.play, CONNECT_ONE_SHOT)
	container.add_child.call_deferred(player)


static func play_ui_sfx(
	host: Node,
	stream: AudioStream,
	volume_db: float = -6.0,
	pitch_scale: float = 1.0
) -> void:
	if host == null or not host.is_inside_tree() or stream == null:
		return
	var container := _resolve_effect_parent(host)
	if container == null:
		return

	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = &"Master"
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	player.finished.connect(player.queue_free)
	container.add_child(player)
	player.play()


static func hit_stop(host: Node, duration: float = 0.05, slow: float = 0.08) -> void:
	if host == null or not host.is_inside_tree() or duration <= 0.0:
		return
	var tree := host.get_tree()
	if tree == null:
		return

	_hit_stop_token += 1
	var my_token := _hit_stop_token
	Engine.time_scale = clampf(slow, 0.01, 1.0)
	await tree.create_timer(duration, true, false, true).timeout
	if my_token == _hit_stop_token:
		Engine.time_scale = 1.0


static func spawn_echo_pulse(
	host: Node,
	world_pos: Vector2,
	color: Color = Color(0.45, 0.88, 1.0, 0.92),
	max_radius: float = 52.0,
	duration: float = 0.55,
	light_energy: float = 1.3
) -> void:
	if host == null or not host.is_inside_tree():
		return
	var container := _resolve_effect_parent(host)
	if container == null:
		return

	var vfx := PULSE_VFX_SCENE.instantiate() as EchoPulseVfx
	if vfx == null:
		return
	vfx.global_position = world_pos
	vfx.ready.connect(func() -> void: vfx.play(color, max_radius, duration, light_energy), CONNECT_ONE_SHOT)
	container.add_child.call_deferred(vfx)


static func spawn_button_echo(
	host: Node,
	world_pos: Vector2,
	color: Color = Color(0.35, 0.95, 0.65, 0.92),
	sfx: AudioStream = null
) -> void:
	spawn_echo_pulse(host, world_pos, color, 44.0, 0.5, 1.45)
	var clip := sfx if sfx != null else DEFAULT_BUTTON_SFX
	play_echo_sfx(host, world_pos, clip, -6.0, randf_range(0.96, 1.04))


static func spawn_death_echo_burst(
	host: Node,
	world_pos: Vector2,
	sprite_frames: SpriteFrames = null,
	anim_name: StringName = &"idle_down",
	frame_idx: int = 0,
	death_sfx: AudioStream = null
) -> void:
	# Primary pale-blue echo shockwave + faint warm orange core flash (GEMA palette)
	spawn_echo_pulse(host, world_pos, Color(0.42, 0.86, 1.0, 0.95), 76.0, 0.75, 1.8)
	spawn_echo_pulse(host, world_pos, Color(1.0, 0.52, 0.18, 0.75), 34.0, 0.35, 1.1)

	play_echo_sfx(host, world_pos, DEFAULT_DEATH_HIT_SFX, -5.0, 0.92)
	var warp_clip := death_sfx if death_sfx != null else DEFAULT_DEATH_SFX
	play_echo_sfx(host, world_pos, warp_clip, -3.0, 0.95)

	if sprite_frames == null or host == null or not host.is_inside_tree():
		return
	var container := _resolve_effect_parent(host)
	if container == null:
		return

	var ghost := AnimatedSprite2D.new()
	ghost.sprite_frames = sprite_frames
	if sprite_frames.has_animation(anim_name):
		ghost.animation = anim_name
	ghost.frame = frame_idx
	ghost.pause()
	ghost.global_position = world_pos
	ghost.z_index = 15

	var mat := ShaderMaterial.new()
	mat.shader = DISSOLVE_SHADER
	mat.set_shader_parameter(&"progress", 0.0)
	mat.set_shader_parameter(&"edge_width", 0.14)
	mat.set_shader_parameter(&"pixel_scale", 24.0)
	mat.set_shader_parameter(&"burn_color", Color(0.28, 0.82, 1.0, 1.0))
	mat.set_shader_parameter(&"core_color", Color(0.82, 0.97, 1.0, 1.0))
	ghost.material = mat
	container.add_child(ghost)

	var tween := ghost.create_tween()
	tween.tween_method(
		func(p: float) -> void: mat.set_shader_parameter(&"progress", p),
		0.0,
		1.0,
		0.48
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(ghost.queue_free)


static func _resolve_effect_parent(host: Node) -> Node:
	var tree := host.get_tree()
	if tree == null:
		return null
	if tree.current_scene != null:
		return tree.current_scene
	return tree.root
