extends SceneTree

var _failures: Array[String] = []
var _passed: int = 0


func _init() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	await _test_project_inputs_and_layers()
	_test_game_manager_contract()
	await _test_echo_clone_hold_without_radar()
	_test_character_collision_layers()
	await _test_player_sprint_and_stamina_hud()
	await _test_echo_recorder_spawns_hold_echo()
	await _test_suicide_shoot_animation_and_shot_frame()
	await _test_suicide_blood_vfx_and_flesh_sfx()
	await _test_hazard_death_effects_toggle()
	await _test_echo_recorder_cooldown_and_death_during_cd()
	await _test_guard_ai_anti_gocek_and_lure()
	await _test_guard_disengages_when_gate_locks()
	await _test_guard_avoids_and_retreats_from_active_laser()
	await _test_pressure_plate_and_bulkhead_gate()
	await _test_wires_terminals_and_portals()
	await _test_game_feel_camera_and_hit_stop()
	await _test_echo_idle_expire_and_guard_return()
	await _test_guard_prefers_closer_echo_over_player()
	await _test_props_and_level03_dressing()
	await _test_level03_real_physics_door_passthrough()
	await _test_traps_and_acoustic_alerts()
	await _test_checkpoint_and_level05()
	await _test_music_transitions_ending_and_credits()
	await _test_pause_menu()
	await _test_save_system()
	await _test_existing_scenes_load_cleanly()
	await _cleanup_root_effects()

	if _failures.is_empty():
		print("ALL TESTS PASSED: %d assertions" % _passed)
		quit(0)
	else:
		for msg in _failures:
			push_error("FAIL: " + msg)
		print("TESTS FAILED: %d failed, %d passed" % [_failures.size(), _passed])
		quit(1)


