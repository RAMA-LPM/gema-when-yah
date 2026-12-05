class_name SecurityDrone
extends Node2D
## Drone pengawas melayang (tidak terhalang crate rendah) yang memindai dengan VisionCone
## dan membunyikan alarm memanggil Guard terdekat saat mendeteksi MC atau EchoClone.

signal target_spotted(target: Node2D)

const CONE_IDLE_COLOR := Color(0.784, 0.616, 0.329, 0.16)
const CONE_ALERT_COLOR := Color(0.95, 0.28, 0.22, 0.30)
const CONE_RAY_COUNT := 13
const DEFAULT_ALARM_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/10_Foley_Shields_Alarms/combat_fx_alarm_01.wav")

@export var target_group: StringName = &"player"
@export var detect_echo: bool = true
@export var reset_on_echo_loop: bool = true

@export_group("Movement & Sweep")
@export var patrol_waypoints: Array[NodePath] = []
@export_range(10.0, 160.0, 2.0) var patrol_speed: float = 48.0
@export_range(10.0, 180.0, 5.0) var sweep_speed_deg: float = 55.0

@export_group("Detection & Alarm")
@export_range(24.0, 240.0, 4.0) var vision_range: float = 84.0
@export_range(10.0, 120.0, 2.0) var vision_half_angle_deg: float = 36.0
@export_flags_2d_physics var los_obstacle_mask: int = 1
@export_range(48.0, 480.0, 8.0) var alarm_radius: float = 180.0
@export_range(0.5, 10.0, 0.25) var alarm_cooldown: float = 2.5

@export_group("Visuals & Audio")
@export var sprite: AnimatedSprite2D
@export var vision_cone: Polygon2D
@export var notice_sprite: Sprite2D
@export var drone_light: PointLight2D
@export var alarm_sfx: AudioStream = DEFAULT_ALARM_SFX

var _spawn_pos: Vector2 = Vector2.ZERO
var _patrol_points: Array[Vector2] = []
var _patrol_index: int = 0
var _look_dir: Vector2 = Vector2.DOWN
var _alarm_timer: float = 0.0
var _alert_flash_timer: float = 0.0


func _ready() -> void:
	if reset_on_echo_loop:
		add_to_group(&"echo_resettable")
	_spawn_pos = global_position
	_resolve_waypoints()
	if notice_sprite != null:
		notice_sprite.visible = false
	_sync_cone_color(false)


func _physics_process(delta: float) -> void:
	if _alarm_timer > 0.0:
		_alarm_timer = maxf(0.0, _alarm_timer - delta)
	if _alert_flash_timer > 0.0:
		_alert_flash_timer = maxf(0.0, _alert_flash_timer - delta)
		if _alert_flash_timer <= 0.0:
			if notice_sprite != null:
				notice_sprite.visible = false
			_sync_cone_color(false)

	_update_movement(delta)
	_scan_targets()
	_update_vision_cone()


func reset_for_echo_loop() -> void:
	if not reset_on_echo_loop:
		return
	global_position = _spawn_pos
	_patrol_index = 0
	_look_dir = Vector2.DOWN
	_alarm_timer = 0.0
	_alert_flash_timer = 0.0
	if notice_sprite != null:
		notice_sprite.visible = false
	_sync_cone_color(false)


func _update_movement(delta: float) -> void:
	if _patrol_points.is_empty():
		_look_dir = _look_dir.rotated(deg_to_rad(sweep_speed_deg) * delta)
		return

	var target_pt := _patrol_points[_patrol_index]
	var to_pt := target_pt - global_position
	var dist := to_pt.length()
	if dist <= 4.0:
		_patrol_index = (_patrol_index + 1) % _patrol_points.size()
		return

	var move_dir := to_pt / dist
	_look_dir = move_dir
	global_position += move_dir * minf(patrol_speed * delta, dist)


func _scan_targets() -> void:
	if _alarm_timer > 0.0 or not is_inside_tree():
		return

	for node in get_tree().get_nodes_in_group(target_group):
		if not (node is Node2D):
			continue
		var candidate := node as Node2D
		if not detect_echo and candidate.is_in_group(&"echo"):
			continue
		if _can_see_target(candidate):
			_trigger_alarm(candidate)
			return


func _can_see_target(target: Node2D) -> bool:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return false
	var to_target := target.global_position - global_position
	var dist := to_target.length()
	if dist > vision_range or dist <= 0.001:
		return false
	var cos_limit := cos(deg_to_rad(vision_half_angle_deg))
	if _look_dir.normalized().dot(to_target / dist) < cos_limit:
		return false
	var world := get_world_2d()
	if world == null:
		return false
	var query := PhysicsRayQueryParameters2D.create(global_position, target.global_position, los_obstacle_mask)
	return world.direct_space_state.intersect_ray(query).is_empty()


func _trigger_alarm(target: Node2D) -> void:
	_alarm_timer = alarm_cooldown
	_alert_flash_timer = 1.2
	_sync_cone_color(true)
	if notice_sprite != null:
		notice_sprite.visible = true

	if is_inside_tree():
		EchoEffects.spawn_echo_pulse(self, target.global_position, Color(1.0, 0.35, 0.25, 0.9), 48.0, 0.55, 1.3)
		if alarm_sfx != null:
			EchoEffects.play_echo_sfx(self, global_position, alarm_sfx, -7.0, 1.1)
		get_tree().call_group(&"sound_listeners", &"on_acoustic_pulse", target.global_position, alarm_radius, self)

	target_spotted.emit(target)


func _update_vision_cone() -> void:
	if vision_cone == null or not is_inside_tree():
		return
	var world := get_world_2d()
	if world == null:
		return

	var space := world.direct_space_state
	var base_angle := _look_dir.angle()
	var half_rad := deg_to_rad(vision_half_angle_deg)
	var poly := PackedVector2Array([Vector2.ZERO])

	for i in range(CONE_RAY_COUNT):
		var t := float(i) / float(CONE_RAY_COUNT - 1)
		var ray_angle := lerpf(base_angle - half_rad, base_angle + half_rad, t)
		var ray_end := global_position + Vector2.from_angle(ray_angle) * vision_range
		var query := PhysicsRayQueryParameters2D.create(global_position, ray_end, los_obstacle_mask)
		var hit := space.intersect_ray(query)
		var world_hit: Vector2 = hit["position"] if not hit.is_empty() else ray_end
		poly.append(vision_cone.to_local(world_hit))
	vision_cone.polygon = poly


func _sync_cone_color(alerted: bool) -> void:
	if vision_cone != null:
		vision_cone.color = CONE_ALERT_COLOR if alerted else CONE_IDLE_COLOR
	if drone_light != null:
		drone_light.color = Color(1.0, 0.3, 0.22, 1.0) if alerted else Color(0.784, 0.616, 0.329, 1.0)


func _resolve_waypoints() -> void:
	_patrol_points.clear()
	for path in patrol_waypoints:
		var node := get_node_or_null(path)
		if node is Node2D:
			_patrol_points.append((node as Node2D).global_position)
