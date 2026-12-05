class_name AStarGridNavigator
extends RefCounted
## Builds and queries an AStarGrid2D from scene TileMapLayer collision tiles and static/dynamic obstacles.

var _astar: AStarGrid2D
var _reference_layer: TileMapLayer
var _tile_layers: Array[TileMapLayer] = []
var _cell_size: Vector2 = Vector2(16.0, 16.0)
var _has_grid: bool = false
var _last_reached_goal: bool = false
var _base_solid_cells: Dictionary = {}


func build_from_scene(
	context: Node,
	explicit_layers: Array[TileMapLayer] = [],
	allow_diagonal: bool = true,
	physics_layer_index: int = 0,
	static_obstacle_mask: int = 1
) -> bool:
	_has_grid = false
	_astar = null
	_reference_layer = null
	_tile_layers.clear()
	_base_solid_cells.clear()

	if not explicit_layers.is_empty():
		for layer in explicit_layers:
			if is_instance_valid(layer) and layer.tile_set != null:
				_tile_layers.append(layer)
	else:
		_collect_tile_layers(context)

	if _tile_layers.is_empty():
		return false

	_reference_layer = _tile_layers[0]
	_cell_size = Vector2(_reference_layer.tile_set.tile_size)
	if _cell_size.x <= 0.0 or _cell_size.y <= 0.0:
		return false

	var union_rect := _compute_world_grid_rect()
	if union_rect.size.x <= 0 or union_rect.size.y <= 0:
		return false

	_astar = AStarGrid2D.new()
	_astar.region = union_rect
	_astar.cell_size = _cell_size
	_astar.diagonal_mode = (
		AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		if allow_diagonal
		else AStarGrid2D.DIAGONAL_MODE_NEVER
	)
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	_astar.update()

	var space_state: PhysicsDirectSpaceState2D = null
	if static_obstacle_mask != 0 and _reference_layer.is_inside_tree():
		space_state = _reference_layer.get_world_2d().direct_space_state
	for x in range(union_rect.position.x, union_rect.end.x):
		for y in range(union_rect.position.y, union_rect.end.y):
			var cell := Vector2i(x, y)
			var tile_blocked := _is_tile_cell_blocked(cell, physics_layer_index)
			if tile_blocked or _has_static_body_at_cell(cell, space_state, static_obstacle_mask):
				_base_solid_cells[cell] = true
				_astar.set_point_solid(cell, true)

	_has_grid = true
	refresh_dynamic_obstacles(context)
	return true


func refresh_dynamic_obstacles(
	context: Node,
	laser_padding: float = 2.0,
	include_warning_lasers: bool = true
) -> void:
	if not has_grid():
		return
	var region := _astar.region
	for x in range(region.position.x, region.end.x):
		for y in range(region.position.y, region.end.y):
			var cell := Vector2i(x, y)
			_astar.set_point_solid(cell, _base_solid_cells.has(cell))

	if context == null or not context.is_inside_tree():
		return
	var tree := context.get_tree()
	for gate_node in tree.get_nodes_in_group(&"bulkhead_gates"):
		if not is_instance_valid(gate_node) or gate_node.is_queued_for_deletion():
			continue
		if gate_node is BulkheadGate:
			var gate := gate_node as BulkheadGate
			if not gate.is_open():
				_mark_gate_cells(gate)

	for laser_node in tree.get_nodes_in_group(&"laser_traps"):
		if not is_instance_valid(laser_node) or laser_node.is_queued_for_deletion():
			continue
		if laser_node is LaserTrap:
			var trap := laser_node as LaserTrap
			if trap.is_hazard_active(include_warning_lasers):
				set_world_rect_blocked(trap.get_beam_world_rect(laser_padding), true)


func set_world_rect_blocked(world_rect: Rect2, blocked: bool) -> void:
	if not has_grid():
		return
	var min_cell := world_to_cell(world_rect.position)
	var max_cell := world_to_cell(world_rect.end - Vector2(0.01, 0.01))
	for x in range(min_cell.x, max_cell.x + 1):
		for y in range(min_cell.y, max_cell.y + 1):
			var cell := Vector2i(x, y)
			if not _astar.is_in_boundsv(cell):
				continue
			var solid := blocked or _base_solid_cells.has(cell)
			_astar.set_point_solid(cell, solid)


func has_grid() -> bool:
	return _has_grid and _astar != null


func did_last_path_reach_goal() -> bool:
	return _last_reached_goal


func get_cell_size() -> Vector2:
	return _cell_size


func world_to_cell(world_pos: Vector2) -> Vector2i:
	if _reference_layer == null:
		return Vector2i.ZERO
	return _reference_layer.local_to_map(_reference_layer.to_local(world_pos))


func cell_to_world(cell: Vector2i) -> Vector2:
	if _reference_layer == null:
		return Vector2.ZERO
	return _reference_layer.to_global(_reference_layer.map_to_local(cell))


