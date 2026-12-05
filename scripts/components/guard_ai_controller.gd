class_name GuardAIController
extends Node
## Guard AI that independently scans for Player and Echo targets using its own vision/proximity and picks the closest valid target symmetrically.

enum State { PATROL, ALERT, CHASE, SEARCH, RETURN }

signal state_changed(new_state: State)

const CONE_PATROL_COLOR := Color(0.784, 0.616, 0.329, 0.16)
const CONE_ALERT_COLOR := Color(0.92, 0.25, 0.20, 0.28)
const CONE_RAY_COUNT := 15
const TARGET_HYSTERESIS := 0.9
const CHASE_STALL_GIVE_UP_TIME := 0.45

@export var mover: Mover4DirComponent
@export var target_group: StringName = &"player"

@export_group("Patrol & Speed")
@export_range(10.0, 200.0, 1.0) var patrol_speed: float = 46.0
@export_range(10.0, 240.0, 1.0) var chase_speed: float = 98.0
@export var reset_position_on_echo: bool = false
@export var patrol_waypoints: Array[NodePath] = []
@export var guard_look_angles_deg: Array[float] = []
@export_range(0.5, 10.0, 0.25) var look_switch_interval: float = 2.0
@export_range(1.0, 32.0, 1.0) var stop_distance: float = 8.0

@export_group("Detection & Line of Sight")
@export_range(16.0, 320.0, 4.0) var vision_range: float = 88.0
@export_range(10.0, 180.0, 2.0) var vision_half_angle_deg: float = 46.0
@export_range(0.0, 128.0, 2.0) var proximity_sense_radius: float = 36.0
@export_flags_2d_physics var los_obstacle_mask: int = 1
@export_range(0.05, 1.5, 0.02) var alert_telegraph_duration: float = 0.36
@export_range(0.5, 10.0, 0.25) var search_duration: float = 2.0

@export_group("A* Navigation")
@export var use_astar: bool = true
@export var allow_diagonal: bool = true
@export var tile_map_layers: Array[TileMapLayer] = []
@export_range(0.02, 1.0, 0.02) var repath_interval: float = 0.1
@export_range(1.0, 16.0, 0.5) var waypoint_reach_distance: float = 5.0
@export_flags_2d_physics var static_obstacle_mask: int = 1

@export_group("Laser Avoidance")
@export var avoid_active_lasers: bool = true
@export var avoid_warning_lasers: bool = true
@export_range(8.0, 64.0, 2.0) var laser_avoid_distance: float = 18.0
@export_range(12.0, 80.0, 2.0) var laser_retreat_distance: float = 26.0

@export_group("Visuals & Audio")
@export var vision_cone: Polygon2D
@export var notice_sprite: Sprite2D
@export var alert_light: PointLight2D
@export var alert_sfx: AudioStream

var _state: State = State.PATROL
var _spawn_position: Vector2 = Vector2.ZERO
var _initial_look_dir: Vector2 = Vector2.DOWN
var _look_dir: Vector2 = Vector2.DOWN
var _patrol_points: Array[Vector2] = []
var _patrol_index: int = 0
var _look_angle_index: int = 0
var _look_timer: float = 0.0

var _target_node: Node2D = null
var _target_is_echo: bool = false
var _last_known_pos: Vector2 = Vector2.ZERO
var _state_timer: float = 0.0

var _navigator: AStarGridNavigator = AStarGridNavigator.new()
var _grid_initialized: bool = false
var _path_points: PackedVector2Array = PackedVector2Array()
var _path_index: int = 0
var _path_reached_goal: bool = false
var _repath_timer: float = 0.0
var _body_foot_offset: Vector2 = Vector2.ZERO
var _chase_last_pos: Vector2 = Vector2.ZERO
var _chase_stall_timer: float = 0.0
var _retreating_from_laser: bool = false


func _ready() -> void:
	add_to_group(&"echo_resettable")
	add_to_group(&"navigation_agents")
	add_to_group(&"sound_listeners")

	if mover == null:
		push_warning("GuardAIController: 'mover' is not assigned in Inspector.")
		return

	if mover.body != null:
		_spawn_position = mover.body.global_position
		_body_foot_offset = _find_collision_offset(mover.body)

	_initial_look_dir = mover.initial_direction.normalized() if mover.initial_direction != Vector2.ZERO else Vector2.DOWN
	_look_dir = _initial_look_dir
	_resolve_patrol_waypoints()

	if notice_sprite != null:
		notice_sprite.visible = false
	_sync_cone_color()


