class_name EchoEffects
extends RefCounted
## Shared helper for Echo audio bus setup, reverberating SFX playback, and visual echo bursts.

const ECHO_BUS_NAME := &"Echo"
const PULSE_VFX_SCENE := preload("res://scenes/effects/echo_pulse_vfx.tscn")
const DISSOLVE_SHADER := preload("res://addons/offlineforge_2d_shaders/shaders/01_Combat_HitFX/dissolve_burn_edge.gdshader")
const GIBLET_TEXTURE := preload("res://assets/sprites/sci_fi_facility/giblet_variations.png")
const BLOOD_BURST_FRAMES := preload("res://resources/sprites/blood_burst_frames.tres")
const DEFAULT_BUTTON_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/08_UI_Chimes_Confirm/ui_chime_confirm_01.wav")
const DEFAULT_DEATH_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/09_SciFi_Portals_Magic/scifi_magic_teleport_01.wav")
const DEFAULT_DEATH_HIT_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/06_Hits_Damage/hit_damage_hurt_01.wav")
const DEFAULT_SUICIDE_SLASH_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/06_Hits_Damage/hit_damage_slash_01.wav")
const DEFAULT_SUICIDE_CRIT_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/06_Hits_Damage/hit_damage_crit_01.wav")
const DEFAULT_SUICIDE_FLESH_SFX := preload("res://assets/sprites/ledakan_dagaing.mp3")
const SUICIDE_FLESH_DELAY_SEC := 0.08
const PERSISTENT_GORE_GROUP := &"persistent_gore_decal"
const MAX_PERSISTENT_GORE_DECALS := 48
const SUICIDE_GORE_CHUNK_COUNT := 4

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
	player.ready.connect(player.play, CONNECT_ONE_SHOT)
	container.add_child.call_deferred(player)


static func hit_stop(host: Node, duration: float = 0.05, slow: float = 0.08, restore_scale: float = 1.0) -> void:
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
		Engine.time_scale = clampf(restore_scale, 0.01, 1.0)


static func cancel_time_scale_effects() -> void:
	_hit_stop_token += 1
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


## Caches initial scale, position, and material of a sprite before temporary spawn effects run.
static func cache_spawn_sprite_state(target_sprite: AnimatedSprite2D) -> void:
	if target_sprite == null or not is_instance_valid(target_sprite):
		return
	if not target_sprite.has_meta(&"_spawn_rest_scale"):
		target_sprite.set_meta(&"_spawn_rest_scale", target_sprite.scale)
	if not target_sprite.has_meta(&"_spawn_rest_pos"):
		target_sprite.set_meta(&"_spawn_rest_pos", target_sprite.position)
	if not target_sprite.has_meta(&"_spawn_rest_material"):
		target_sprite.set_meta(&"_spawn_rest_material", target_sprite.material)


## Restores cached sprite transform, visibility, and material after spawn animation completes or cancels.
static func restore_spawn_sprite_state(target_sprite: AnimatedSprite2D) -> void:
	if target_sprite == null or not is_instance_valid(target_sprite):
		return
	if target_sprite.has_meta(&"_spawn_rest_scale"):
		target_sprite.scale = target_sprite.get_meta(&"_spawn_rest_scale")
	if target_sprite.has_meta(&"_spawn_rest_pos"):
		target_sprite.position = target_sprite.get_meta(&"_spawn_rest_pos")
	if target_sprite.has_meta(&"_spawn_rest_material"):
		target_sprite.material = target_sprite.get_meta(&"_spawn_rest_material") as Material
	target_sprite.visible = true