func _assert_true(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
	else:
		_failures.append(label)


func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failures.append("%s (expected=%s, actual=%s)" % [label, str(expected), str(actual)])


func _test_project_inputs_and_layers() -> void:
	_assert_true(InputMap.has_action(&"reset_level"), "InputMap has reset_level action")
	_assert_true(InputMap.has_action(&"sprint"), "InputMap has sprint action")
	_assert_true(not InputMap.has_action(&"pause"), "InputMap does not define unused pause action")
	_assert_eq(ProjectSettings.get_setting("layer_names/2d_physics/layer_1", ""), "World", "Layer 1 is World")
	_assert_eq(ProjectSettings.get_setting("layer_names/2d_physics/layer_2", ""), "Player", "Layer 2 is Player")
	_assert_eq(ProjectSettings.get_setting("layer_names/2d_physics/layer_3", ""), "Echo", "Layer 3 is Echo")
	_assert_eq(ProjectSettings.get_setting("layer_names/2d_physics/layer_4", ""), "Enemy", "Layer 4 is Enemy")
	_assert_eq(ProjectSettings.get_setting("layer_names/2d_physics/layer_5", ""), "Interactable", "Layer 5 is Interactable")


func _test_game_manager_contract() -> void:
	var gm := root.get_node_or_null("GameManager")
	_assert_true(gm != null, "GameManager autoload exists at /root/GameManager")
	if gm == null:
		return
	_assert_true(gm.has_method(&"restart_current_level"), "GameManager has restart_current_level")
	_assert_true(gm.has_method(&"transition_to_scene"), "GameManager has transition_to_scene")
	_assert_true(gm.has_method(&"transition_to_packed"), "GameManager has transition_to_packed")
	_assert_true(gm.has_method(&"set_reduce_screen_shake"), "GameManager has set_reduce_screen_shake")
	gm.register_echo_created()
	gm.register_player_death()
	_assert_eq(gm.total_echoes_created, 1, "GameManager tracks echoes created")
	_assert_eq(gm.total_deaths, 1, "GameManager tracks deaths")
	gm.reset_run_stats()
	_assert_eq(gm.total_echoes_created, 0, "GameManager resets run stats")


class MockSoundListener extends Node:
	var pulse_count: int = 0

	func _ready() -> void:
		add_to_group(&"sound_listeners")

	func on_acoustic_pulse(_source_pos: Vector2, _radius: float, _source: Node2D) -> void:
		pulse_count += 1


func _test_echo_clone_hold_without_radar() -> void:
	var echo_scene := load("res://scenes/characters/echo_clone.tscn") as PackedScene
	_assert_true(echo_scene != null, "echo_clone.tscn loads")
	if echo_scene == null:
		return

	var listener := MockSoundListener.new()
	root.add_child(listener)

	var echo := echo_scene.instantiate() as EchoClone
	root.add_child(echo)
	echo.visual_pulse_interval = 0.05
	var samples: Array[Dictionary] = [
		{"pos": Vector2(0, 0), "anim": &"walk_right", "frame": 0, "interact": false},
		{"pos": Vector2(64, 16), "anim": &"walk_right", "frame": 1, "interact": false},
	]
	echo.setup(samples, null, EchoClone.ReplayMode.HOLD_FINAL)

	for _i in range(4):
		echo._physics_process(0.05)

	_assert_eq(echo.global_position, Vector2(64, 16), "EchoClone HOLD_FINAL stays at final sample")
	_assert_true(echo.is_holding(), "EchoClone reports holding at final position")
	_assert_eq(listener.pulse_count, 0, "EchoClone does not broadcast aggro radar pulses")

	echo.queue_free()
	listener.queue_free()
	await process_frame


func _test_character_collision_layers() -> void:
	var mc_scene := load("res://scenes/characters/mc.tscn") as PackedScene
	var echo_scene := load("res://scenes/characters/echo_clone.tscn") as PackedScene
	var mc := mc_scene.instantiate() as CharacterBody2D
	var echo := echo_scene.instantiate() as CharacterBody2D
	_assert_eq(mc.collision_layer, 2, "MC collision_layer is Player (2)")
	_assert_eq(mc.collision_mask, 1, "MC collision_mask is World (1)")
	_assert_eq(echo.collision_layer, 4, "EchoClone collision_layer is Echo (4)")
	_assert_eq(echo.collision_mask, 1, "EchoClone collision_mask collides with World walls/gates only (1)")

	var mc_sprite := mc.get_node("AnimatedSprite2D") as AnimatedSprite2D
	var echo_sprite := echo.get_node("AnimatedSprite2D") as AnimatedSprite2D
	_assert_true(mc_sprite.sprite_frames != null, "MC has SpriteFrames assigned")
	if mc_sprite.sprite_frames != null:
		_assert_eq(mc_sprite.sprite_frames.resource_path, "res://resources/sprites/inspector_frames.tres", "MC uses inspector_frames.tres")
		for anim_name in [&"idle_down", &"idle_up", &"idle_left", &"idle_right", &"walk_down", &"walk_up", &"walk_left", &"walk_right"]:
			_assert_true(mc_sprite.sprite_frames.has_animation(anim_name), "MC SpriteFrames has animation " + String(anim_name))
			var frame_tex := mc_sprite.sprite_frames.get_frame_texture(anim_name, 0) as AtlasTexture
			_assert_true(frame_tex != null and frame_tex.atlas != null, "MC animation frame uses AtlasTexture: " + String(anim_name))
			if frame_tex != null and frame_tex.atlas != null:
				_assert_true(frame_tex.region.end.x <= frame_tex.atlas.get_width() and frame_tex.region.end.y <= frame_tex.atlas.get_height(), "MC frame region fits inside spritesheet: " + String(anim_name))
		for shoot_anim in [&"shoot_down", &"shoot_up", &"shoot_left", &"shoot_right"]:
			_assert_true(mc_sprite.sprite_frames.has_animation(shoot_anim), "MC SpriteFrames has shooting animation " + String(shoot_anim))
			_assert_eq(mc_sprite.sprite_frames.get_frame_count(shoot_anim), 8, "Shooting animation has 8 frames: " + String(shoot_anim))
			_assert_eq(mc_sprite.sprite_frames.get_animation_loop(shoot_anim), false, "Shooting animation does not loop: " + String(shoot_anim))
			for f_idx in range(mc_sprite.sprite_frames.get_frame_count(shoot_anim)):
				var s_tex := mc_sprite.sprite_frames.get_frame_texture(shoot_anim, f_idx) as AtlasTexture
				_assert_true(s_tex != null and s_tex.atlas != null, "Shooting frame uses AtlasTexture: %s[%d]" % [String(shoot_anim), f_idx])
				if s_tex != null and s_tex.atlas != null:
					_assert_true(s_tex.region.end.x <= s_tex.atlas.get_width() and s_tex.region.end.y <= s_tex.atlas.get_height(), "Shooting frame fits inside spritesheet: %s[%d]" % [String(shoot_anim), f_idx])
	if echo_sprite.sprite_frames != null:
		_assert_eq(echo_sprite.sprite_frames.resource_path, "res://resources/sprites/inspector_frames.tres", "EchoClone fallback uses inspector_frames.tres")

	mc.queue_free()
	echo.queue_free()


func _test_echo_recorder_spawns_hold_echo() -> void:
	var mc_scene := load("res://scenes/characters/mc.tscn") as PackedScene
	var container := Node2D.new()
	root.add_child(container)
	var mc := mc_scene.instantiate() as CharacterBody2D
	mc.position = Vector2(10, 10)
	container.add_child(mc)

	var rec := mc.get_node("EchoRecorderComponent") as EchoRecorderComponent
	rec.respawn_delay = 0.0
	rec.set_spawn_position(Vector2(10, 10))
	mc.global_position = Vector2(42, 10)
	rec._physics_process(0.016)
	await rec.die(true)

	_assert_eq(rec.get_active_echo_count(), 1, "EchoRecorderComponent spawns 1 echo after sacrifice")
	_assert_eq(rec.get_cycle_count(), 1, "EchoRecorderComponent increments cycle count")
	_assert_eq(mc.global_position, Vector2(10, 10), "MC respawns at spawn position")

	rec.clear_echoes()
	container.queue_free()
	await process_frame


func _test_suicide_shoot_animation_and_shot_frame() -> void:
	var mc_scene := load("res://scenes/characters/mc.tscn") as PackedScene
	var container := Node2D.new()
	root.add_child(container)
	var mc := mc_scene.instantiate() as CharacterBody2D
	mc.position = Vector2(10, 10)
	container.add_child(mc)

	var mover := mc.get_node("Mover4DirComponent") as Mover4DirComponent
	var mc_sprite := mc.get_node("AnimatedSprite2D") as AnimatedSprite2D
	var rec := mc.get_node("EchoRecorderComponent") as EchoRecorderComponent
	rec.respawn_delay = 0.1
	rec.death_sfx = null
	rec.set_spawn_position(Vector2(10, 10))
	mover.face_direction(Vector2.LEFT)
	mc.global_position = Vector2(50, 10)
	rec._physics_process(0.016)

	_assert_eq(rec.suicide_shot_frame, 3, "EchoRecorderComponent defaults suicide_shot_frame to muzzle-flash frame 3")
	_assert_eq(mc_sprite.animation, &"idle_left", "MC faces left before self-sacrifice")

	var respawn_state := {"done": false}
	rec.respawned.connect(func(_pos: Vector2) -> void: respawn_state["done"] = true, CONNECT_ONE_SHOT)
	rec.die(true)

	_assert_eq(mc.visible, true, "MC stays visible during AnimatedSprite2D shooting animation")
	_assert_eq(mc_sprite.animation, &"shoot_left", "MC AnimatedSprite2D plays directional shoot_left animation")
	_assert_eq(mc_sprite.is_playing(), true, "MC AnimatedSprite2D actively plays shoot_left")
	_assert_eq(mc.is_in_group(&"player"), false, "MC leaves player group while dying")

	var safety := 0
	while not respawn_state["done"] and safety < 180:
		await process_frame
		safety += 1

	_assert_true(bool(respawn_state["done"]), "MC completes shoot animation and respawns")
	_assert_eq(mc.global_position, Vector2(10, 10), "MC respawns at spawn after shoot animation")
	_assert_eq(mc_sprite.animation, &"idle_left", "MC restores directional idle animation after respawn")
	_assert_eq(mc.is_in_group(&"player"), true, "MC rejoins player group after respawn")
	_assert_eq(rec.get_active_echo_count(), 1, "Echo spawns cleanly after shoot animation")

	var burst_corpse := EchoEffects.spawn_suicide_echo_burst(
		container,
		Vector2(30, 30),
		mc_sprite.sprite_frames,
		&"walk_right",
		1,
		null
	)
	_assert_true(burst_corpse != null, "EchoEffects spawns AnimatedSprite2D corpse for shoot animation")
	if burst_corpse != null:
		_assert_eq(burst_corpse.animation, &"shoot_right", "EchoEffects selects directional shoot_right animation")
		_assert_eq(burst_corpse.is_playing(), true, "EchoEffects corpse plays shoot_right animation")
		_assert_true(is_zero_approx(burst_corpse.rotation), "EchoEffects does not hardcode fake corpse rotation")

	rec.clear_echoes()
	container.queue_free()
	await process_frame


func _test_suicide_blood_vfx_and_flesh_sfx() -> void:
	var blood_res_path := "res://resources/sprites/blood_burst_frames.tres"
	var blood_frames := load(blood_res_path) as SpriteFrames if ResourceLoader.exists(blood_res_path) else null
	_assert_true(blood_frames != null, "Blood burst SpriteFrames resource loads cleanly")
	if blood_frames != null:
		for anim_name in [&"burst_1", &"burst_2", &"burst_3"]:
			_assert_true(blood_frames.has_animation(anim_name), "Blood SpriteFrames has animation " + String(anim_name))
			if blood_frames.has_animation(anim_name):
				_assert_eq(blood_frames.get_animation_loop(anim_name), false, "Blood animation does not loop: " + String(anim_name))
				for idx in range(blood_frames.get_frame_count(anim_name)):
					var tex := blood_frames.get_frame_texture(anim_name, idx) as AtlasTexture
					_assert_true(tex != null and tex.region != Rect2(500, 400, 100, 100), "Blood animation excludes stray frame 29: %s[%d]" % [String(anim_name), idx])

	var mc_scene := load("res://scenes/characters/mc.tscn") as PackedScene
	var mc := mc_scene.instantiate() as CharacterBody2D
	var rec := mc.get_node("EchoRecorderComponent") as EchoRecorderComponent
	var flesh_sfx: Variant = rec.get(&"suicide_flesh_explosion_sfx")
	_assert_true(flesh_sfx is AudioStream and (flesh_sfx as AudioStream).resource_path == "res://assets/sprites/ledakan_dagaing.mp3", "EchoRecorderComponent defaults suicide_flesh_explosion_sfx to ledakan_dagaing.mp3")
	_assert_eq(rec.get(&"play_hazard_death_effects"), true, "EchoRecorderComponent defaults play_hazard_death_effects to true")
	mc.queue_free()

	await _cleanup_root_effects()
	var container := Node2D.new()
	root.add_child(container)
	var teleport_sfx := load("res://assets/audio/sfx/free_game_sfx_sampler/09_SciFi_Portals_Magic/scifi_magic_teleport_01.wav") as AudioStream
	EchoEffects.spawn_suicide_shot_impact(container, Vector2(40, 40), teleport_sfx)
	await process_frame

	var found_blood_sprite := false
	var found_blood_particles := false
	var found_teleport_audio := false
	for child in root.get_children():
		if child.name == &"GameManager" or child.name == &"MusicManager" or child == container:
			continue
		if child is AudioStreamPlayer2D and (child as AudioStreamPlayer2D).stream == teleport_sfx:
			found_teleport_audio = true
		if child is AnimatedSprite2D and (child as AnimatedSprite2D).sprite_frames == blood_frames and blood_frames != null:
			found_blood_sprite = true
		if child is CPUParticles2D:
			found_blood_particles = true
		for sub in child.get_children():
			if sub is AnimatedSprite2D and (sub as AnimatedSprite2D).sprite_frames == blood_frames and blood_frames != null:
				found_blood_sprite = true
			if sub is CPUParticles2D:
				found_blood_particles = true

	_assert_true(found_blood_sprite, "Shoot impact spawns animated blood burst from NEw pack blood")
	_assert_true(found_blood_particles, "Shoot impact spawns CPUParticles2D blood droplets")
	_assert_eq(found_teleport_audio, false, "Shoot impact does not play scifi_magic_teleport_01.wav")

	await create_timer(0.14).timeout
	var found_flesh_audio := false
	for child in root.get_children():
		if child is AudioStreamPlayer2D:
			var stream := (child as AudioStreamPlayer2D).stream
			if stream != null and stream.resource_path == "res://assets/sprites/ledakan_dagaing.mp3":
				found_flesh_audio = true
	_assert_true(found_flesh_audio, "Shoot impact plays ledakan_dagaing.mp3 after shot sound")

	container.queue_free()
	await _cleanup_root_effects()


func _test_hazard_death_effects_toggle() -> void:
	await _cleanup_root_effects()
	var mc_scene := load("res://scenes/characters/mc.tscn") as PackedScene
	var laser_scene := load("res://scenes/interactables/laser_trap.tscn") as PackedScene
	var blood_frames := load("res://resources/sprites/blood_burst_frames.tres") as SpriteFrames
	var container := Node2D.new()
	root.add_child(container)

	var mc := mc_scene.instantiate() as CharacterBody2D
	mc.position = Vector2(10, 10)
	container.add_child(mc)
	var rec := mc.get_node("EchoRecorderComponent") as EchoRecorderComponent
	rec.respawn_delay = 0.08
	rec.set_spawn_position(Vector2(10, 10))
	mc.global_position = Vector2(52, 24)
	rec._physics_process(0.016)

	var laser := laser_scene.instantiate() as LaserTrap
	laser.position = Vector2(52, 24)
	laser.play_sfx = false
	container.add_child(laser)

	# 1. Default ON: plays blood burst, blood particles, floor splatter, dissolve, and death SFX without EchoPulseVfx flash or flesh explosion.
	var respawn_state := {"done": false}
	rec.respawned.connect(func(_pos: Vector2) -> void: respawn_state["done"] = true, CONNECT_ONE_SHOT)
	laser.kill_zone._try_kill_body(mc)
	await process_frame

	var pulse_count := 0
	var dissolve_count := 0
	var found_blood_sprite := false
	var found_blood_particles := false
	var found_floor_splatter := false
	var death_audio_count := 0
	var flesh_audio_count := 0
	for child in root.get_children():
		if child.name == &"GameManager" or child.name == &"MusicManager" or child == container:
			continue
		if child is EchoPulseVfx:
			pulse_count += 1
		elif child is AnimatedSprite2D:
			var anim_spr := child as AnimatedSprite2D
			if anim_spr.sprite_frames == blood_frames:
				found_blood_sprite = true
			else:
				dissolve_count += 1
		elif child is Sprite2D and (child as Sprite2D).texture == EchoEffects.GIBLET_TEXTURE:
			found_floor_splatter = true
		elif child is CPUParticles2D:
			found_blood_particles = true
		elif child is AudioStreamPlayer2D:
			death_audio_count += 1
			var stream := (child as AudioStreamPlayer2D).stream
			if stream != null and stream.resource_path == "res://assets/sprites/ledakan_dagaing.mp3":
				flesh_audio_count += 1
		for sub in child.get_children():
			if sub is AnimatedSprite2D and (sub as AnimatedSprite2D).sprite_frames == blood_frames:
				found_blood_sprite = true
			elif sub is CPUParticles2D:
				found_blood_particles = true

	_assert_eq(pulse_count, 0, "Laser/enemy death does not spawn EchoPulseVfx flash")
	_assert_eq(dissolve_count, 1, "Laser/enemy death plays dissolve ghost when play_hazard_death_effects is true")
	_assert_true(found_blood_sprite, "Laser/enemy death spawns animated blood burst from NEw pack blood")
	_assert_true(found_blood_particles, "Laser/enemy death spawns CPUParticles2D blood droplets")
	_assert_true(found_floor_splatter, "Laser/enemy death spawns floor blood splatter decal")
	_assert_true(death_audio_count >= 1, "Laser/enemy death plays hurt/warp death SFX when enabled")
	_assert_eq(flesh_audio_count, 0, "Laser/enemy death does not play ledakan_dagaing.mp3")

	var safety := 0
	while not respawn_state["done"] and safety < 60:
		await process_frame
		safety += 1
	_assert_true(bool(respawn_state["done"]), "MC respawns cleanly after laser death with effects ON")
	_assert_eq(mc.global_position, Vector2(10, 10), "MC returns to spawn after laser death")
	_assert_eq(rec.get_active_echo_count(), 1, "Echo still spawns after laser death")

	rec.clear_echoes()
	container.queue_free()
	await _cleanup_root_effects()

	# 2. Toggled OFF via Inspector property: zero death effects spawned.
	var container_off := Node2D.new()
	root.add_child(container_off)
	var mc_off := mc_scene.instantiate() as CharacterBody2D
	mc_off.position = Vector2(10, 10)
	container_off.add_child(mc_off)
	var rec_off := mc_off.get_node("EchoRecorderComponent") as EchoRecorderComponent
	rec_off.respawn_delay = 0.08
	rec_off.set(&"play_hazard_death_effects", false)
	rec_off.set_spawn_position(Vector2(10, 10))
	mc_off.global_position = Vector2(52, 24)
	rec_off._physics_process(0.016)

	var laser_off := laser_scene.instantiate() as LaserTrap
	laser_off.position = Vector2(52, 24)
	laser_off.play_sfx = false
	container_off.add_child(laser_off)

	var respawn_off := {"done": false}
	rec_off.respawned.connect(func(_pos: Vector2) -> void: respawn_off["done"] = true, CONNECT_ONE_SHOT)
	laser_off.kill_zone._try_kill_body(mc_off)
	await process_frame

	var off_fx_count := 0
	for child in root.get_children():
		if child.name == &"GameManager" or child.name == &"MusicManager" or child == container_off:
			continue
		if child is EchoPulseVfx or child is AnimatedSprite2D or child is CPUParticles2D or child is AudioStreamPlayer2D or child is Node2D:
			off_fx_count += 1
	_assert_eq(off_fx_count, 0, "Laser/enemy death spawns no effects when play_hazard_death_effects is false")

	safety = 0
	while not respawn_off["done"] and safety < 60:
		await process_frame
		safety += 1
	_assert_true(bool(respawn_off["done"]), "MC still respawns cleanly when play_hazard_death_effects is false")

	rec_off.clear_echoes()
	container_off.queue_free()
	await _cleanup_root_effects()


func _test_echo_recorder_cooldown_and_death_during_cd() -> void:
	var mc_scene := load("res://scenes/characters/mc.tscn") as PackedScene
	var container := Node2D.new()
	root.add_child(container)
	var mc := mc_scene.instantiate() as CharacterBody2D
	mc.position = Vector2(10, 10)
	container.add_child(mc)

	var rec := mc.get_node("EchoRecorderComponent") as EchoRecorderComponent
	_assert_eq(mc.get_node_or_null("EchoCooldownHud"), null, "MC has no cooldown UI overlay")

	rec.respawn_delay = 0.0
	rec.respawn_invincibility_duration = 0.05
	rec.echo_cooldown_duration = 4.0
	rec.set_spawn_position(Vector2(10, 10))
	mc.global_position = Vector2(50, 10)
	rec._physics_process(0.016)
	await rec.die(true)

	_assert_eq(rec.get_active_echo_count(), 1, "First Q sacrifice spawns Echo when off cooldown")
	_assert_true(rec.is_on_cooldown(), "Echo cooldown starts after spawning Echo")

	var blocked_state := {"called": false}
	rec.sacrifice_blocked_by_cooldown.connect(func(_rem: float) -> void: blocked_state["called"] = true, CONNECT_ONE_SHOT)
	mc.global_position = Vector2(68, 10)
	rec._physics_process(0.016)
	await rec.die(true)
	_assert_true(bool(blocked_state["called"]), "Q sacrifice is blocked and emits signal during cooldown")
	_assert_eq(rec.get_cycle_count(), 1, "Blocked Q does not increment cycle")
	_assert_eq(mc.global_position, Vector2(68, 10), "Blocked Q leaves MC alive at current spot")

	# Advance past invincibility (0.05s) while cooldown (~3.9s) still active, then die to enemy (die(false))
	rec._physics_process(0.1)
	_assert_eq(rec.is_invincible(), false, "Respawn invincibility expires while cooldown remains active")
	_assert_true(rec.is_on_cooldown(), "Cooldown still running before enemy death")
	await rec.die(false)

	_assert_eq(mc.global_position, Vector2(10, 10), "Dying during cooldown still respawns MC at spawn")
	_assert_eq(rec.get_cycle_count(), 2, "Dying during cooldown advances cycle")
	_assert_eq(rec.get_active_echo_count(), 0, "Dying before cooldown reset spawns NO new Echo and clears active Echo")
	_assert_true(rec.is_on_cooldown() and rec.get_cooldown_remaining() > 3.0, "Remaining cooldown continues after death instead of resetting")

	rec._physics_process(4.0)
	_assert_eq(rec.is_on_cooldown(), false, "Echo cooldown finishes after full duration elapses")

	mc.global_position = Vector2(44, 10)
	rec._physics_process(0.016)
	await rec.die(true)
	_assert_eq(rec.get_active_echo_count(), 1, "Q spawns Echo again cleanly after cooldown finishes")

	rec.clear_echoes()
	container.queue_free()
	await process_frame


func _test_guard_ai_anti_gocek_and_lure() -> void:
	var guard_scene := load("res://scenes/characters/yellow_guard.tscn") as PackedScene
	var orange_scene := load("res://scenes/characters/orange_guard.tscn") as PackedScene
	_assert_true(guard_scene != null, "yellow_guard.tscn loads")
	_assert_true(orange_scene != null, "orange_guard.tscn loads")
	if guard_scene == null or orange_scene == null:
		return

	var container := Node2D.new()
	root.add_child(container)
	var guard := guard_scene.instantiate() as CharacterBody2D
	guard.position = Vector2(100, 100)
	container.add_child(guard)

	var kill_zone := guard.get_node("KillZone") as Area2D
	var ai := guard.get_node_or_null("GuardAIController") as GuardAIController
	_assert_eq(guard.collision_layer, 8, "YellowGuard collision_layer is Enemy (8)")
	_assert_eq(guard.collision_mask, 1, "YellowGuard collision_mask is World (1)")
	_assert_eq(kill_zone.collision_mask, 2, "KillZone collision_mask targets Player only (2)")
	_assert_true(ai != null, "YellowGuard uses GuardAIController")
	if ai != null:
		_assert_true(ai.chase_speed > 90.0, "Guard chase_speed exceeds MC move_speed (anti-gocek)")
		_assert_true(ai.vision_range <= 92.0, "YellowGuard vision_range fits facility scale")
		_assert_eq(ai.proximity_sense_radius, 36.0, "YellowGuard proximity_sense_radius is 36.0")
		_assert_eq(ai.alert_telegraph_duration, 0.36, "YellowGuard alert_telegraph_duration is 0.36")
		_assert_eq(ai.get_state(), GuardAIController.State.PATROL, "Guard starts in PATROL state")
		_assert_true(ai.is_in_group(&"sound_listeners") and ai.has_method(&"on_acoustic_pulse"), "Guard listens to acoustic NoiseTrap alarms cleanly")
		guard.global_position = Vector2(180, 100)
		ai.reset_for_echo_loop()
		_assert_eq(ai.reset_position_on_echo, false, "Guard reset_position_on_echo defaults to false")
		_assert_eq(guard.position, Vector2(180, 100), "Guard does not teleport back on death or Q by default")

	var orange := orange_scene.instantiate() as CharacterBody2D
	var orange_ai := orange.get_node_or_null("GuardAIController") as GuardAIController
	_assert_true(orange_ai != null and orange_ai.chase_speed > 95.0, "OrangeGuard has high chase_speed")
	if orange_ai != null:
		_assert_eq(orange_ai.proximity_sense_radius, 36.0, "OrangeGuard proximity_sense_radius is 36.0")
		_assert_eq(orange_ai.alert_telegraph_duration, 0.36, "OrangeGuard alert_telegraph_duration is 0.36")
	orange.queue_free()
	container.queue_free()
	await process_frame


func _test_pressure_plate_and_bulkhead_gate() -> void:
	var plate_scene := load("res://scenes/interactables/pressure_plate.tscn") as PackedScene
	var gate_scene := load("res://scenes/interactables/bulkhead_gate.tscn") as PackedScene
	_assert_true(plate_scene != null, "pressure_plate.tscn loads")
	_assert_true(gate_scene != null, "bulkhead_gate.tscn loads")
	if plate_scene == null or gate_scene == null:
		return

	var container := Node2D.new()
	root.add_child(container)
	var plate_a := plate_scene.instantiate() as InteractButton
	var plate_b := plate_scene.instantiate() as InteractButton
	var gate := gate_scene.instantiate() as BulkheadGate
	container.add_child(plate_a)
	container.add_child(plate_b)
	gate.trigger_buttons = [plate_a, plate_b]
	gate.require_all = true
	container.add_child(gate)

	_assert_eq(plate_a.require_interact_key, false, "PressurePlate does not require interact key")
	_assert_eq(plate_a.stay_pressed, false, "PressurePlate does not stay pressed when vacated")
	_assert_eq(plate_a.collision_mask, 6, "PressurePlate detects Player and Echo (mask 6)")
	_assert_true(plate_a.get_node_or_null("PromptLabel") == null, "PressurePlate has no text PromptLabel")
	_assert_true(plate_a.sprite != null and plate_a.indicator_light != null, "PressurePlate uses sprite and indicator light")
	var pad_mat := plate_a.sprite.material as ShaderMaterial
	var pad_mat_b := plate_b.sprite.material as ShaderMaterial
	_assert_true(pad_mat != null and pad_mat_b != null and pad_mat != pad_mat_b, "Each PressurePlate uses its own local ShaderMaterial")
	if pad_mat != null:
		_assert_eq(float(pad_mat.get_shader_parameter(&"is_active")), 0.0, "PressurePlate shader starts idle (0.0)")
	_assert_eq(gate.collision_layer, 1, "BulkheadGate is on World layer (1)")
	_assert_eq(gate.is_open(), false, "BulkheadGate starts closed")

	var echo_actor := CharacterBody2D.new()
	echo_actor.add_to_group(&"player")
	echo_actor.add_to_group(&"echo")
	container.add_child(echo_actor)
	var mc_actor := CharacterBody2D.new()
	mc_actor.add_to_group(&"player")
	container.add_child(mc_actor)

	plate_a._on_body_entered(echo_actor)
	_assert_eq(plate_a.is_pressed(), true, "Echo activates PressurePlate A")
	_assert_eq(plate_a.sprite.frame, 1, "PressurePlate switches to pressed frame")
	if pad_mat != null:
		_assert_eq(float(pad_mat.get_shader_parameter(&"is_active")), 1.0, "PressurePlate shader activates (1.0) while pressed")
	if pad_mat_b != null:
		_assert_eq(float(pad_mat_b.get_shader_parameter(&"is_active")), 0.0, "Activating Plate A does not turn Plate B green")
	_assert_eq(gate.is_open(), false, "Gate stays closed when only 1 of 2 plates is held")

	plate_b._on_body_entered(mc_actor)
	await process_frame
	_assert_eq(gate.is_open(), true, "Gate opens when both plates are held")
	var col := gate.get_node("CollisionShape2D") as CollisionShape2D
	_assert_eq(col.disabled, true, "BulkheadGate disables collider when open")

	plate_b._on_body_exited(mc_actor)
	await process_frame
	_assert_eq(plate_b.is_pressed(), false, "PressurePlate B releases when stepped off")
	_assert_eq(plate_b.sprite.frame, 0, "PressurePlate restores idle frame on release")
	if pad_mat_b != null:
		_assert_eq(float(pad_mat_b.get_shader_parameter(&"is_active")), 0.0, "PressurePlate shader restores idle (0.0) on release")
	_assert_eq(gate.is_open(), false, "Gate closes immediately when plate is released")
	_assert_eq(col.disabled, false, "BulkheadGate re-enables collider when closed")

	echo_actor.queue_free()
	await process_frame
	plate_a._physics_process(0.016)
	_assert_eq(plate_a.is_pressed(), false, "PressurePlate releases if occupying Echo is freed")

	container.queue_free()
	await process_frame


func _test_wires_terminals_and_portals() -> void:
	var terminal_scene := load("res://scenes/interactables/terminal.tscn") as PackedScene
	var portal_scene := load("res://scenes/interactables/portal_gate.tscn") as PackedScene
	var core_scene := load("res://scenes/interactables/echo_core.tscn") as PackedScene
	var crate_scene := load("res://scenes/props/facility_crate.tscn") as PackedScene
	_assert_true(terminal_scene != null, "terminal.tscn loads")
	_assert_true(portal_scene != null, "portal_gate.tscn loads")
	_assert_true(core_scene != null, "echo_core.tscn loads")
	_assert_true(crate_scene != null, "facility_crate.tscn loads")

	if terminal_scene != null:
		var term := terminal_scene.instantiate() as TerminalInteractable
		_assert_true(term != null, "terminal.tscn uses TerminalInteractable")
		if term != null:
			_assert_true(term.get_node_or_null("PromptLabel") == null, "Terminal removes blurry world-space PromptLabel")
			term.queue_free()

	var btn_scene := load("res://scenes/interactables/interact_button.tscn") as PackedScene
	_assert_true(btn_scene != null, "interact_button.tscn loads")
	if btn_scene != null:
		var ibtn := btn_scene.instantiate() as InteractButton
		_assert_true(ibtn != null, "interact_button.tscn uses InteractButton")
		if ibtn != null:
			_assert_true(ibtn.get_node_or_null("PromptLabel") == null, "InteractButton removes blurry world-space PromptLabel")
			var gm_prompt := root.get_node_or_null("GameManager")
			_assert_true(gm_prompt != null and gm_prompt.has_method(&"get_interact_prompt"), "GameManager exposes get_interact_prompt")
			root.add_child(ibtn)
			var test_player := CharacterBody2D.new()
			test_player.add_to_group(&"player")
			root.add_child(test_player)
			ibtn._on_body_entered(test_player)
			await process_frame
			if gm_prompt != null and gm_prompt.has_method(&"get_interact_prompt"):
				var ip: Node = gm_prompt.call(&"get_interact_prompt")
				_assert_true(ip != null, "GameManager instantiates InteractPrompt")
				if ip != null:
					_assert_eq(bool(ip.call(&"is_prompt_visible")), true, "InteractPrompt becomes visible when player approaches InteractButton")
					var ip_root := ip.get_node_or_null("PromptRoot")
					_assert_true(ip_root != null and ip_root.process_mode == Node.PROCESS_MODE_ALWAYS, "InteractPrompt enables PromptRoot while active")
					_assert_true(ip.get_node_or_null("PromptRoot/Wrapper/BadgePanel") == null, "InteractPrompt uses borderless Main-Menu style without boxed BadgePanel")
					_assert_true(ip.get_node_or_null("PromptRoot/Anchor/GlowBackdrop") != null, "InteractPrompt uses soft radial GlowBackdrop like Main Menu")
					_assert_true(ip.get_node_or_null("PromptRoot/Anchor/MenuAccent") != null, "InteractPrompt draws Main Menu trace & amber orb accent")
					var key_lbl := ip.get_node_or_null("PromptRoot/Anchor/KeyLabel") as Label
					_assert_true(key_lbl != null and key_lbl.text == "E", "InteractPrompt displays minimal E keycap")
					_assert_true(ip.get_node_or_null("PromptRoot/Anchor/EchoKeyLabel") != null, "InteractPrompt includes downward EchoKeyLabel shadow")
					if gm_prompt.has_method(&"clean_toast_message"):
						_assert_eq(String(gm_prompt.call(&"clean_toast_message", "[TERMINAL // GEMA_01] Injak pelat [Q].")), "Injak pelat Q.", "GameManager strips bracketed log tags and key brackets")
					else:
						_assert_true(false, "GameManager exposes clean_toast_message")
					ibtn.set_pressed(true, false)
					_assert_eq(bool(ip.call(&"is_prompt_visible")), false, "InteractPrompt hides once InteractButton is pressed")
					_assert_true(ip_root != null and ip_root.process_mode == Node.PROCESS_MODE_DISABLED, "InteractPrompt disables PromptRoot when hidden")
			test_player.queue_free()
			ibtn.queue_free()
			await process_frame

	if portal_scene != null:
		var portal := portal_scene.instantiate() as PortalGate
		_assert_eq(portal.collision_mask, 2, "PortalGate collision_mask targets Player only (2)")
		portal.queue_free()

	if core_scene != null:
		var core := core_scene.instantiate() as PortalGate
		_assert_eq(core.ending_id, &"reboot", "EchoCore triggers reboot ending")
		core.queue_free()

	if crate_scene != null:
		var crate := crate_scene.instantiate() as StaticBody2D
		_assert_eq(crate.collision_layer, 1, "FacilityCrate sits on World layer (1)")
		crate.queue_free()

	var wire := SignalWire.new()
	_assert_true(wire is Line2D, "SignalWire extends Line2D")
	wire.queue_free()

	for lvl_path in ["res://scenes/levels/level_01.tscn", "res://scenes/levels/level_04.tscn"]:
		var lp := load(lvl_path) as PackedScene
		if lp != null:
			var lvl := lp.instantiate()
			for t_name in ["Terminal", "Terminal2"]:
				var t := lvl.get_node_or_null(t_name) as TerminalInteractable
				if t_name == "Terminal":
					_assert_true(t != null, lvl_path + " includes Terminal")
				if t != null:
					var joined := " ".join(t.log_lines)
					_assert_true("bunuh diri" in joined.to_lower(), lvl_path + " " + t_name + " uses 'bunuh diri' phrasing")
					_assert_true(not ("korbankan" in joined.to_lower()), lvl_path + " " + t_name + " removes 'korbankan' phrasing")
			lvl.free()


func _test_game_feel_camera_and_hit_stop() -> void:
	var gm := root.get_node_or_null("GameManager")
	var prev_shake: bool = bool(gm.get(&"reduce_screen_shake")) if gm != null else false
	if gm != null:
		gm.set(&"reduce_screen_shake", false)

	var cam := GameCamera2D.new()
	root.add_child(cam)
	_assert_true(cam.is_in_group(&"game_camera"), "GameCamera2D registers in game_camera group")
	cam.add_trauma(0.6)
	_assert_true(cam.get_trauma() > 0.5, "GameCamera2D accumulates trauma")
	cam._process(0.05)
	_assert_true(cam.offset != Vector2.ZERO, "GameCamera2D drives visual offset from trauma")
	cam._process(2.0)
	_assert_eq(cam.get_trauma(), 0.0, "GameCamera2D trauma decays to zero")
	_assert_eq(cam.offset, Vector2.ZERO, "GameCamera2D offset returns to rest")

	if gm != null:
		gm.set(&"reduce_screen_shake", true)
		cam.add_trauma(0.8)
		cam._process(0.05)
		_assert_eq(cam.offset, Vector2.ZERO, "Reduce screen shake keeps camera offset zero")
		gm.set(&"reduce_screen_shake", prev_shake)

	var host := Node.new()
	root.add_child(host)
	await EchoEffects.hit_stop(host, 0.02, 0.1)
	_assert_eq(Engine.time_scale, 1.0, "EchoEffects.hit_stop restores Engine.time_scale to 1.0")

	var mc_scene := load("res://scenes/characters/mc.tscn") as PackedScene
	var mc := mc_scene.instantiate() as Node
	var mover := mc.get_node("Mover4DirComponent") as Mover4DirComponent
	_assert_true(mover.footstep_sfx != null, "MC Mover4DirComponent has footstep_sfx assigned")
	mc.queue_free()
	host.queue_free()
	cam.queue_free()
	await process_frame


func _test_echo_idle_expire_and_guard_return() -> void:
	var echo_scene := load("res://scenes/characters/echo_clone.tscn") as PackedScene
	var guard_scene := load("res://scenes/characters/yellow_guard.tscn") as PackedScene
	var container := Node2D.new()
	root.add_child(container)

	var guard := guard_scene.instantiate() as CharacterBody2D
	guard.position = Vector2(100, 100)
	container.add_child(guard)
	var ai := guard.get_node("GuardAIController") as GuardAIController

	var echo := echo_scene.instantiate() as EchoClone
	container.add_child(echo)
	echo.idle_disappear_duration = 0.15
	var expired_flag := {"done": false}
	echo.expired.connect(func(_e: EchoClone) -> void: expired_flag["done"] = true)
	echo.setup([
		{"pos": Vector2(150, 100), "anim": &"idle_down", "frame": 0, "interact": false},
	], null, EchoClone.ReplayMode.HOLD_FINAL)

	# Run enough ticks for echo to enter hold and expire
	for _i in range(6):
		echo._physics_process(0.05)

	_assert_true(bool(expired_flag["done"]), "EchoClone emits expired after idle_disappear_duration")
	_assert_true(echo.is_queued_for_deletion(), "EchoClone frees itself after idle expiry")

	guard.global_position = Vector2(145, 100)
	ai._set_target(echo)
	ai._last_known_pos = Vector2(150, 100)
	ai._set_state(GuardAIController.State.CHASE)
	await process_frame
	for _j in range(15):
		ai._physics_process(0.1)
	_assert_eq(ai.get_state(), GuardAIController.State.RETURN, "Guard transitions to RETURN once Echo vanishes")

	container.queue_free()
	await process_frame


func _test_guard_prefers_closer_echo_over_player() -> void:
	var guard_scene := load("res://scenes/characters/yellow_guard.tscn") as PackedScene
	var mc_scene := load("res://scenes/characters/mc.tscn") as PackedScene
	var echo_scene := load("res://scenes/characters/echo_clone.tscn") as PackedScene
	var container := Node2D.new()
	root.add_child(container)

	var guard := guard_scene.instantiate() as CharacterBody2D
	guard.position = Vector2.ZERO
	container.add_child(guard)
	var ai := guard.get_node("GuardAIController") as GuardAIController
	ai.use_astar = false
	ai._look_dir = Vector2.RIGHT

	var mc := mc_scene.instantiate() as CharacterBody2D
	mc.position = Vector2(75, 0)
	container.add_child(mc)

	var echo := echo_scene.instantiate() as EchoClone
	container.add_child(echo)
	echo.setup([
		{"pos": Vector2(28, 0), "anim": &"idle_down", "frame": 0, "interact": false},
	], null, EchoClone.ReplayMode.HOLD_FINAL)

	# Echo (28px) is closer than MC (75px) -> Guard picks Echo
	ai._scan_vision(0.016)
	_assert_eq(ai.get_state(), GuardAIController.State.ALERT, "Guard alerts on closer visible Echo")
	_assert_eq(ai._target_node, echo, "Guard targets closer Echo")

	# Now move MC closer (28px) and Echo farther (75px) -> Guard picks MC symmetrically (no Echo bias!)
	ai._set_target(null)
	ai._set_state(GuardAIController.State.PATROL)
	mc.global_position = Vector2(28, 0)
	echo.setup([
		{"pos": Vector2(75, 0), "anim": &"idle_down", "frame": 0, "interact": false},
	], null, EchoClone.ReplayMode.HOLD_FINAL)
	ai._scan_vision(0.016)
	_assert_eq(ai._target_node, mc, "Guard targets closer MC instead of distant Echo")

	# While chasing Echo at 75px, if MC steps closer to 22px -> Guard switches to MC
	ai._set_target(echo)
	ai._last_known_pos = echo.global_position
	ai._set_state(GuardAIController.State.CHASE)
	mc.global_position = Vector2(22, 0)
	ai._scan_vision(0.016)
	_assert_eq(ai._target_node, mc, "Closer MC takes priority over distant Echo during CHASE")

	# Distant Echo at 120px (outside vision_range) does not alert guard at all
	mc.global_position = Vector2(200, 0)
	echo.setup([
		{"pos": Vector2(120, 0), "anim": &"idle_down", "frame": 0, "interact": false},
	], null, EchoClone.ReplayMode.HOLD_FINAL)
	ai._set_target(null)
	ai._set_state(GuardAIController.State.PATROL)
	ai._scan_vision(0.016)
	_assert_eq(ai.get_state(), GuardAIController.State.PATROL, "Distant Echo outside guard vision does not trigger chase")

	# Guard ignores invincible MC after respawn
	echo.queue_free()
	await process_frame
	mc.global_position = Vector2(30, 0)
	ai._set_target(null)
	ai._set_state(GuardAIController.State.PATROL)
	var rec := mc.get_node("EchoRecorderComponent") as EchoRecorderComponent
	rec._start_respawn_invincibility()
	ai._scan_vision(0.016)
	_assert_eq(ai.get_state(), GuardAIController.State.PATROL, "Guard ignores MC during respawn invincibility")

	# Clear invincibility and test 36px proximity behind guard (32px behind)
	rec._clear_invincibility(false)
	mc.global_position = Vector2(-32, 0)
	ai._look_dir = Vector2.RIGHT
	ai._scan_vision(0.016)
	_assert_eq(ai.get_state(), GuardAIController.State.ALERT, "Guard detects MC at 32px behind within 36px proximity radius")

	container.queue_free()
	await process_frame


func _test_props_and_level03_dressing() -> void:
	var crate_scene := load("res://scenes/props/facility_crate.tscn") as PackedScene
	var crate := crate_scene.instantiate() as StaticBody2D
	var crate_sprite := crate.get_node("Sprite2D") as Sprite2D
	_assert_true(crate_sprite.region_rect.position.x < 48.0, "FacilityCrate region_rect fits within 48px spritesheet")
	_assert_true(crate.get_node_or_null("LightOccluder2D") != null, "FacilityCrate has LightOccluder2D")
	crate.free()

	for prop_path in [
		"res://scenes/props/facility_crate_double.tscn",
		"res://scenes/props/lab_barrel.tscn",
		"res://scenes/props/lab_table.tscn",
		"res://scenes/props/floor_doodad.tscn",
		"res://scenes/props/robot_debris.tscn",
	]:
		var packed := load(prop_path) as PackedScene
		_assert_true(packed != null, "Prop scene exists and loads: " + prop_path)
		if packed != null:
			var inst := packed.instantiate()
			_assert_true(inst != null, "Prop scene instantiates: " + prop_path)
			if inst != null:
				inst.free()

	var lvl3_packed := load("res://scenes/levels/level_03.tscn") as PackedScene
	if lvl3_packed != null:
		var lvl3 := lvl3_packed.instantiate()
		root.add_child(lvl3)
		var tile_layer := lvl3.get_node_or_null("TileMapLayer") as TileMapLayer
		_assert_true(tile_layer != null and tile_layer.tile_set.get_occlusion_layers_count() >= 1, "Level 3 TileSet enables light occlusion layer")
		var props_node := lvl3.get_node_or_null("Props")
		_assert_true(props_node != null and props_node.get_child_count() >= 8, "Level 3 has Props node populated with >= 8 props/decals")

		var gate_plate := lvl3.get_node_or_null("GatePlate") as InteractButton
		var gate_plate2 := lvl3.get_node_or_null("GatePlate2") as InteractButton
		var gate_top := lvl3.get_node_or_null("ExitGateTop") as BulkheadGate
		var gate_bot := lvl3.get_node_or_null("ExitGateBottom") as BulkheadGate
		var exit_left := lvl3.get_node_or_null("ExitLeft") as BulkheadGate
		var exit_right := lvl3.get_node_or_null("ExitRight") as BulkheadGate
		var gate_wire := lvl3.get_node_or_null("GateWire") as SignalWire
		var gate_wire2 := lvl3.get_node_or_null("GateWire2") as SignalWire
		var mc := lvl3.get_node_or_null("MC") as Node2D
		var floor_vent := lvl3.get_node_or_null("Props/FloorVentCenter") as Node2D
		var guard_cone := lvl3.get_node_or_null("YellowGuard/VisionCone") as CanvasItem
		var echo_packed := load("res://scenes/characters/echo_clone.tscn") as PackedScene
		var echo_probe := echo_packed.instantiate() as EchoClone
		var path_trail := echo_probe.get_node_or_null("PathTrail") as Line2D
		_assert_true(gate_plate != null and gate_plate2 != null, "Level 3 has GatePlate and GatePlate2")
		_assert_true(gate_top != null and gate_bot != null, "Level 3 has ExitGateTop and ExitGateBottom")
		_assert_true(exit_left != null and exit_right != null, "Level 3 has ExitLeft and ExitRight")
		_assert_true(gate_wire != null and gate_wire2 != null, "Level 3 has GateWire and GateWire2")
		if gate_wire2 != null and gate_plate2 != null:
			_assert_eq(gate_wire2.source_button, gate_plate2, "GateWire2 connects to GatePlate2")
		if tile_layer != null and gate_wire != null and floor_vent != null and gate_plate != null and mc != null:
			_assert_true(tile_layer.z_index < gate_wire.z_index, "TileMapLayer renders behind GateWire")
			_assert_true(gate_wire.z_index < floor_vent.z_index, "GateWire renders above tiles and behind floor doodads")
			_assert_true(floor_vent.z_index < gate_plate.z_index, "FloorDoodad renders behind GatePlate")
			_assert_true(gate_plate.z_index < mc.z_index, "GatePlate renders above floor and beneath MC")
			_assert_true(guard_cone != null and tile_layer.z_index < guard_cone.z_index, "Guard VisionCone renders above TileMapLayer")
			_assert_true(path_trail != null and tile_layer.z_index < path_trail.z_index, "Echo PathTrail renders above TileMapLayer")
			_assert_true(gate_wire.width >= 2.0 and gate_wire.off_color.a >= 0.5, "GateWire is high-contrast and thick enough to spot")
		echo_probe.free()
		if gate_plate != null and gate_top != null and gate_bot != null:
			_assert_true(gate_top.sprite.texture != null and gate_top.sprite.texture.resource_path.ends_with("doors_vertical.png"), "BulkheadGate uses slim doors_vertical.png sprite")
			_assert_true(gate_top.gate_light != null and gate_top.gate_light.energy <= 0.45, "BulkheadGate uses subtle GateLight energy without brownish wash")
			_assert_eq(gate_top.is_open(), false, "ExitGateTop starts closed")
			_assert_eq(gate_bot.is_open(), false, "ExitGateBottom starts closed")
			_assert_true(gate_top.slide_offset != Vector2.ZERO, "ExitGateTop configures slide_offset")
			gate_top.slide_duration = 0.02
			gate_plate.set_pressed(true, false)
			_assert_eq(gate_top.is_open(), true, "ExitGateTop opens when GatePlate pressed")
			_assert_eq(gate_bot.is_open(), true, "ExitGateBottom opens when GatePlate pressed")
			if exit_left != null and exit_right != null:
				_assert_eq(exit_left.is_open(), false, "ExitLeft stays closed when only GatePlate is pressed")
				_assert_eq(exit_right.is_open(), false, "ExitRight stays closed when only GatePlate is pressed")
			await create_timer(0.2).timeout
			_assert_eq(gate_top.sprite.position, gate_top.slide_offset, "BulkheadGate sprite slides open to slide_offset")
			if gate_wire != null:
				_assert_true(gate_wire.default_color.is_equal_approx(gate_wire.on_color), "GateWire turns bright emerald green when GatePlate pressed")
			if gate_wire2 != null:
				_assert_true(gate_wire2.default_color.is_equal_approx(gate_wire2.off_color), "GateWire2 stays off until GatePlate2 pressed")
		if gate_plate2 != null and exit_left != null and exit_right != null:
			exit_left.slide_duration = 0.02
			exit_right.slide_duration = 0.02
			gate_plate2.set_pressed(true, false)
			_assert_eq(exit_left.is_open(), true, "ExitLeft opens when GatePlate2 pressed")
			_assert_eq(exit_right.is_open(), true, "ExitRight opens when GatePlate2 pressed")
			await create_timer(0.2).timeout
			_assert_true(exit_left.sprite.global_position.x < exit_left.global_position.x - 10.0, "ExitLeft slides outward to the left when open")
			_assert_true(exit_right.sprite.global_position.x > exit_right.global_position.x + 10.0, "ExitRight slides outward to the right when open")
			if gate_wire2 != null:
				_assert_true(gate_wire2.default_color.is_equal_approx(gate_wire2.on_color), "GateWire2 turns green when GatePlate2 pressed")
		var portal_btn := lvl3.get_node_or_null("PortalButton") as InteractButton
		var out_portal := lvl3.get_node_or_null("Out") as PortalGate
		_assert_true(portal_btn != null and out_portal != null, "Level 3 has PortalButton and Out PortalGate")
		if portal_btn != null and out_portal != null:
			_assert_eq(portal_btn.reset_on_echo_loop, false, "Level 3 PortalButton persists across echo loops")
			_assert_eq(portal_btn.is_in_group(&"echo_resettable"), false, "Level 3 PortalButton is not in echo_resettable group")
			portal_btn.set_pressed(true, false)
			_assert_eq(out_portal.is_open(), true, "Out PortalGate opens when PortalButton pressed")
			call_group(&"echo_resettable", &"reset_for_echo_loop")
			_assert_eq(portal_btn.is_pressed(), true, "PortalButton stays pressed after echo loop reset")
			_assert_eq(out_portal.is_open(), true, "Out PortalGate stays open after echo loop reset")
			if gate_plate != null:
				_assert_eq(gate_plate.is_pressed(), false, "GatePlate still resets on echo loop reset")
		lvl3.queue_free()
		await process_frame


func _test_level03_real_physics_door_passthrough() -> void:
	var lvl3_packed := load("res://scenes/levels/level_03.tscn") as PackedScene
	var echo_scene := load("res://scenes/characters/echo_clone.tscn") as PackedScene
	var lvl3 := lvl3_packed.instantiate()
	root.add_child(lvl3)

	var guard := lvl3.get_node_or_null("YellowGuard") as Node2D
	if guard != null:
		guard.process_mode = Node.PROCESS_MODE_DISABLED

	var mc := lvl3.get_node("MC") as CharacterBody2D
	var input_ctrl := mc.get_node("PlayerInputController")
	input_ctrl.set_physics_process(false)
	var mover := mc.get_node("Mover4DirComponent") as Mover4DirComponent

	var gate_plate := lvl3.get_node("GatePlate") as InteractButton
	var gate_top := lvl3.get_node("ExitGateTop") as BulkheadGate
	var gate_bot := lvl3.get_node("ExitGateBottom") as BulkheadGate

	# Step EchoClone onto GatePlate via real physics frames (triggers Area2D body_entered during physics flush)
	var echo := echo_scene.instantiate() as EchoClone
	lvl3.add_child(echo)
	echo.setup([
		{"pos": gate_plate.global_position, "anim": &"idle_down", "frame": 0, "interact": false},
	], null, EchoClone.ReplayMode.HOLD_FINAL)

	await physics_frame
	await physics_frame
	await physics_frame
	await process_frame

	_assert_eq(gate_plate.is_pressed(), true, "Real physics triggers GatePlate when Echo stands on it")
	var gate_plate2 := lvl3.get_node("GatePlate2") as InteractButton
	_assert_eq(float((gate_plate2.sprite.material as ShaderMaterial).get_shader_parameter(&"is_active")), 0.0, "Level 3 GatePlate2 shader stays off when only GatePlate is pressed")
	_assert_eq(gate_top.is_open(), true, "ExitGateTop opens on real physics overlap")
	_assert_eq(gate_bot.is_open(), true, "ExitGateBottom opens on real physics overlap")
	_assert_eq(gate_top.collision_layer, 0, "ExitGateTop collision_layer clears after physics flush")
	_assert_eq((gate_top.get_node("CollisionShape2D") as CollisionShape2D).disabled, true, "ExitGateTop collider disables after physics flush")
	_assert_eq(gate_bot.collision_layer, 0, "ExitGateBottom collision_layer clears after physics flush")
	_assert_eq((gate_bot.get_node("CollisionShape2D") as CollisionShape2D).disabled, true, "ExitGateBottom collider disables after physics flush")

	# Walk MC straight left through opened ExitGateTop (-40, 40) past (-58, 40)
	mc.global_position = Vector2(-20, 40)
	mover.set_move_direction(Vector2.LEFT)
	for _i in range(40):
		await physics_frame
	mover.set_move_direction(Vector2.ZERO)
	_assert_true(mc.global_position.x < -58.0, "MC walks cleanly through opened ExitGateTop past x=-58; got x=" + str(mc.global_position.x))

	# Walk MC straight right through opened ExitGateBottom (-40, 56) from (-58, 52) past x=-37
	mc.global_position = Vector2(-58, 52)
	mover.set_move_direction(Vector2.RIGHT)
	for _i in range(15):
		await physics_frame
	mover.set_move_direction(Vector2.ZERO)
	_assert_true(mc.global_position.x > -37.0, "MC walks cleanly through opened ExitGateBottom past x=-37; got x=" + str(mc.global_position.x))

	# Release GatePlate so ExitGateTop closes again, then verify EchoClone is blocked by closed gate
	echo.queue_free()
	await physics_frame
	await physics_frame
	await process_frame
	await physics_frame
	_assert_eq(gate_top.is_open(), false, "ExitGateTop closes when Echo leaves GatePlate")

	var blocked_echo := echo_scene.instantiate() as EchoClone
	lvl3.add_child(blocked_echo)
	blocked_echo.setup([
		{"pos": Vector2(-20, 40), "anim": &"walk_left", "frame": 0, "interact": false},
		{"pos": Vector2(-28, 40), "anim": &"walk_left", "frame": 1, "interact": false},
		{"pos": Vector2(-36, 40), "anim": &"walk_left", "frame": 2, "interact": false},
		{"pos": Vector2(-48, 40), "anim": &"walk_left", "frame": 3, "interact": false},
		{"pos": Vector2(-60, 40), "anim": &"walk_left", "frame": 0, "interact": false},
	], null, EchoClone.ReplayMode.HOLD_FINAL)
	for _j in range(6):
		await physics_frame
	_assert_true(blocked_echo.global_position.x > -39.0, "EchoClone is stopped by closed ExitGateTop instead of clipping through; got x=" + str(blocked_echo.global_position.x))

	lvl3.queue_free()
	await process_frame


func _test_traps_and_acoustic_alerts() -> void:
	for trap_path in [
		"res://scenes/interactables/laser_trap.tscn",
		"res://scenes/interactables/noise_trap.tscn",
		"res://scenes/interactables/toxic_zone.tscn",
		"res://scenes/interactables/dart_turret.tscn",
		"res://scenes/interactables/dart_projectile.tscn",
		"res://scenes/characters/security_drone.tscn",
	]:
		var packed := load(trap_path) as PackedScene
		_assert_true(packed != null, "Trap scene loads: " + trap_path)
		if packed != null:
			var inst := packed.instantiate()
			_assert_true(inst != null, "Trap scene instantiates: " + trap_path)
			if inst != null:
				inst.free()

	var container := Node2D.new()
	root.add_child(container)

	# NoiseTrap alerts nearby GuardAIController via sound_listeners group
	var guard_scene := load("res://scenes/characters/yellow_guard.tscn") as PackedScene
	var noise_scene := load("res://scenes/interactables/noise_trap.tscn") as PackedScene
	if guard_scene != null and noise_scene != null:
		var guard := guard_scene.instantiate() as Node2D
		guard.global_position = Vector2(80, 0)
		container.add_child(guard)
		var ai := guard.get_node("GuardAIController") as GuardAIController
		_assert_true(ai.is_in_group(&"sound_listeners"), "GuardAIController joins sound_listeners group")

		var trap := noise_scene.instantiate() as NoiseTrap
		trap.global_position = Vector2(0, 0)
		trap.alert_radius = 160.0
		container.add_child(trap)
		trap.trigger_alarm(null)
		_assert_eq(ai.get_state(), GuardAIController.State.ALERT, "NoiseTrap alerts Guard within alert_radius")

	# ToxicZone ignores EchoClone and resets cleanly
	var toxic_scene := load("res://scenes/interactables/toxic_zone.tscn") as PackedScene
	if toxic_scene != null:
		var toxic := toxic_scene.instantiate() as ToxicZone
		container.add_child(toxic)
		var echo_dummy := CharacterBody2D.new()
		echo_dummy.add_to_group(&"player")
		echo_dummy.add_to_group(&"echo")
		container.add_child(echo_dummy)
		toxic._on_body_entered(echo_dummy)
		toxic._physics_process(2.0)
		_assert_eq(toxic.get_exposure_ratio(), 0.0, "ToxicZone ignores EchoClone")

	# DartTurret spawns echo_resettable DartProjectile
	var turret_scene := load("res://scenes/interactables/dart_turret.tscn") as PackedScene
	if turret_scene != null:
		var turret := turret_scene.instantiate() as DartTurret
		turret.play_sfx = false
		container.add_child(turret)
		var dart := turret.fire_now()
		_assert_true(dart != null and dart.is_in_group(&"echo_resettable"), "DartTurret spawns echo_resettable DartProjectile")
		if dart != null:
			dart.reset_for_echo_loop()
			_assert_true(dart.is_queued_for_deletion(), "DartProjectile clears on echo loop reset")

	container.queue_free()
	await process_frame


func _test_player_sprint_and_stamina_hud() -> void:
	var mc_scene := load("res://scenes/characters/mc.tscn") as PackedScene
	var container := Node2D.new()
	root.add_child(container)
	var mc := mc_scene.instantiate() as CharacterBody2D
	container.add_child(mc)
	await process_frame

	var input_ctrl := mc.get_node_or_null("PlayerInputController") as PlayerInputController
	var mover := mc.get_node_or_null("Mover4DirComponent") as Mover4DirComponent
	var hud := mc.get_node_or_null("SprintStaminaHud") as SprintStaminaHud
	var wind_vfx := mc.get_node_or_null("SprintWindVfx") as SprintWindVfx
	_assert_true(input_ctrl != null and mover != null and hud != null and wind_vfx != null, "MC includes PlayerInputController, Mover4DirComponent, SprintStaminaHud, and SprintWindVfx")
	if wind_vfx != null:
		var streak := wind_vfx.spawn_wind_streak(Vector2.RIGHT)
		_assert_true(streak != null and streak.width >= 1.0 and streak.width <= 1.6, "SprintWindVfx spawns medium-thin wind streak Line2D")
	if input_ctrl != null and mover != null and hud != null:
		_assert_eq(input_ctrl.sprint_duration, 2.0, "Sprint duration defaults to 2.0 seconds")
		_assert_eq(input_ctrl.sprint_cooldown, 4.0, "Sprint cooldown defaults to 4.0 seconds")
		_assert_eq(input_ctrl.get_stamina_ratio(), 1.0, "Sprint stamina starts full")
		_assert_true(is_equal_approx(hud.fill_bar.anchor_right, 1.0), "Sprint HUD bar starts at 100%")

		# Sprint for 1.0s (half of 2.0s capacity)
		input_ctrl._update_sprint_state(1.0, true)
		input_ctrl._emit_stamina_changed(false)
		_assert_eq(input_ctrl.is_sprinting(), true, "Player sprints while holding sprint within stamina")
		_assert_true(is_equal_approx(input_ctrl.get_stamina_ratio(), 0.5), "Sprint drains half stamina after 1.0s")
		_assert_true(is_equal_approx(hud.fill_bar.anchor_right, 0.5), "Sprint HUD bar reflects 50% stamina")

		# Drain remaining 1.0s -> enters 4.0s cooldown
		input_ctrl._update_sprint_state(1.0, true)
		input_ctrl._emit_stamina_changed(false)
		_assert_eq(input_ctrl.is_sprinting(), false, "Sprint stops when stamina hits 0")
		_assert_eq(input_ctrl.is_on_cooldown(), true, "Sprint enters 4.0s cooldown when depleted")
		_assert_true(is_equal_approx(input_ctrl.get_cooldown_remaining(), 4.0), "Cooldown starts at 4.0s")

		# Attempt to sprint mid-cooldown stays blocked for 4s
		input_ctrl._update_sprint_state(2.0, true)
		input_ctrl._emit_stamina_changed(false)
		_assert_eq(input_ctrl.is_sprinting(), false, "Player cannot sprint during 4s cooldown")
		_assert_eq(input_ctrl.is_on_cooldown(), true, "Cooldown remains active at 2.0s / 4.0s")
		_assert_true(is_equal_approx(hud.fill_bar.anchor_right, 0.5), "HUD bar refills to 50% halfway through 4s cooldown")

		# Finish remaining 2.0s cooldown -> ready again
		input_ctrl._update_sprint_state(2.0, false)
		input_ctrl._emit_stamina_changed(false)
		_assert_eq(input_ctrl.is_on_cooldown(), false, "Sprint cooldown finishes after 4.0s")
		_assert_eq(input_ctrl.get_stamina_ratio(), 1.0, "Sprint stamina fully restored after cooldown")
		_assert_true(is_equal_approx(hud.fill_bar.anchor_right, 1.0), "HUD bar returns to 100% after cooldown")

	container.queue_free()
	await process_frame


func _test_checkpoint_and_level05() -> void:
	var cp_scene := load("res://scenes/interactables/checkpoint.tscn") as PackedScene
	_assert_true(cp_scene != null, "Checkpoint scene loads: res://scenes/interactables/checkpoint.tscn")
	if cp_scene != null:
		var container := Node2D.new()
		root.add_child(container)

		var mc_scene := load("res://scenes/characters/mc.tscn") as PackedScene
		var mc := mc_scene.instantiate() as CharacterBody2D
		mc.position = Vector2(10, 10)
		container.add_child(mc)
		var recorder := mc.get_node("EchoRecorderComponent") as EchoRecorderComponent
		var initial_spawn := recorder.get_spawn_position()

		var cp := cp_scene.instantiate() as Checkpoint
		cp.position = Vector2(120, 80)
		cp.save_sfx = null
		container.add_child(cp)
		_assert_eq(cp.collision_mask, 2, "Checkpoint collision_mask targets Player only (2)")

		var echo_dummy := CharacterBody2D.new()
		echo_dummy.add_to_group(&"player")
		echo_dummy.add_to_group(&"echo")
		container.add_child(echo_dummy)
		cp._on_body_entered(echo_dummy)
		_assert_eq(cp.is_activated(), false, "Checkpoint ignores EchoClone")
		_assert_eq(recorder.get_spawn_position(), initial_spawn, "Checkpoint does not update spawn for EchoClone")

		var signal_count := {"count": 0}
		cp.activated.connect(func(_pos: Vector2) -> void: signal_count["count"] += 1)
		cp._on_body_entered(mc)
		_assert_eq(cp.is_activated(), true, "Checkpoint activates when living MC enters")
		_assert_eq(recorder.get_spawn_position(), cp.global_position, "Checkpoint updates EchoRecorderComponent spawn position")
		_assert_eq(signal_count["count"], 1, "Checkpoint emits activated once")

		cp._on_body_entered(mc)
		_assert_eq(signal_count["count"], 1, "One-shot Checkpoint does not re-trigger")

		container.queue_free()
		await process_frame

	var lvl5_packed := load("res://scenes/levels/level5.tscn") as PackedScene
	_assert_true(lvl5_packed != null, "Level 5 scene loads: res://scenes/levels/level5.tscn")
	if lvl5_packed != null:
		var lvl5 := lvl5_packed.instantiate()
		root.add_child(lvl5)

		var tile_layer := lvl5.get_node_or_null("TileMapLayer") as TileMapLayer
		_assert_true(tile_layer != null and tile_layer.z_index < 0, "Level 5 TileMapLayer renders below floor interactables")
		_assert_true(tile_layer != null and tile_layer.tile_set.get_occlusion_layers_count() >= 1, "Level 5 TileSet enables light occlusion layer")

		var props_node := lvl5.get_node_or_null("Props")
		_assert_true(props_node != null and props_node.get_child_count() >= 30, "Level 5 has rich facility decor (>= 30 props/decals)")

		# Verify both endings have balanced guardian + turret + secondary hazard
		_assert_true(lvl5.get_node_or_null("Enemies/EscapeGuard") != null, "Level 5 Escape ending has EscapeGuard")
		_assert_true(lvl5.get_node_or_null("Traps/EscapeTurret") is DartTurret, "Level 5 Escape ending has EscapeTurret")
		_assert_true(lvl5.get_node_or_null("Traps/EscapeNoiseTrap") is NoiseTrap, "Level 5 Escape ending has EscapeNoiseTrap")
		_assert_true(lvl5.get_node_or_null("Enemies/CoreGuard") != null, "Level 5 Reboot ending has CoreGuard")
		_assert_true(lvl5.get_node_or_null("Traps/CoreTurret") is DartTurret, "Level 5 Reboot ending has CoreTurret")
		_assert_true(lvl5.get_node_or_null("Traps/CoreToxicZone") is ToxicZone, "Level 5 Reboot ending has CoreToxicZone")

		var rec := lvl5.get_node_or_null("MC/EchoRecorderComponent") as EchoRecorderComponent
		_assert_true(rec != null, "Level 5 MC has EchoRecorderComponent")
		if rec != null:
			_assert_eq(rec.max_echoes, 2, "Level 5 sets max_echoes = 2")
			_assert_eq(rec.echo_hold_duration, 16.0, "Level 5 sets echo_hold_duration = 16.0")

		var cp_hall := lvl5.get_node_or_null("Interactables/CheckpointHall") as Checkpoint
		var btn1 := lvl5.get_node_or_null("Interactables/InteractButton") as InteractButton
		var btn2 := lvl5.get_node_or_null("Interactables/InteractButton2") as InteractButton
		var plate_a := lvl5.get_node_or_null("Interactables/PlateA") as InteractButton
		var out_portal := lvl5.get_node_or_null("Interactables/Out") as PortalGate
		var echo_core := lvl5.get_node_or_null("Interactables/EchoCore") as PortalGate
		var gate_cl := lvl5.get_node_or_null("Gates/GateCorridorLeft") as BulkheadGate
		var gate_cr := lvl5.get_node_or_null("Gates/GateCorridorRight") as BulkheadGate
		var gate_rt := lvl5.get_node_or_null("Gates/GateRightTop") as BulkheadGate
		var gate_lt := lvl5.get_node_or_null("Gates/GateLeftTop") as BulkheadGate
		var laser_core_l := lvl5.get_node_or_null("Traps/LaserCoreLeft") as LaserTrap
		var laser_core_r := lvl5.get_node_or_null("Traps/LaserCoreRight") as LaserTrap

		_assert_true(cp_hall != null, "Level 5 includes CheckpointHall")
		_assert_true(btn1 != null and btn2 != null and plate_a != null, "Level 5 includes InteractButton, InteractButton2, and PlateA")
		_assert_true(out_portal != null and out_portal.ending_id == &"escape", "Level 5 Out portal configured for escape ending")
		_assert_true(echo_core != null and echo_core.ending_id == &"reboot", "Level 5 EchoCore configured for reboot ending")
		_assert_true(gate_cl != null and gate_cl.trigger_buttons.size() == 1 and gate_cl.trigger_buttons[0] == btn1, "GateCorridorLeft wired to InteractButton")
		_assert_true(gate_cr != null and gate_cr.trigger_buttons.size() == 1 and gate_cr.trigger_buttons[0] == btn1, "GateCorridorRight wired to InteractButton")
		_assert_true(gate_rt != null and gate_rt.trigger_buttons.size() == 1 and gate_rt.trigger_buttons[0] == plate_a, "GateRightTop wired to PlateA")
		_assert_true(gate_lt != null and gate_lt.trigger_buttons.size() == 1 and gate_lt.trigger_buttons[0] == btn2, "GateLeftTop wired to InteractButton2")
		_assert_true(laser_core_l != null and laser_core_r != null, "Level 5 includes switch-controlled core lasers")

		if btn1 != null and gate_cl != null and gate_cr != null:
			gate_cl.slide_duration = 0.02
			gate_cr.slide_duration = 0.02
			btn1.set_pressed(true, false)
			_assert_eq(gate_cl.is_open(), true, "Level 5 GateCorridorLeft opens on InteractButton")
			_assert_eq(gate_cr.is_open(), true, "Level 5 GateCorridorRight opens on InteractButton")
			await create_timer(0.12).timeout
			_assert_true(gate_cl.sprite.global_position.x < gate_cl.global_position.x - 10.0, "Level 5 GateCorridorLeft slides outward left")
			_assert_true(gate_cr.sprite.global_position.x > gate_cr.global_position.x + 10.0, "Level 5 GateCorridorRight slides outward right")

		if btn2 != null and gate_lt != null and out_portal != null and echo_core != null and laser_core_l != null and laser_core_r != null:
			_assert_eq(laser_core_l.is_active(), true, "Level 5 LaserCoreLeft starts active before InteractButton2")
			btn2.set_pressed(true, false)
			_assert_eq(gate_lt.is_open(), true, "Level 5 GateLeftTop opens on InteractButton2")
			_assert_eq(out_portal.is_open(), true, "Level 5 Out portal opens on InteractButton2")
			_assert_eq(echo_core.is_open(), true, "Level 5 EchoCore opens on InteractButton2")
			_assert_eq(laser_core_l.is_active(), false, "Level 5 LaserCoreLeft turns off on InteractButton2")
			_assert_eq(laser_core_r.is_active(), false, "Level 5 LaserCoreRight turns off on InteractButton2")

		lvl5.queue_free()
		await process_frame


func _test_music_transitions_ending_and_credits() -> void:
	var music_mgr := root.get_node_or_null("MusicManager")
	_assert_true(music_mgr != null, "MusicManager autoload is registered")
	if music_mgr != null:
		var home_track: Dictionary = music_mgr.call(&"resolve_track_for_scene", "res://scenes/ui/home_screen.tscn")
		_assert_eq(String(home_track.get("path", "")), "res://assets/audio/bgm/bgm_homescreen.mp3", "MusicManager resolves bgm_homescreen.mp3 for HomeScreen")
		var lvl1_track: Dictionary = music_mgr.call(&"resolve_track_for_scene", "res://scenes/levels/level_01.tscn")
		_assert_true(not String(lvl1_track.get("path", "")).is_empty(), "MusicManager resolves valid BGM track for Level 1")

	var gm := root.get_node_or_null("GameManager")
	if gm != null:
		var card1: Dictionary = gm.call(&"get_level_title_card", "res://scenes/levels/level_01.tscn")
		_assert_eq(String(card1.get("kicker", "")), "SEKTOR 01", "Sector 01 title card shows concise sector label")
		_assert_eq(String(card1.get("title", "")), "PENGORBANAN PERTAMA", "GameManager preserves original Sector 01 story title")
		var card5: Dictionary = gm.call(&"get_level_title_card", "res://scenes/levels/level5.tscn")
		_assert_eq(String(card5.get("kicker", "")), "SEKTOR 05", "Sector 05 title card shows concise sector label")
		_assert_eq(String(card5.get("title", "")), "RUANG INTI ECHO", "GameManager preserves original Sector 05 story title")
		_assert_true(gm.has_method(&"get_transition_overlay"), "GameManager exposes get_transition_overlay")
		if gm.has_method(&"get_transition_overlay"):
			var lt: Node = gm.call(&"get_transition_overlay")
			_assert_true(lt != null, "GameManager instantiates LevelTransition overlay")
			if lt != null:
				var lt_grid := lt.get_node_or_null("StageRoot/Stage/BgFloorGrid") as ColorRect
				_assert_true(lt_grid != null, "LevelTransition includes Main Menu BgFloorGrid")
				if lt_grid != null and lt_grid.material is ShaderMaterial:
					var lt_thickness := float((lt_grid.material as ShaderMaterial).get_shader_parameter(&"line_thickness"))
					_assert_true(is_equal_approx(lt_thickness, 1.15), "LevelTransition BgFloorGrid uses 1.15px Main Menu line_thickness")
				var lt_trace := lt.get_node_or_null("StageRoot/Stage/EchoTraceLayer")
				_assert_true(lt_trace is EchoTraceLayer, "LevelTransition includes EchoTraceLayer")
				if lt_trace != null:
					_assert_true("assemble_glitch" in lt_trace, "EchoTraceLayer supports assemble_glitch scatter-to-formed animation")
				_assert_true(lt.get_node_or_null("StageRoot/Stage/LogoGEMA/LogoMain") != null, "LevelTransition includes echoed GEMA LogoMain")
				_assert_true(lt.get_node_or_null("StageRoot/Stage/KickerLabel") != null, "LevelTransition includes KickerLabel")
				var sl := lt.get_node_or_null("StageRoot/Stage/SectorLabel") as Label
				_assert_true(sl != null, "LevelTransition includes SectorLabel")
				if sl != null:
					var sl_font := sl.get_theme_font(&"font")
					_assert_true(sl_font is FontVariation and (sl_font as FontVariation).base_font != null and (sl_font as FontVariation).base_font.resource_path == "res://assets/upheavtt.ttf", "LevelTransition uses assets/upheavtt.ttf font")
					_assert_true(sl.get_theme_font_size(&"font_size") >= 40, "LevelTransition SectorLabel uses readable scaled font_size (>= 40)")
				var stage_root := lt.get_node_or_null("StageRoot")
				_assert_true(stage_root != null and stage_root.process_mode == Node.PROCESS_MODE_DISABLED, "LevelTransition disables StageRoot processing while idle")
				if lt is LevelTransition:
					var typed_lt := lt as LevelTransition
					await typed_lt.fade_out(0.12)
					_assert_eq(typed_lt.backdrop.visible, true, "LevelTransition shows backdrop after fade_out")
					await typed_lt.play_title_card(card5, func() -> bool: return false)
					_assert_eq(typed_lt.is_card_visible(), false, "LevelTransition hides StageRoot after play_title_card")
					_assert_eq(typed_lt.stage_root.process_mode, Node.PROCESS_MODE_DISABLED, "LevelTransition re-disables StageRoot processing after card ends")
					_assert_eq(typed_lt.sector_label.text, "RUANG INTI ECHO", "LevelTransition updates SectorLabel text from card data")
					await typed_lt.fade_in(0.12)
					_assert_eq(typed_lt.backdrop.visible, false, "LevelTransition hides backdrop after fade_in")

		gm.call(&"set_ending_id", &"reboot")
		_assert_eq(gm.call(&"get_ending_id"), &"reboot", "GameManager stores pending ending_id")

		var ending_packed := load("res://scenes/ui/ending_screen.tscn") as PackedScene
		_assert_true(ending_packed != null, "EndingScreen scene loads cleanly")
		if ending_packed != null:
			var ending := ending_packed.instantiate() as EndingScreen
			root.add_child(ending)
			_assert_eq(ending.get_active_ending_id(), &"reboot", "EndingScreen displays reboot ending when set in GameManager")
			ending.queue_free()
			await process_frame

		gm.call(&"reset_run_stats")
		_assert_eq(gm.call(&"get_ending_id"), &"", "GameManager clears ending_id on reset_run_stats")

	var credits_packed := load("res://scenes/ui/credits_screen.tscn") as PackedScene
	_assert_true(credits_packed != null, "CreditsScreen scene loads cleanly")
	if credits_packed != null:
		var credits := credits_packed.instantiate() as CreditsScreen
		root.add_child(credits)
		await process_frame
		_assert_true(credits.get_node_or_null("ScrollViewport/ScrollContent/Member1") != null, "CreditsScreen contains team member entries")
		_assert_true(credits.get_node_or_null("ScrollViewport/ScrollContent/AssetSprites") != null, "CreditsScreen contains original asset credit entries")
		credits.queue_free()
		await process_frame


func _test_guard_disengages_when_gate_locks() -> void:
	var lvl2_packed := load("res://scenes/levels/level_02.tscn") as PackedScene
	_assert_true(lvl2_packed != null, "level_02.tscn loads for gate-lock guard test")
	if lvl2_packed == null:
		return

	var lvl2 := lvl2_packed.instantiate()
	root.add_child(lvl2)
	await physics_frame

	var plate_a := lvl2.get_node("PlateA") as InteractButton
	var gate_top := lvl2.get_node("ExitGateTop") as BulkheadGate
	var mc := lvl2.get_node("MC") as CharacterBody2D
	var guard := lvl2.get_node("YellowGuard") as CharacterBody2D
	var ai := guard.get_node("GuardAIController") as GuardAIController
	var input_ctrl := mc.get_node("PlayerInputController")
	input_ctrl.set_physics_process(false)

	# 1. Closed gate blocks vision even within 36px proximity radius.
	_assert_eq(gate_top.is_open(), false, "ExitGateTop starts closed in level_02")
	guard.global_position = Vector2(104, 104)
	mc.global_position = Vector2(72, 104)
	ai._look_dir = Vector2.LEFT
	ai.refresh_navigation_grid()
	await physics_frame
	guard.global_position = Vector2(104, 104)
	ai._scan_vision(0.016)
	_assert_eq(ai.get_state(), GuardAIController.State.PATROL, "Guard cannot lock player across already-closed gate")

	# 2. Open gate, let Guard lock onto MC in ALERT/CHASE, then slam gate locked behind MC.
	plate_a.set_pressed(true, false)
	await physics_frame
	await physics_frame
	_assert_eq(gate_top.is_open(), true, "ExitGateTop opens when PlateA is pressed")
	guard.global_position = Vector2(104, 104)
	ai._look_dir = Vector2.LEFT
	ai._scan_vision(0.016)
	_assert_eq(ai.get_state(), GuardAIController.State.ALERT, "Guard locks onto MC while ExitGateTop is open")

	plate_a.set_pressed(false, false)
	_assert_eq(gate_top.is_open(), false, "ExitGateTop locks when PlateA is released")
	mc.global_position = Vector2(40, 104)
	# Ensure A* immediately recognizes the closed gate on the same call without deferred lag.
	ai._navigator.find_world_path(Vector2(104, 104), Vector2(40, 104), true)
	_assert_eq(ai._navigator.did_last_path_reach_goal(), false, "A* immediately blocks path when BulkheadGate closes")

	# Advance simulation through ALERT -> CHASE -> SEARCH -> RETURN.
	for _i in range(90):
		await physics_frame
	_assert_true(ai._target_node == null, "Guard clears target lock after gate closes and blocks chase")
	_assert_true(ai.get_state() != GuardAIController.State.CHASE and ai.get_state() != GuardAIController.State.ALERT, "Guard leaves CHASE/ALERT instead of staying locked on player at closed gate")

	lvl2.queue_free()
	await process_frame


func _test_pause_menu() -> void:
	var pause_packed := load("res://scenes/ui/pause_menu.tscn") as PackedScene
	_assert_true(pause_packed != null, "PauseMenu scene loads cleanly")
	if pause_packed != null:
		var pm := pause_packed.instantiate() as PauseMenu
		root.add_child(pm)
		await process_frame
		_assert_eq(pm.is_open(), false, "PauseMenu starts closed")
		_assert_eq(pm.root_control.process_mode, Node.PROCESS_MODE_DISABLED, "PauseMenu disables Root processing while closed")
		var pm_grid := pm.get_node_or_null("Root/Stage/BgFloorGrid") as ColorRect
		_assert_true(pm_grid != null, "PauseMenu includes Main Menu BgFloorGrid shader backdrop")
		if pm_grid != null and pm_grid.material is ShaderMaterial:
			var pm_thickness := float((pm_grid.material as ShaderMaterial).get_shader_parameter(&"line_thickness"))
			_assert_true(is_equal_approx(pm_thickness, 1.15), "PauseMenu BgFloorGrid uses 1.15px Main Menu line_thickness")
		_assert_true(pm.get_node_or_null("Root/Stage/EchoTraceLayer") is EchoTraceLayer, "PauseMenu includes EchoTraceLayer")
		_assert_true(pm.get_node_or_null("Root/Stage/MenuFocusIndicator") is MenuFocusIndicator, "PauseMenu includes MenuFocusIndicator")
		_assert_true(pm.get_node_or_null("Root/Stage/LogoGEMA/LogoMain") != null, "PauseMenu includes echoed GEMA LogoMain")
		_assert_true(pm.get_node_or_null("Root/Stage/HintLabel") == null, "PauseMenu removes bottom button HintLabel")
		_assert_true(pm.get_node_or_null("Root/Stage/SubTitleLabel") == null, "PauseMenu removes SubTitleLabel")
		var pm_font := pm.btn_resume.get_theme_font(&"font")
		_assert_true(pm_font is FontVariation and (pm_font as FontVariation).base_font != null and (pm_font as FontVariation).base_font.resource_path == "res://assets/upheavtt.ttf", "PauseMenu uses assets/upheavtt.ttf font")
		_assert_true(pm.btn_resume.get_theme_font_size(&"font_size") >= 26, "PauseMenu uses calibrated legible upheavtt font_size (>= 26)")
		_assert_true(not ("·" in pm.chk_reduce_shake.text) and not ("·" in pm.chk_mute_bgm.text), "PauseMenu removes blocky middle-dot glyphs")

		pm.open_menu()
		_assert_eq(pm.is_open(), true, "PauseMenu opens on open_menu")
		_assert_eq(paused, true, "PauseMenu pauses SceneTree while open")
		_assert_eq(pm.root_control.process_mode, Node.PROCESS_MODE_ALWAYS, "PauseMenu enables PROCESS_MODE_ALWAYS on Root while open")

		pm.call(&"_select_index", 1)
		_assert_eq(int(pm.get(&"_selected_index")), 1, "PauseMenu updates _selected_index cleanly")

		pm._on_reduce_shake_toggled(true)
		_assert_true("Dikurangi" in pm.chk_reduce_shake.text, "PauseMenu updates ChkReduceShake label when enabled")
		pm._on_mute_bgm_toggled(true)
		_assert_true("Bisu" in pm.chk_mute_bgm.text, "PauseMenu updates ChkMuteBgm label when muted")

		var gm := root.get_node_or_null("GameManager")
		if gm != null:
			_assert_eq(bool(gm.get(&"reduce_screen_shake")), true, "PauseMenu toggles GameManager.reduce_screen_shake")
			gm.call(&"set_reduce_screen_shake", false)
			gm.call(&"set_bgm_muted", false)
		pm.close_menu(false)
		_assert_eq(pm.is_open(), false, "PauseMenu closes cleanly")
		_assert_eq(paused, false, "PauseMenu unpauses SceneTree on close")
		_assert_eq(pm.root_control.process_mode, Node.PROCESS_MODE_DISABLED, "PauseMenu disables Root processing on close")
		pm.queue_free()
		await process_frame


func _test_save_system() -> void:
	var gm := root.get_node_or_null("GameManager")
	_assert_true(gm != null, "GameManager exists for save system test")
	if gm == null:
		return

	var prev_level: String = String(gm.get(&"saved_level_path"))
	var prev_sector: int = int(gm.get(&"highest_sector"))
	var prev_endings: Array = (gm.get(&"unlocked_endings") as Array).duplicate()
	var prev_shake: bool = bool(gm.get(&"reduce_screen_shake"))
	var prev_mute: bool = bool(gm.get(&"bgm_muted"))

	var tmp_save := "user://test_save_tmp.cfg"
	gm.set(&"saved_level_path", "res://scenes/levels/level_04.tscn")
	gm.set(&"highest_sector", 4)
	var endings_arr: Array[String] = ["escape"]
	gm.set(&"unlocked_endings", endings_arr)
	gm.set(&"reduce_screen_shake", true)
	gm.set(&"bgm_muted", true)
	var err: int = int(gm.call(&"save_game_data", tmp_save))
	_assert_eq(err, OK, "GameManager.save_game_data writes temp ConfigFile cleanly")

	# Clear in-memory state, then reload from temp file
	gm.set(&"saved_level_path", "")
	gm.set(&"highest_sector", 1)
	var empty_endings: Array[String] = []
	gm.set(&"unlocked_endings", empty_endings)
	gm.set(&"reduce_screen_shake", false)
	gm.set(&"bgm_muted", false)
	gm.call(&"load_save_data", tmp_save)

	_assert_eq(String(gm.call(&"get_saved_level_path")), "res://scenes/levels/level_04.tscn", "load_save_data restores saved_level_path")
	_assert_eq(int(gm.get(&"highest_sector")), 4, "load_save_data restores highest_sector")
	_assert_eq(bool(gm.call(&"has_saved_progress")), true, "has_saved_progress is true when sector > 1")
	_assert_eq(bool(gm.get(&"reduce_screen_shake")), true, "load_save_data restores reduce_screen_shake")
	_assert_eq(bool(gm.get(&"bgm_muted")), true, "load_save_data restores bgm_muted")
	_assert_true("escape" in (gm.get(&"unlocked_endings") as Array), "load_save_data restores unlocked_endings")

	# Verify HomeScreen shows BtnLanjutkan when save exists
	var home_packed := load("res://scenes/ui/home_screen.tscn") as PackedScene
	if home_packed != null:
		var home := home_packed.instantiate() as HomeScreen
		root.add_child(home)
		await process_frame
		_assert_true(home.btn_lanjutkan != null and home.btn_lanjutkan.visible, "HomeScreen shows BtnLanjutkan when saved progress exists")
		var hs_font := home.btn_mulai.get_theme_font(&"font")
		_assert_true(hs_font is FontVariation and (hs_font as FontVariation).base_font != null and (hs_font as FontVariation).base_font.resource_path == "res://assets/upheavtt.ttf", "HomeScreen uses assets/upheavtt.ttf font")
		_assert_true(home.btn_mulai.get_theme_font_size(&"font_size") >= 30, "HomeScreen uses calibrated legible upheavtt font_size (>= 30)")
		home.queue_free()
		await process_frame

		# Now clear saved progress and verify HomeScreen hides BtnLanjutkan
		gm.call(&"clear_saved_progress", tmp_save)
		_assert_eq(bool(gm.call(&"has_saved_progress")), false, "has_saved_progress is false after clear_saved_progress")
		var home2 := home_packed.instantiate() as HomeScreen
		root.add_child(home2)
		await process_frame
		_assert_true(home2.btn_lanjutkan != null and not home2.btn_lanjutkan.visible, "HomeScreen hides BtnLanjutkan when no save exists")
		home2.queue_free()
		await process_frame

	# Clean up temp file and restore previous GameManager state
	var abs_tmp := ProjectSettings.globalize_path(tmp_save)
	if FileAccess.file_exists(tmp_save):
		DirAccess.remove_absolute(abs_tmp)

	gm.set(&"saved_level_path", prev_level)
	gm.set(&"highest_sector", prev_sector)
	var restored_endings: Array[String] = []
	for e in prev_endings:
		restored_endings.append(String(e))
	gm.set(&"unlocked_endings", restored_endings)
	gm.set(&"reduce_screen_shake", prev_shake)
	gm.set(&"bgm_muted", prev_mute)
	gm.call(&"_apply_bgm_mute_to_bus", prev_mute)


func _test_guard_avoids_and_retreats_from_active_laser() -> void:
	var lvl2_packed := load("res://scenes/levels/level_02.tscn") as PackedScene
	var laser_scene := load("res://scenes/interactables/laser_trap.tscn") as PackedScene
	if lvl2_packed == null or laser_scene == null:
		_assert_true(false, "level_02.tscn and laser_trap.tscn load for laser avoidance test")
		return

	var lvl2 := lvl2_packed.instantiate()
	root.add_child(lvl2)
	await physics_frame

	var plate_a := lvl2.get_node("PlateA") as InteractButton
	var gate_top := lvl2.get_node("ExitGateTop") as BulkheadGate
	var mc := lvl2.get_node("MC") as CharacterBody2D
	var guard := lvl2.get_node("YellowGuard") as CharacterBody2D
	var ai := guard.get_node("GuardAIController") as GuardAIController
	var input_ctrl := mc.get_node("PlayerInputController")
	input_ctrl.set_physics_process(false)

	# Open ExitGateTop so the 1-tile doorway at (88, 104) is open, then place a vertical LaserTrap inside it.
	plate_a.set_pressed(true, false)
	await physics_frame
	await physics_frame
	_assert_eq(gate_top.is_open(), true, "ExitGateTop opens for laser corridor test")

	var door_laser := laser_scene.instantiate() as LaserTrap
	door_laser.position = Vector2(88, 104)
	door_laser.mode = LaserTrap.Mode.SWITCH_CONTROLLED
	door_laser.start_active = false
	door_laser.play_sfx = false
	lvl2.add_child(door_laser)
	await physics_frame

	# 1. With laser OFF, Guard spots MC across (88, 104) and begins ALERT -> CHASE.
	guard.global_position = Vector2(114, 104)
	mc.global_position = Vector2(58, 104)
	ai._look_dir = Vector2.LEFT
	ai.refresh_navigation_grid()
	ai._navigator.find_world_path(Vector2(114, 104), Vector2(58, 104), true)
	_assert_eq(ai._navigator.did_last_path_reach_goal(), true, "A* reaches across doorway while LaserTrap is OFF")

	ai._scan_vision(0.016)
	_assert_eq(ai.get_state(), GuardAIController.State.ALERT, "Guard alerts on MC while LaserTrap is OFF")
	for _i in range(28):
		await physics_frame
	_assert_eq(ai.get_state(), GuardAIController.State.CHASE, "Guard enters CHASE while LaserTrap is OFF")

	# 2. Activate LaserTrap (State.ON): A* blocks, Guard disengages from chase, and never crosses x <= 88.
	door_laser._set_state(LaserTrap.State.ON, false)
	ai._navigator.find_world_path(guard.global_position, Vector2(58, 104), true)
	_assert_eq(ai._navigator.did_last_path_reach_goal(), false, "A* blocks doorway when LaserTrap turns ON")

	var min_guard_x := guard.global_position.x
	for _j in range(36):
		await physics_frame
		min_guard_x = minf(min_guard_x, guard.global_position.x)

	_assert_true(min_guard_x > 92.0, "Guard stops before active LaserTrap instead of walking through; min_x=" + str(min_guard_x))
	_assert_true(ai.get_state() != GuardAIController.State.CHASE and ai.get_state() != GuardAIController.State.ALERT, "Guard cancels CHASE/ALERT when blocked by active LaserTrap")
	_assert_true(ai._target_node == null, "Guard clears target lock when active LaserTrap blocks chase")

	# 3. Place Guard right beside active LaserTrap -> Guard actively retreats away from the beam.
	guard.global_position = Vector2(96, 104)
	ai._look_dir = Vector2.LEFT
	var start_dist := guard.global_position.distance_to(door_laser.global_position)
	for _k in range(25):
		await physics_frame
	var end_dist := guard.global_position.distance_to(door_laser.global_position)
	_assert_true(end_dist > start_dist + 8.0, "Guard retreats away from active LaserTrap (start_dist=%.1f, end_dist=%.1f)" % [start_dist, end_dist])

	# 4. Guard does not re-aggro on MC across an already active LaserTrap.
	guard.global_position = Vector2(106, 104)
	mc.global_position = Vector2(68, 104)
	ai._set_target(null)
	ai._set_state(GuardAIController.State.PATROL)
	ai._look_dir = Vector2.LEFT
	ai._scan_vision(0.016)
	_assert_eq(ai.get_state(), GuardAIController.State.PATROL, "Guard stays in PATROL and ignores unreachable MC behind active LaserTrap")

	# 5. WARNING state also blocks A* path and deters Guard before beam fires.
	door_laser._set_state(LaserTrap.State.WARNING, false)
	ai._navigator.find_world_path(Vector2(114, 104), Vector2(58, 104), true)
	_assert_eq(ai._navigator.did_last_path_reach_goal(), false, "A* blocks doorway during LaserTrap WARNING state")

	# 6. Geometric fallback works even when use_astar is disabled.
	ai.use_astar = false
	door_laser._set_state(LaserTrap.State.ON, false)
	guard.global_position = Vector2(96, 104)
	ai._set_target(mc)
	ai._last_known_pos = mc.global_position
	ai._set_state(GuardAIController.State.CHASE)
	for _m in range(15):
		await physics_frame
	_assert_true(guard.global_position.x > 100.0, "Guard still backs off from active LaserTrap when use_astar is false")
	_assert_true(ai.get_state() != GuardAIController.State.CHASE, "Guard cancels CHASE across LaserTrap even when use_astar is false")
	ai.use_astar = true

	# 7. Turn LaserTrap OFF again -> A* path opens immediately.
	door_laser._set_state(LaserTrap.State.OFF, false)
	ai._navigator.find_world_path(Vector2(114, 104), Vector2(58, 104), true)
	_assert_eq(ai._navigator.did_last_path_reach_goal(), true, "A* reopens doorway once LaserTrap turns OFF")

	lvl2.queue_free()
	await process_frame


func _test_existing_scenes_load_cleanly() -> void:
	for path in [
		"res://scenes/ui/home_screen.tscn",
		"res://scenes/ui/interact_prompt.tscn",
		"res://scenes/ui/level_transition.tscn",
		"res://scenes/ui/pause_menu.tscn",
		"res://scenes/ui/ending_screen.tscn",
		"res://scenes/ui/credits_screen.tscn",
		"res://scenes/levels/level_02.tscn",
		"res://scenes/levels/level_03.tscn",
		"res://scenes/levels/level5.tscn",
		"res://scenes/levels/test_arena.tscn",
	]:
		var packed := load(path) as PackedScene
		_assert_true(packed != null, "Existing scene loads cleanly: " + path)
		if packed != null:
			var inst := packed.instantiate()
			_assert_true(inst != null, "Existing scene instantiates cleanly: " + path)
			if inst != null:
				inst.free()


func _cleanup_root_effects() -> void:
	await process_frame
	for child in root.get_children():
		if child.name != &"GameManager" and child.name != &"MusicManager":
			child.queue_free()
	await process_frame
	await process_frame