func get_state() -> State:
	return _state


func on_acoustic_pulse(source_pos: Vector2, radius: float, _source: Node2D = null) -> void:
	if mover == null or mover.body == null or radius <= 0.0:
		return
	if _state == State.CHASE or _state == State.ALERT:
		return
	if mover.body.global_position.distance_to(source_pos) > radius:
		return

	_set_target(null)
	_last_known_pos = source_pos
	_state_timer = alert_telegraph_duration
	var dir := (source_pos - mover.body.global_position).normalized()
	if dir != Vector2.ZERO:
		_look_dir = dir
		mover.face_direction(_look_dir)
	mover.set_move_direction(Vector2.ZERO)
	_clear_path()
	_set_state(State.ALERT)

	if notice_sprite != null:
		notice_sprite.visible = true
		notice_sprite.scale = Vector2(1.35, 1.35)
		var tw := create_tween()
		tw.tween_property(notice_sprite, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if alert_sfx != null and is_inside_tree():
		EchoEffects.play_echo_sfx(mover.body, mover.body.global_position, alert_sfx, -8.0, 1.0)


func refresh_navigation_grid() -> void:
	if not use_astar:
		return
	_navigator.build_from_scene(self, tile_map_layers, allow_diagonal, 0, static_obstacle_mask)
	_grid_initialized = true
	_clear_path()


func refresh_dynamic_obstacles() -> void:
	if not use_astar or not _grid_initialized:
		return
	_navigator.refresh_dynamic_obstacles(self, 2.0, avoid_warning_lasers)
	_clear_path()


func reset_for_echo_loop() -> void:
	_reset_chase_tracking()
	if not reset_position_on_echo:
		if _state == State.ALERT or _state == State.CHASE or _state == State.SEARCH:
			_set_target(null)
			if notice_sprite != null:
				notice_sprite.visible = false
			_clear_path()
			_set_state(State.RETURN)
		elif _target_node != null and not _target_is_echo:
			_set_target(null)
		return

	if mover != null and mover.body != null:
		mover.body.global_position = _spawn_position
		mover.body.velocity = Vector2.ZERO
		mover.set_move_direction(Vector2.ZERO)
		mover.move_speed = patrol_speed
	_set_target(null)
	_patrol_index = 0
	_look_angle_index = 0
	_look_timer = 0.0
	_state_timer = 0.0
	_look_dir = _initial_look_dir
	_clear_path()
	_set_state(State.PATROL)
	if notice_sprite != null:
		notice_sprite.visible = false


func _physics_process(delta: float) -> void:
	if mover == null or mover.body == null:
		return

	if use_astar and not _grid_initialized:
		refresh_navigation_grid()

	if _handle_laser_avoidance():
		_update_vision_cone()
		return

	_scan_vision(delta)

	match _state:
		State.PATROL:
			_process_patrol(delta)
		State.ALERT:
			_process_alert(delta)
		State.CHASE:
			_process_chase(delta)
		State.SEARCH:
			_process_search(delta)
		State.RETURN:
			_process_return(delta)

	_update_vision_cone()


func _scan_vision(_delta: float) -> void:
	var best_target := _select_best_visible_target()
	if best_target == null:
		return

	_last_known_pos = best_target.global_position
	if _state == State.PATROL or _state == State.RETURN or _state == State.SEARCH:
		_trigger_alert(best_target)
		return

	if best_target != _target_node:
		_set_target(best_target)
		_clear_path()


func _select_best_visible_target() -> Node2D:
	var body_pos := mover.body.global_position
	var best_target: Node2D = null
	var best_score := INF

	for node in get_tree().get_nodes_in_group(target_group):
		if not (node is Node2D):
			continue
		var candidate := node as Node2D
		if not _can_see_target(candidate):
			continue
		var score := body_pos.distance_to(candidate.global_position)
		if candidate == _target_node:
			score *= TARGET_HYSTERESIS
		if score < best_score:
			best_score = score
			best_target = candidate

	return best_target


func _trigger_alert(target: Node2D) -> void:
	_set_target(target)
	_last_known_pos = target.global_position
	_state_timer = alert_telegraph_duration
	_look_dir = (_last_known_pos - mover.body.global_position).normalized()
	if _look_dir == Vector2.ZERO:
		_look_dir = Vector2.DOWN
	mover.set_move_direction(Vector2.ZERO)
	_set_state(State.ALERT)

	if notice_sprite != null:
		notice_sprite.visible = true
		notice_sprite.scale = Vector2(1.4, 1.4)
		var tw := create_tween()
		tw.tween_property(notice_sprite, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if alert_sfx != null:
		EchoEffects.play_echo_sfx(mover.body, mover.body.global_position, alert_sfx, -7.0, 1.0)


func _process_patrol(delta: float) -> void:
	mover.move_speed = patrol_speed
	if _patrol_points.is_empty():
		mover.set_move_direction(Vector2.ZERO)
		if not guard_look_angles_deg.is_empty():
			_look_timer += delta
			if _look_timer >= look_switch_interval:
				_look_timer = 0.0
				_look_angle_index = (_look_angle_index + 1) % guard_look_angles_deg.size()
			var angle_rad := deg_to_rad(guard_look_angles_deg[_look_angle_index])
			_look_dir = Vector2.from_angle(angle_rad)
			mover.face_direction(_look_dir)
		return

	var target_pt := _patrol_points[_patrol_index]
	if mover.body.global_position.distance_to(target_pt) <= waypoint_reach_distance + 2.0:
		_patrol_index = (_patrol_index + 1) % _patrol_points.size()
		_clear_path()
		target_pt = _patrol_points[_patrol_index]

	# Use 0.0 stop distance so patrol does not halt before reaching waypoint_reach_distance + 2.0.
	_move_toward_point(target_pt, delta, 0.0)


func _process_alert(delta: float) -> void:
	mover.set_move_direction(Vector2.ZERO)
	if is_instance_valid(_target_node) and not _target_node.is_queued_for_deletion():
		if _can_see_target(_target_node):
			_last_known_pos = _target_node.global_position
		var dir := (_last_known_pos - mover.body.global_position).normalized()
		if dir != Vector2.ZERO:
			_look_dir = dir
			mover.face_direction(_look_dir)

	if avoid_active_lasers and _is_point_blocked_by_laser(_last_known_pos):
		_disengage_from_laser()
		return

	_state_timer -= delta
	if _state_timer <= 0.0:
		_clear_path()
		_set_state(State.CHASE)


func _process_chase(delta: float) -> void:
	mover.move_speed = chase_speed
	var target_alive := is_instance_valid(_target_node) and not _target_node.is_queued_for_deletion()
	var sees_target := target_alive and _can_see_target(_target_node)
	if sees_target:
		_last_known_pos = _target_node.global_position
		_chase_stall_timer = 0.0
		_chase_last_pos = mover.body.global_position
	elif mover.body.global_position.distance_to(_last_known_pos) <= stop_distance + 4.0:
		_enter_search_state(target_alive, false)
		return

	if avoid_active_lasers and _is_point_blocked_by_laser(_last_known_pos):
		_disengage_from_laser()
		return

	_move_toward_point(_last_known_pos, delta)

	if sees_target:
		return

	# Target is out of sight (e.g. locked behind a closed BulkheadGate); disengage if unreachable or stalled.
	if _is_chase_blocked_at_dead_end():
		_enter_search_state(target_alive, true)
		return

	var current_pos := mover.body.global_position
	var moved := current_pos.distance_to(_chase_last_pos)
	_chase_last_pos = current_pos
	if moved < maxf(0.25, chase_speed * delta * 0.2):
		_chase_stall_timer += delta
		if _chase_stall_timer >= CHASE_STALL_GIVE_UP_TIME:
			_enter_search_state(target_alive, true)
	else:
		_chase_stall_timer = 0.0


func _enter_search_state(target_alive: bool, path_blocked: bool) -> void:
	mover.set_move_direction(Vector2.ZERO)
	_chase_stall_timer = 0.0
	if path_blocked:
		_set_target(null)
		_state_timer = minf(search_duration, 0.55)
	else:
		_state_timer = minf(search_duration, 0.45) if (_target_is_echo and not target_alive) else search_duration
	_set_state(State.SEARCH)


func _is_chase_blocked_at_dead_end() -> bool:
	if not use_astar or not _navigator.has_grid() or _path_reached_goal:
		return false
	if _path_points.is_empty():
		return true
	var foot_pos := mover.body.global_position + _body_foot_offset
	return _path_index >= _path_points.size() - 1 and foot_pos.distance_to(_path_points[_path_index]) <= waypoint_reach_distance


func _reset_chase_tracking() -> void:
	_chase_stall_timer = 0.0
	_chase_last_pos = mover.body.global_position if (mover != null and mover.body != null) else Vector2.ZERO
	_retreating_from_laser = false


func _process_search(delta: float) -> void:
	mover.set_move_direction(Vector2.ZERO)
	_look_dir = _look_dir.rotated(delta * 2.4)
	mover.face_direction(_look_dir)
	_state_timer -= delta
	if _state_timer <= 0.0:
		if notice_sprite != null:
			notice_sprite.visible = false
		_set_target(null)
		_clear_path()
		_set_state(State.RETURN)


func _process_return(delta: float) -> void:
	mover.move_speed = patrol_speed
	var return_pt := _patrol_points[_patrol_index] if not _patrol_points.is_empty() else _spawn_position
	if mover.body.global_position.distance_to(return_pt) <= waypoint_reach_distance + 2.0:
		mover.set_move_direction(Vector2.ZERO)
		if _patrol_points.is_empty():
			_look_dir = _initial_look_dir
			mover.face_direction(_look_dir)
		_set_state(State.PATROL)
		return
	if avoid_active_lasers and _is_point_blocked_by_laser(return_pt):
		mover.set_move_direction(Vector2.ZERO)
		return
	_move_toward_point(return_pt, delta, 0.0)


func _move_toward_point(target_world: Vector2, delta: float, custom_stop_distance: float = stop_distance) -> void:
	var to_target := target_world - mover.body.global_position
	if to_target.length() <= custom_stop_distance:
		mover.set_move_direction(Vector2.ZERO)
		return

	if not use_astar or not _navigator.has_grid():
		var direct := _filter_move_dir_for_lasers(to_target.normalized())
		if direct != Vector2.ZERO:
			_look_dir = direct
		mover.set_move_direction(direct)
		return

	_repath_timer -= delta
	if _repath_timer <= 0.0 or _path_points.is_empty():
		_recompute_path(target_world)

	var move_dir := _filter_move_dir_for_lasers(_compute_astar_move_direction(target_world))
	if move_dir != Vector2.ZERO:
		_look_dir = move_dir
	mover.set_move_direction(move_dir)


func _recompute_path(target_world: Vector2) -> void:
	_repath_timer = repath_interval
	var from_pos := mover.body.global_position + _body_foot_offset
	var to_pos := target_world + _body_foot_offset
	_path_points = _navigator.find_world_path(from_pos, to_pos, true)
	_path_reached_goal = _navigator.did_last_path_reach_goal()
	_path_index = 0


func _compute_astar_move_direction(target_world: Vector2) -> Vector2:
	if _path_points.is_empty():
		if use_astar and _navigator.has_grid() and not _path_reached_goal:
			return Vector2.ZERO
		return (target_world - mover.body.global_position).normalized()

	var foot_pos := mover.body.global_position + _body_foot_offset
	while _path_index < _path_points.size() - 1 and foot_pos.distance_to(_path_points[_path_index]) <= waypoint_reach_distance:
		_path_index += 1

	var on_last := _path_index >= _path_points.size() - 1
	if on_last and _path_reached_goal:
		var to_final := (target_world + _body_foot_offset) - foot_pos
		return to_final.normalized() if to_final.length_squared() > 0.0001 else Vector2.ZERO

	var to_wp := _path_points[_path_index] - foot_pos
	if on_last and not _path_reached_goal and to_wp.length() <= waypoint_reach_distance:
		return Vector2.ZERO
	return to_wp.normalized() if to_wp.length_squared() > 0.0001 else Vector2.ZERO


func _can_see_target(target: Node2D) -> bool:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return false
	if not target.is_in_group(target_group) or _is_player_invincible(target):
		return false
	var origin := mover.body.global_position
	var target_pos := target.global_position
	var to_target := target_pos - origin
	var dist := to_target.length()
	if dist > vision_range:
		return false
	if dist > proximity_sense_radius and dist > 0.001:
		var cos_limit := cos(deg_to_rad(vision_half_angle_deg))
		if _look_dir.normalized().dot(to_target / dist) < cos_limit:
			return false
	if not _has_line_of_sight(target):
		return false
	if avoid_active_lasers and _is_point_blocked_by_laser(target_pos):
		return false
	return true


func _handle_laser_avoidance() -> bool:
	if not avoid_active_lasers or not mover.body.is_inside_tree():
		_retreating_from_laser = false
		return false
	var check_radius := laser_retreat_distance if _retreating_from_laser else laser_avoid_distance
	var foot_pos := mover.body.global_position + _body_foot_offset
	var threat := LaserTrap.find_closest_active_laser(self, foot_pos, mover.body.global_position, check_radius, avoid_warning_lasers)
	if threat == null:
		_retreating_from_laser = false
		return false

	_retreating_from_laser = true
	if _state == State.ALERT or _state == State.CHASE:
		_disengage_from_laser()

	var away := threat.get_push_away_direction(foot_pos)
	mover.move_speed = patrol_speed
	_look_dir = away
	mover.set_move_direction(away)
	return true


func _disengage_from_laser() -> void:
	_set_target(null)
	_clear_path()
	_chase_stall_timer = 0.0
	if notice_sprite != null:
		notice_sprite.visible = false
	_set_state(State.RETURN)


func _is_point_blocked_by_laser(target_world: Vector2) -> bool:
	if not is_inside_tree() or mover == null or mover.body == null:
		return false
	var foot_pos := mover.body.global_position + _body_foot_offset
	var target_foot := target_world + _body_foot_offset
	if not LaserTrap.segment_hits_active_laser(self, foot_pos, target_foot, 5.0, avoid_warning_lasers):
		return false
	if use_astar and _navigator.has_grid():
		_navigator.find_world_path(foot_pos, target_foot, true)
		return not _navigator.did_last_path_reach_goal()
	return true


func _filter_move_dir_for_lasers(move_dir: Vector2) -> Vector2:
	if not avoid_active_lasers:
		return move_dir
	return LaserTrap.filter_direction_away_from_lasers(self, mover.body.global_position + _body_foot_offset, move_dir, laser_retreat_distance, avoid_warning_lasers)


func _has_line_of_sight(target: Node2D) -> bool:
	if not mover.body.is_inside_tree():
		return false
	var world := mover.body.get_world_2d()
	if world == null:
		return false
	var query := PhysicsRayQueryParameters2D.create(
		mover.body.global_position,
		target.global_position,
		los_obstacle_mask,
		[mover.body.get_rid()]
	)
	var hit := world.direct_space_state.intersect_ray(query)
	return hit.is_empty()


func _update_vision_cone() -> void:
	if vision_cone == null or not mover.body.is_inside_tree():
		return
	var world := mover.body.get_world_2d()
	if world == null:
		return

	var space := world.direct_space_state
	var origin := mover.body.global_position
	var base_angle := _look_dir.angle()
	var half_rad := deg_to_rad(vision_half_angle_deg)
	var exclude := [mover.body.get_rid()]

	var poly := PackedVector2Array([Vector2.ZERO])
	for i in range(CONE_RAY_COUNT):
		var t := float(i) / float(CONE_RAY_COUNT - 1)
		var ray_angle := lerpf(base_angle - half_rad, base_angle + half_rad, t)
		var ray_end := origin + Vector2.from_angle(ray_angle) * vision_range
		var query := PhysicsRayQueryParameters2D.create(origin, ray_end, los_obstacle_mask, exclude)
		var hit := space.intersect_ray(query)
		var world_hit: Vector2 = hit["position"] if not hit.is_empty() else ray_end
		poly.append(vision_cone.to_local(world_hit))
	vision_cone.polygon = poly


func _set_state(new_state: State) -> void:
	if _state == new_state:
		return
	_state = new_state
	_reset_chase_tracking()
	_sync_cone_color()
	if notice_sprite != null and new_state != State.ALERT and new_state != State.CHASE and new_state != State.SEARCH:
		notice_sprite.visible = false
	state_changed.emit(_state)


func _sync_cone_color() -> void:
	if vision_cone == null:
		return
	match _state:
		State.ALERT, State.CHASE, State.SEARCH:
			vision_cone.color = CONE_ALERT_COLOR
		_:
			vision_cone.color = CONE_PATROL_COLOR


func _resolve_patrol_waypoints() -> void:
	_patrol_points.clear()
	for path in patrol_waypoints:
		var node := get_node_or_null(path)
		if node is Node2D:
			_patrol_points.append((node as Node2D).global_position)


func _clear_path() -> void:
	_path_points = PackedVector2Array()
	_path_index = 0
	_path_reached_goal = false
	_repath_timer = 0.0


func _set_target(node: Node2D) -> void:
	_target_node = node
	_target_is_echo = node != null and node.is_in_group(&"echo")


func _is_player_invincible(node: Node2D) -> bool:
	if node.is_in_group(&"echo"):
		return false
	for child in node.get_children():
		if child is EchoRecorderComponent:
			return (child as EchoRecorderComponent).is_invincible()
	return false


func _find_collision_offset(node: Node2D) -> Vector2:
	for child in node.get_children():
		if child is CollisionShape2D:
			return (child as CollisionShape2D).position
	return Vector2.ZERO