## Plays a reverse-portal materialization effect (dissolve-in, squash-stretch settle, pulse, sparks, light surge, SFX).
static func spawn_portal_emerge(
	host: Node,
	target_sprite: AnimatedSprite2D,
	world_pos: Vector2,
	primary_color: Color = Color(0.35, 0.90, 0.95, 1.0),
	secondary_color: Color = Color(0.784, 0.616, 0.329, 1.0),
	duration: float = 0.42,
	sfx: AudioStream = DEFAULT_DEATH_SFX,
	play_sfx: bool = true
) -> Tween:
	if host == null or not host.is_inside_tree():
		return null

	var total_dur: float = maxf(duration, 0.16)
	spawn_echo_pulse(host, world_pos, Color(primary_color.r, primary_color.g, primary_color.b, 0.88), 44.0, maxf(total_dur * 1.2, 0.45), 1.45)
	spawn_echo_pulse(host, world_pos, Color(secondary_color.r, secondary_color.g, secondary_color.b, 0.72), 22.0, maxf(total_dur * 0.72, 0.26), 0.85)
	_spawn_emerge_sparks(host, world_pos, primary_color, secondary_color, total_dur)
	_pulse_nearby_pad_light(host, world_pos, total_dur)
	if play_sfx and sfx != null:
		play_echo_sfx(host, world_pos, sfx, -9.0, 1.14)

	if target_sprite == null or not is_instance_valid(target_sprite) or not target_sprite.is_inside_tree():
		return null

	cache_spawn_sprite_state(target_sprite)
	restore_spawn_sprite_state(target_sprite)

	var rest_scale: Vector2 = target_sprite.get_meta(&"_spawn_rest_scale")
	var rest_pos: Vector2 = target_sprite.get_meta(&"_spawn_rest_pos")

	var mat := ShaderMaterial.new()
	mat.shader = DISSOLVE_SHADER
	mat.set_shader_parameter(&"progress", 0.92)
	mat.set_shader_parameter(&"edge_width", 0.18)
	mat.set_shader_parameter(&"pixel_scale", 24.0)
	mat.set_shader_parameter(&"burn_color", secondary_color)
	mat.set_shader_parameter(&"core_color", primary_color.lightened(0.45))
	target_sprite.material = mat

	target_sprite.scale = Vector2(rest_scale.x * 0.35, rest_scale.y * 1.45)
	target_sprite.position = rest_pos + Vector2(0.0, 5.0)
	target_sprite.visible = true

	var pop_t: float = total_dur * 0.52
	var settle_t: float = total_dur * 0.48
	var emerge_tw := target_sprite.create_tween().set_parallel(true)
	emerge_tw.tween_method(
		func(p: float) -> void:
			if is_instance_valid(mat):
				mat.set_shader_parameter(&"progress", p),
		0.92,
		0.0,
		total_dur * 0.72
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	emerge_tw.tween_property(target_sprite, "scale", Vector2(rest_scale.x * 1.18, rest_scale.y * 0.84), pop_t).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	emerge_tw.tween_property(target_sprite, "position", rest_pos + Vector2(0.0, -2.0), pop_t).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	emerge_tw.chain().tween_property(target_sprite, "scale", rest_scale, settle_t).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	emerge_tw.parallel().tween_property(target_sprite, "position", rest_pos, settle_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	emerge_tw.chain().tween_callback(func() -> void:
		restore_spawn_sprite_state(target_sprite)
	)
	return emerge_tw


static func _spawn_emerge_sparks(
	host: Node,
	world_pos: Vector2,
	primary_color: Color,
	secondary_color: Color,
	duration: float
) -> void:
	var container := _resolve_effect_parent(host)
	if container == null:
		return

	var sparks := CPUParticles2D.new()
	var unshaded_mat := CanvasItemMaterial.new()
	unshaded_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	sparks.material = unshaded_mat
	sparks.z_index = 16
	sparks.global_position = world_pos + Vector2(0.0, 2.0)
	sparks.one_shot = true
	sparks.explosiveness = 0.85
	sparks.amount = 14
	var life: float = clampf(duration * 0.95, 0.28, 0.65)
	sparks.lifetime = life
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparks.emission_rect_extents = Vector2(7.0, 3.0)
	sparks.direction = Vector2(0.0, -1.0)
	sparks.spread = 36.0
	sparks.gravity = Vector2(0.0, -10.0)
	sparks.initial_velocity_min = 16.0
	sparks.initial_velocity_max = 38.0
	sparks.damping_min = 24.0
	sparks.damping_max = 48.0
	sparks.scale_amount_min = 1.2
	sparks.scale_amount_max = 2.4

	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	ramp.colors = PackedColorArray([
		Color(primary_color.r, primary_color.g, primary_color.b, 1.0),
		Color(secondary_color.r, secondary_color.g, secondary_color.b, 0.85),
		Color(secondary_color.r, secondary_color.g, secondary_color.b, 0.0),
	])
	sparks.color_ramp = ramp
	container.add_child.call_deferred(sparks)
	sparks.ready.connect(func() -> void:
		sparks.emitting = true
		var clean_tw := sparks.create_tween()
		clean_tw.tween_interval(life + 0.15)
		clean_tw.tween_callback(sparks.queue_free)
	, CONNECT_ONE_SHOT)


static func _pulse_nearby_pad_light(host: Node, world_pos: Vector2, duration: float) -> void:
	var search_root := _resolve_effect_parent(host)
	if search_root == null:
		return
	var pad_light: PointLight2D = null
	var spawn_node := search_root.find_child("Spawn", true, false) as Node2D
	if spawn_node != null and spawn_node.global_position.distance_to(world_pos) <= 26.0:
		pad_light = _find_child_point_light(spawn_node)
	if pad_light == null:
		for cp in search_root.find_children("*", "Checkpoint", true, false):
			if cp is Node2D and (cp as Node2D).global_position.distance_to(world_pos) <= 26.0:
				pad_light = _find_child_point_light(cp)
				if pad_light != null:
					break
	if pad_light == null or not is_instance_valid(pad_light):
		return

	if not pad_light.has_meta(&"_spawn_base_energy"):
		pad_light.set_meta(&"_spawn_base_energy", pad_light.energy)
	var base_energy: float = float(pad_light.get_meta(&"_spawn_base_energy"))
	var peak_energy: float = maxf(base_energy * 1.85, base_energy + 0.75)
	pad_light.energy = peak_energy
	var light_tw := pad_light.create_tween()
	light_tw.tween_property(pad_light, "energy", base_energy, maxf(duration, 0.25)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


static func _find_child_point_light(parent_node: Node) -> PointLight2D:
	for child in parent_node.get_children():
		if child is PointLight2D:
			return child as PointLight2D
	return null


static func spawn_death_echo_burst(
	host: Node,
	world_pos: Vector2,
	sprite_frames: SpriteFrames = null,
	anim_name: StringName = &"idle_down",
	frame_idx: int = 0,
	death_sfx: AudioStream = null,
	emit_echo_flash: bool = false
) -> void:
	if emit_echo_flash:
		# Primary pale-blue echo shockwave + faint warm orange core flash (GEMA palette)
		spawn_echo_pulse(host, world_pos, Color(0.42, 0.86, 1.0, 0.95), 76.0, 0.75, 1.8)
		spawn_echo_pulse(host, world_pos, Color(1.0, 0.52, 0.18, 0.75), 34.0, 0.35, 1.1)

	play_echo_sfx(host, world_pos, DEFAULT_DEATH_HIT_SFX, -5.0, 0.92)
	var warp_clip := death_sfx if death_sfx != null else DEFAULT_DEATH_SFX
	play_echo_sfx(host, world_pos, warp_clip, -3.0, 0.95)

	spawn_blood_burst(host, world_pos)
	_spawn_floor_blood_splatter(host, world_pos, 1)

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


static func resolve_facing_suffix(anim_name: StringName, fallback_dir: String = "down") -> String:
	var anim_str := String(anim_name)
	for suffix in ["down", "up", "left", "right"]:
		if anim_str == suffix or anim_str.ends_with("_" + suffix):
			return suffix
	return fallback_dir


static func spawn_blood_burst(host: Node, world_pos: Vector2) -> Node2D:
	if host == null or not host.is_inside_tree():
		return null
	var container := _resolve_effect_parent(host)
	if container == null:
		return null

	var burst_root := Node2D.new()
	burst_root.global_position = world_pos
	burst_root.z_index = 16
	container.add_child(burst_root)

	var unshaded_mat := CanvasItemMaterial.new()
	unshaded_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	if BLOOD_BURST_FRAMES != null:
		var blood_sprite := AnimatedSprite2D.new()
		blood_sprite.sprite_frames = BLOOD_BURST_FRAMES
		var anim_names := PackedStringArray(["burst_1", "burst_2", "burst_3"])
		var chosen := StringName(anim_names[randi() % anim_names.size()])
		blood_sprite.animation = chosen
		blood_sprite.scale = Vector2(0.58, 0.58)
		blood_sprite.modulate = Color(0.85, 0.85, 0.85, 1.0)
		blood_sprite.material = unshaded_mat
		blood_sprite.flip_h = randf() < 0.5
		blood_sprite.rotation = randf_range(-0.35, 0.35)
		blood_sprite.animation_finished.connect(func() -> void:
			if is_instance_valid(blood_sprite):
				blood_sprite.visible = false
		, CONNECT_ONE_SHOT)
		burst_root.add_child(blood_sprite)
		blood_sprite.play(chosen)

	var droplets := CPUParticles2D.new()
	droplets.material = unshaded_mat
	droplets.one_shot = true
	droplets.explosiveness = 0.95
	droplets.amount = 18
	droplets.lifetime = 0.38
	droplets.direction = Vector2.ZERO
	droplets.spread = 180.0
	droplets.gravity = Vector2(0.0, 48.0)
	droplets.initial_velocity_min = 22.0
	droplets.initial_velocity_max = 62.0
	droplets.damping_min = 95.0
	droplets.damping_max = 155.0
	droplets.scale_amount_min = 1.4
	droplets.scale_amount_max = 2.8
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(0.86, 0.08, 0.10, 1.0), Color(0.52, 0.03, 0.05, 0.0)])
	droplets.color_ramp = ramp
	burst_root.add_child(droplets)
	droplets.emitting = true

	var cleanup_tw := burst_root.create_tween()
	cleanup_tw.tween_interval(0.95)
	cleanup_tw.tween_callback(burst_root.queue_free)
	return burst_root


static func _play_delayed_world_sfx(
	host: Node,
	world_pos: Vector2,
	stream: AudioStream,
	delay_sec: float,
	volume_db: float = -3.0,
	pitch_scale: float = 1.0
) -> void:
	if host == null or not host.is_inside_tree() or stream == null:
		return
	if delay_sec <= 0.0:
		play_world_sfx(host, world_pos, stream, volume_db, pitch_scale)
		return
	var tree := host.get_tree()
	if tree == null:
		return
	var host_ref: WeakRef = weakref(host)
	await tree.create_timer(delay_sec, true, false, true).timeout
	var host_obj: Variant = host_ref.get_ref()
	if host_obj is Node and (host_obj as Node).is_inside_tree():
		play_world_sfx(host_obj as Node, world_pos, stream, volume_db, pitch_scale)


static func spawn_suicide_shot_impact(
	host: Node,
	world_pos: Vector2,
	_death_sfx: AudioStream = null,
	flesh_explosion_sfx: AudioStream = null
) -> void:
	# Crimson self-sacrifice ring + pale-blue Echo shockwave
	spawn_echo_pulse(host, world_pos, Color(0.95, 0.20, 0.16, 0.95), 54.0, 0.44, 1.75)
	spawn_echo_pulse(host, world_pos, Color(0.42, 0.86, 1.0, 0.92), 78.0, 0.78, 1.55)

	play_world_sfx(host, world_pos, DEFAULT_SUICIDE_SLASH_SFX, -5.0, 0.94)
	play_echo_sfx(host, world_pos, DEFAULT_SUICIDE_CRIT_SFX, -4.0, 0.86)
	var flesh_clip := flesh_explosion_sfx if flesh_explosion_sfx != null else DEFAULT_SUICIDE_FLESH_SFX
	_play_delayed_world_sfx(host, world_pos, flesh_clip, SUICIDE_FLESH_DELAY_SEC, -3.0, randf_range(0.96, 1.04))

	spawn_blood_burst(host, world_pos)
	_spawn_floor_blood_splatter(host, world_pos, SUICIDE_GORE_CHUNK_COUNT)


static func _spawn_floor_blood_splatter(host: Node, world_pos: Vector2, chunk_count: int = 1) -> void:
	if host == null or not host.is_inside_tree():
		return
	var container := _resolve_effect_parent(host)
	var tree := host.get_tree()
	if container == null or tree == null:
		return

	var count := maxi(1, chunk_count)
	_enforce_gore_cap(tree, count)

	var base_frame := randi() % 4
	var scatter_total := maxi(1, count - 1)
	var origin := world_pos + Vector2(0.0, 3.5)

	for i in range(count):
		var splatter := Sprite2D.new()
		splatter.texture = GIBLET_TEXTURE
		splatter.hframes = 4
		splatter.frame = (base_frame + i) % 4
		splatter.z_index = -2
		splatter.flip_h = randf() < 0.5
		splatter.add_to_group(PERSISTENT_GORE_GROUP)

		if i == 0:
			splatter.global_position = world_pos + Vector2(0.0, 4.0)
			splatter.scale = Vector2(0.4, 0.4)
			var center_scale := Vector2.ONE * randf_range(1.05, 1.22)
			container.add_child(splatter)

			var center_tw := splatter.create_tween()
			center_tw.tween_property(splatter, "scale", center_scale, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			center_tw.tween_property(splatter, "modulate", Color(0.84, 0.74, 0.74, 0.94), 1.4).set_ease(Tween.EASE_OUT)
		else:
			var angle := (float(i - 1) / float(scatter_total)) * TAU + randf_range(-0.45, 0.45)
			var dist := randf_range(8.0, 15.0)
			var target_pos := origin + Vector2.from_angle(angle) * dist
			var chunk_scale := Vector2.ONE * randf_range(0.72, 0.96)
			splatter.flip_v = randf() < 0.35
			splatter.rotation = randf_range(-0.45, 0.45)
			splatter.global_position = world_pos + Vector2(0.0, 1.0)
			splatter.scale = Vector2(0.35, 0.35)
			container.add_child(splatter)

			var chunk_tw := splatter.create_tween().set_parallel(true)
			chunk_tw.tween_property(splatter, "global_position", target_pos, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			chunk_tw.tween_property(splatter, "scale", chunk_scale, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			chunk_tw.chain().tween_property(splatter, "modulate", Color(0.86, 0.76, 0.76, 0.92), 1.4).set_ease(Tween.EASE_OUT)


static func _enforce_gore_cap(tree: SceneTree, incoming_count: int) -> void:
	var existing := tree.get_nodes_in_group(PERSISTENT_GORE_GROUP)
	var excess := existing.size() + incoming_count - MAX_PERSISTENT_GORE_DECALS
	if excess <= 0:
		return
	for i in range(mini(excess, existing.size())):
		var decal := existing[i]
		if is_instance_valid(decal):
			decal.remove_from_group(PERSISTENT_GORE_GROUP)
			decal.queue_free()


static func spawn_suicide_corpse_dissolve(
	host: Node,
	world_pos: Vector2,
	sprite_frames: SpriteFrames,
	anim_name: StringName = &"shoot_down",
	frame_idx: int = 0
) -> AnimatedSprite2D:
	if sprite_frames == null or host == null or not host.is_inside_tree():
		return null
	var container := _resolve_effect_parent(host)
	if container == null:
		return null

	var corpse := AnimatedSprite2D.new()
	corpse.sprite_frames = sprite_frames
	if sprite_frames.has_animation(anim_name):
		corpse.animation = anim_name
	var frame_count := sprite_frames.get_frame_count(corpse.animation) if sprite_frames.has_animation(corpse.animation) else 1
	corpse.frame = clampi(frame_idx, 0, maxi(0, frame_count - 1))
	corpse.pause()
	corpse.global_position = world_pos
	corpse.z_index = 15
	container.add_child(corpse)
	_attach_suicide_dissolve(corpse)
	return corpse


static func _attach_suicide_dissolve(corpse: AnimatedSprite2D) -> void:
	if corpse == null or not is_instance_valid(corpse):
		return
	var dissolve_mat := ShaderMaterial.new()
	dissolve_mat.shader = DISSOLVE_SHADER
	dissolve_mat.set_shader_parameter(&"progress", 0.0)
	dissolve_mat.set_shader_parameter(&"edge_width", 0.16)
	dissolve_mat.set_shader_parameter(&"pixel_scale", 24.0)
	dissolve_mat.set_shader_parameter(&"burn_color", Color(0.95, 0.24, 0.16, 1.0))
	dissolve_mat.set_shader_parameter(&"core_color", Color(0.55, 0.92, 1.0, 1.0))
	corpse.material = dissolve_mat

	var corpse_tw := corpse.create_tween()
	corpse_tw.tween_method(
		func(p: float) -> void: dissolve_mat.set_shader_parameter(&"progress", p),
		0.0,
		1.0,
		0.38
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	corpse_tw.tween_callback(corpse.queue_free)


static func spawn_suicide_echo_burst(
	host: Node,
	world_pos: Vector2,
	sprite_frames: SpriteFrames = null,
	anim_name: StringName = &"idle_down",
	frame_idx: int = 0,
	death_sfx: AudioStream = null,
	shoot_anim_prefix: String = "shoot_",
	shot_frame: int = 3,
	flesh_explosion_sfx: AudioStream = null
) -> AnimatedSprite2D:
	if host == null or not host.is_inside_tree():
		return null
	var container := _resolve_effect_parent(host)
	if container == null:
		return null

	var shoot_anim := StringName(shoot_anim_prefix + resolve_facing_suffix(anim_name)) if not shoot_anim_prefix.is_empty() else &""
	if sprite_frames != null and shoot_anim != &"" and sprite_frames.has_animation(shoot_anim):
		var frame_count := sprite_frames.get_frame_count(shoot_anim)
		var trigger_frame := clampi(shot_frame, 0, maxi(0, frame_count - 1))
		var corpse := AnimatedSprite2D.new()
		corpse.sprite_frames = sprite_frames
		corpse.global_position = world_pos
		corpse.z_index = 15
		container.add_child(corpse)

		var state := {"impact_fired": false}
		var host_ref: WeakRef = weakref(host)
		var fire_impact := func() -> void:
			if state["impact_fired"]:
				return
			state["impact_fired"] = true
			var host_obj: Variant = host_ref.get_ref()
			if host_obj is Node and (host_obj as Node).is_inside_tree():
				spawn_suicide_shot_impact(host_obj as Node, world_pos, death_sfx, flesh_explosion_sfx)

		corpse.frame_changed.connect(func() -> void:
			if is_instance_valid(corpse) and corpse.animation == shoot_anim and corpse.frame >= trigger_frame:
				fire_impact.call()
		)
		corpse.animation_finished.connect(func() -> void:
			if not is_instance_valid(corpse) or not corpse.is_inside_tree():
				return
			fire_impact.call()
			corpse.pause()
			corpse.frame = maxi(0, frame_count - 1)
			_attach_suicide_dissolve(corpse)
		, CONNECT_ONE_SHOT)

		corpse.play(shoot_anim)
		if corpse.frame >= trigger_frame:
			fire_impact.call()
		return corpse

	spawn_suicide_shot_impact(host, world_pos, death_sfx, flesh_explosion_sfx)
	return spawn_suicide_corpse_dissolve(host, world_pos, sprite_frames, anim_name, frame_idx)


static func _resolve_effect_parent(host: Node) -> Node:
	var tree := host.get_tree()
	if tree == null:
		return null
	if tree.current_scene != null:
		return tree.current_scene
	return tree.root
