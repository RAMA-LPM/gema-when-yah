class_name ChaseController
extends Node
## Drives Mover4DirComponent toward detected targets using A* grid pathfinding around TileMapLayer/static obstacles.

@export var mover: Mover4DirComponent
@export var detection_zone: Area2D
@export var target_group: StringName = &"player"
@export_range(0.0, 256.0, 1.0) var stop_distance: float = 14.0
@export var chase_always: bool = false

@export_group("Laser Avoidance")
@export var avoid_active_lasers: bool = true
@export var avoid_warning_lasers: bool = true
@export_range(8.0, 64.0, 2.0) var laser_avoid_distance: float = 18.0
@export_range(12.0, 80.0, 2.0) var laser_retreat_distance: float = 26.0

@export_group("A* Navigation")
@export var use_astar: bool = true
@export var allow_diagonal: bool = true
@export var tile_map_layers: Array[TileMapLayer] = []
@export_range(0.02, 1.0, 0.02) var repath_interval: float = 0.1
@export_range(1.0, 16.0, 0.5) var waypoint_reach_distance: float = 5.0
@export_flags_2d_physics var static_obstacle_mask: int = 1

var _target: Node2D = null
var _navigator: AStarGridNavigator = AStarGridNavigator.new()
var _grid_initialized: bool = false
var _path_points: PackedVector2Array = PackedVector2Array()
var _path_index: int = 0
var _path_reached_goal: bool = false
var _repath_timer: float = 0.0
var _body_foot_offset: Vector2 = Vector2.ZERO


func _ready() -> void:
	add_to_group(&"navigation_agents")
	if mover == null:
		push_warning("ChaseController: 'mover' is not assigned in Inspector.")
	elif mover.body != null:
		_body_foot_offset = _find_collision_offset(mover.body)
	if detection_zone != null:
		detection_zone.body_entered.connect(_on_body_entered)
		detection_zone.body_exited.connect(_on_body_exited)


func refresh_navigation_grid() -> void:
	if not use_astar:
		return
	_navigator.build_from_scene(self, tile_map_layers, allow_diagonal, 0, static_obstacle_mask)
	_grid_initialized = true
	_clear_path()


func refresh_dynamic_obstacles() -> void:
	if not use_astar or not _grid_initialized:
		return
	_navigator.refresh_dynamic_obstacles(self, 2.0, true)
	_clear_path()


func _physics_process(delta: float) -> void:
	if mover == null or mover.body == null:
		return

	if use_astar and not _grid_initialized:
		refresh_navigation_grid()

	var foot_pos := mover.body.global_position + _body_foot_offset
	if avoid_active_lasers:
		var threat := LaserTrap.find_closest_active_laser(self, foot_pos, mover.body.global_position, laser_avoid_distance, avoid_warning_lasers)
		if threat != null:
			_clear_path()
			mover.set_move_direction(threat.get_push_away_direction(foot_pos))
			return

	var previous_target := _target
	var target := _resolve_target()
	if target == null:
		_clear_path()
		mover.set_move_direction(Vector2.ZERO)
		return

	var to_target := target.global_position - mover.body.global_position
	if to_target.length() <= stop_distance:
		mover.set_move_direction(Vector2.ZERO)
		return

	if not use_astar or not _navigator.has_grid():
		var direct := LaserTrap.filter_direction_away_from_lasers(self, foot_pos, to_target.normalized(), laser_retreat_distance, avoid_warning_lasers) if avoid_active_lasers else to_target.normalized()
		mover.set_move_direction(direct)
		return

	_repath_timer -= delta
	if target != previous_target or _repath_timer <= 0.0 or _path_points.is_empty():
		_recompute_path(target)

	var move_dir := _compute_astar_move_direction(target)
	if avoid_active_lasers:
		move_dir = LaserTrap.filter_direction_away_from_lasers(self, foot_pos, move_dir, laser_retreat_distance, avoid_warning_lasers)
	mover.set_move_direction(move_dir)


func _recompute_path(target: Node2D) -> void:
	_repath_timer = repath_interval
	var from_pos := mover.body.global_position + _body_foot_offset
	var to_pos := _get_body_foot_position(target)
	_path_points = _navigator.find_world_path(from_pos, to_pos, true)
	_path_reached_goal = _navigator.did_last_path_reach_goal()
	_path_index = 0


func _compute_astar_move_direction(target: Node2D) -> Vector2:
	if _path_points.is_empty():
		if use_astar and _navigator.has_grid() and not _path_reached_goal:
			return Vector2.ZERO
		return (target.global_position - mover.body.global_position).normalized()

	var foot_pos := mover.body.global_position + _body_foot_offset
	while _path_index < _path_points.size() - 1 and foot_pos.distance_to(_path_points[_path_index]) <= waypoint_reach_distance:
		_path_index += 1

	var on_last_waypoint := _path_index >= _path_points.size() - 1
	if on_last_waypoint and _path_reached_goal:
		var target_foot := _get_body_foot_position(target)
		var to_final := target_foot - foot_pos
		if to_final.length_squared() > 0.0001:
			return to_final.normalized()
		return Vector2.ZERO

	var waypoint := _path_points[_path_index]
	var to_waypoint := waypoint - foot_pos
	if on_last_waypoint and not _path_reached_goal and to_waypoint.length() <= waypoint_reach_distance:
		return Vector2.ZERO
	if to_waypoint.length_squared() > 0.0001:
		return to_waypoint.normalized()
	return Vector2.ZERO


func _clear_path() -> void:
	_path_points = PackedVector2Array()
	_path_index = 0
	_path_reached_goal = false
	_repath_timer = 0.0


func _is_valid_target(node: Node2D) -> bool:
	return is_instance_valid(node) and not node.is_queued_for_deletion() and node.is_in_group(target_group)


func _resolve_target() -> Node2D:
	var candidates := _gather_valid_candidates()
	if candidates.is_empty():
		_target = null
		return null

	if candidates.size() == 1:
		_target = candidates[0]
		return _target

	var from_pos := mover.body.global_position + _body_foot_offset
	var best_target: Node2D = null
	var best_score := INF

	for candidate in candidates:
		var to_pos := _get_body_foot_position(candidate)
		var score := _navigator.get_path_cost(from_pos, to_pos) if (use_astar and _navigator.has_grid()) else from_pos.distance_to(to_pos)
		if candidate == _target:
			score *= 0.85
		if score < best_score:
			best_score = score
			best_target = candidate

	_target = best_target
	return _target


func _gather_valid_candidates() -> Array[Node2D]:
	var candidates: Array[Node2D] = []
	if chase_always:
		for node in get_tree().get_nodes_in_group(target_group):
			if node is Node2D and _is_valid_target(node as Node2D):
				candidates.append(node as Node2D)
		return candidates

	if detection_zone == null:
		return candidates

	for body in detection_zone.get_overlapping_bodies():
		if body is Node2D and _is_valid_target(body as Node2D):
			candidates.append(body as Node2D)
	return candidates


func _get_body_foot_position(node: Node2D) -> Vector2:
	return node.global_position + _find_collision_offset(node)


func _find_collision_offset(node: Node2D) -> Vector2:
	for child in node.get_children():
		if child is CollisionShape2D:
			return (child as CollisionShape2D).position
	return Vector2.ZERO


func _on_body_entered(body: Node2D) -> void:
	if not _is_valid_target(_target) and _is_valid_target(body):
		_target = body


func _on_body_exited(body: Node2D) -> void:
	if body == _target:
		_target = null