func find_world_path(from_world: Vector2, to_world: Vector2, allow_partial: bool = true) -> PackedVector2Array:
	_last_reached_goal = false
	var result := PackedVector2Array()
	if not has_grid():
		return result

	var start_cell := _resolve_walkable_cell(world_to_cell(from_world))
	var goal_cell := _resolve_walkable_cell(world_to_cell(to_world))
	if not _astar.is_in_boundsv(start_cell) or not _astar.is_in_boundsv(goal_cell):
		return result

	var id_path := _astar.get_id_path(start_cell, goal_cell, allow_partial)
	if id_path.is_empty():
		return result

	_last_reached_goal = (id_path[id_path.size() - 1] == goal_cell)
	var start_idx := 1 if id_path.size() > 1 else 0
	for i in range(start_idx, id_path.size()):
		result.append(cell_to_world(id_path[i]))
	return result


func get_path_cost(from_world: Vector2, to_world: Vector2) -> float:
	if not has_grid():
		return from_world.distance_to(to_world)
	var path := find_world_path(from_world, to_world, true)
	if path.is_empty():
		return INF
	var total := from_world.distance_to(path[0])
	for i in range(path.size() - 1):
		total += path[i].distance_to(path[i + 1])
	if not _last_reached_goal:
		total += 100000.0
	return total


func _collect_tile_layers(context: Node) -> void:
	if context == null or not context.is_inside_tree():
		return
	var root := context.get_tree().current_scene
	if root == null:
		root = context.get_tree().root
	if root == null:
		return
	_scan_tile_layers(root)


func _scan_tile_layers(node: Node) -> void:
	if node is TileMapLayer:
		var layer := node as TileMapLayer
		if layer.enabled and layer.tile_set != null:
			_tile_layers.append(layer)
	for child in node.get_children():
		_scan_tile_layers(child)


func _compute_world_grid_rect() -> Rect2i:
	var has_rect := false
	var combined := Rect2i()
	for layer in _tile_layers:
		var rect := layer.get_used_rect()
		if rect.size.x <= 0 or rect.size.y <= 0:
			continue
		var top_left_world := layer.to_global(layer.map_to_local(rect.position))
		var bottom_right_world := layer.to_global(layer.map_to_local(rect.end - Vector2i.ONE))
		var min_cell := world_to_cell(top_left_world)
		var max_cell := world_to_cell(bottom_right_world)
		var mapped_rect := Rect2i(min_cell, max_cell - min_cell + Vector2i.ONE)
		if not has_rect:
			combined = mapped_rect
			has_rect = true
		else:
			combined = combined.merge(mapped_rect)
	return combined


func _is_tile_cell_blocked(cell: Vector2i, physics_layer_index: int) -> bool:
	var world_center := cell_to_world(cell)
	var has_floor_tile := false

	for layer in _tile_layers:
		var layer_cell := layer.local_to_map(layer.to_local(world_center))
		var data := layer.get_cell_tile_data(layer_cell)
		if data == null:
			continue
		has_floor_tile = true
		if layer.tile_set != null and physics_layer_index < layer.tile_set.get_physics_layers_count():
			if data.get_collision_polygons_count(physics_layer_index) > 0:
				return true

	return not has_floor_tile


func _has_static_body_at_cell(
	cell: Vector2i,
	space_state: PhysicsDirectSpaceState2D,
	static_obstacle_mask: int
) -> bool:
	if space_state == null:
		return false
	var query := PhysicsPointQueryParameters2D.new()
	query.position = cell_to_world(cell)
	query.collision_mask = static_obstacle_mask
	query.collide_with_bodies = true
	query.collide_with_areas = false
	for hit in space_state.intersect_point(query, 8):
		var collider: Variant = hit.get("collider")
		if collider is BulkheadGate:
			continue
		if collider is StaticBody2D:
			return true
	return false


func _mark_gate_cells(gate: BulkheadGate) -> void:
	var search_rect := Rect2(gate.global_position - Vector2(16.0, 16.0), Vector2(32.0, 32.0))
	var min_cell := world_to_cell(search_rect.position)
	var max_cell := world_to_cell(search_rect.end)
	for x in range(min_cell.x, max_cell.x + 1):
		for y in range(min_cell.y, max_cell.y + 1):
			var cell := Vector2i(x, y)
			if _astar.is_in_boundsv(cell) and gate.contains_world_point(cell_to_world(cell)):
				_astar.set_point_solid(cell, true)


func _resolve_walkable_cell(cell: Vector2i) -> Vector2i:
	if not _astar.is_in_boundsv(cell):
		return cell.clamp(_astar.region.position, _astar.region.end - Vector2i.ONE)
	if not _astar.is_point_solid(cell):
		return cell

	var best_cell := cell
	var best_dist := INF
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var neighbor := cell + Vector2i(dx, dy)
			if _astar.is_in_boundsv(neighbor) and not _astar.is_point_solid(neighbor):
				var dist := Vector2(dx, dy).length_squared()
				if dist < best_dist:
					best_dist = dist
					best_cell = neighbor
	return best_cell
