class_name EchoTraceLayer
extends Control
## Draws and animates the dashed echo trace, amber cube node, cross marker, and expanding echo rings.

const TRACE_COLOR := Color(0.431, 0.463, 0.506, 0.42) # #6E7681
const SIGNAL_COLOR := Color(0.784, 0.616, 0.329, 0.85) # #C89D54
const AMBER_COLOR := Color(0.784, 0.616, 0.329, 0.85) # #C89D54
const CROSS_COLOR := Color(0.831, 0.843, 0.867, 0.42) # #D4D7DD

const PATH_POINTS: Array[Vector2] = [
	Vector2(0.0, 68.5),
	Vector2(161.0, 68.5),
	Vector2(204.0, 18.5),
	Vector2(327.5, 18.5),
]
const NODE_BASE_POS := Vector2(349.2, 18.0)
const CROSS_BASE_POS := Vector2(373.4, 18.0)

var trace_progress: float = 0.0:
	set(value):
		trace_progress = clampf(value, 0.0, 1.0)
		queue_redraw()

var node_reveal: float = 0.0:
	set(value):
		node_reveal = clampf(value, 0.0, 1.0)
		queue_redraw()

var _elapsed: float = 0.0
var _signal_t: float = -1.0
var _signal_cooldown: float = 1.6
var _echo_rings: Array[Dictionary] = []
var _node_style: StyleBoxFlat


func _ready() -> void:
	_node_style = StyleBoxFlat.new()
	_node_style.bg_color = AMBER_COLOR
	_node_style.set_corner_radius_all(3)


func _process(delta: float) -> void:
	_elapsed += delta

	# Periodic traveling signal pulse along the dashed trace after intro finishes
	if trace_progress >= 0.99 and node_reveal >= 0.99:
		if _signal_t < 0.0:
			_signal_cooldown -= delta
			if _signal_cooldown <= 0.0:
				_signal_t = 0.0
		else:
			_signal_t += delta * 0.72
			if _signal_t >= 1.0:
				_signal_t = -1.0
				_signal_cooldown = 2.8
				spawn_echo_ring(1.0)

	# Update expanding echo rings
	for i in range(_echo_rings.size() - 1, -1, -1):
		var ring: Dictionary = _echo_rings[i]
		ring["age"] = float(ring["age"]) + delta
		if float(ring["age"]) >= float(ring["duration"]):
			_echo_rings.remove_at(i)

	queue_redraw()


func spawn_echo_ring(strength: float = 1.0) -> void:
	_echo_rings.append({
		"age": 0.0,
		"duration": 1.65,
		"max_radius": 52.0 * strength,
		"strength": strength,
	})


func trigger_burst() -> void:
	spawn_echo_ring(1.8)
	spawn_echo_ring(1.2)


func _draw() -> void:
	var total_len := _get_total_path_length()
	if total_len <= 0.0:
		return

	# 1. Draw stepped dashed trace up to trace_progress
	if trace_progress > 0.001:
		_draw_partial_dashed_path(total_len * trace_progress)

	# 2. Draw traveling signal highlight along the trace
	if _signal_t >= 0.0 and _signal_t <= 1.0:
		var sig_pos := _sample_path_at(_signal_t * total_len)
		draw_circle(sig_pos, 5.0, Color(SIGNAL_COLOR.r, SIGNAL_COLOR.g, SIGNAL_COLOR.b, 0.25))
		draw_circle(sig_pos, 2.2, SIGNAL_COLOR)

	# 3. Draw amber node, glow, echo rings, and cross marker
	if node_reveal > 0.001:
		var bob_y := sin(_elapsed * 2.1) * 2.5
		var pulse := 0.85 + 0.15 * sin(_elapsed * 3.0)
		var node_pos := NODE_BASE_POS + Vector2(0.0, bob_y)

		# Expanding echo rings
		for ring in _echo_rings:
			var t := clampf(float(ring["age"]) / float(ring["duration"]), 0.0, 1.0)
			var ease_t := 1.0 - pow(1.0 - t, 3.0)
			var radius := lerpf(8.0, float(ring["max_radius"]), ease_t)
			var ring_alpha := (1.0 - t) * 0.45 * float(ring["strength"])
			draw_arc(node_pos, radius, 0.0, TAU, 40, Color(AMBER_COLOR.r, AMBER_COLOR.g, AMBER_COLOR.b, ring_alpha), 1.4, true)

		# Soft radial glow behind the amber cube
		for step in range(4):
			var glow_r := lerpf(26.0, 9.0, float(step) / 3.0) * pulse * node_reveal
			var glow_a := lerpf(0.05, 0.16, float(step) / 3.0) * node_reveal
			draw_circle(node_pos, glow_r, Color(AMBER_COLOR.r, AMBER_COLOR.g, AMBER_COLOR.b, glow_a))

		# Rotated rounded amber square (14x16, rx=3, 9.718 deg)
		var node_scale := Vector2.ONE * lerpf(0.35, 1.0, node_reveal)
		draw_set_transform(node_pos, deg_to_rad(9.718), node_scale)
		_node_style.bg_color = Color(AMBER_COLOR.r, AMBER_COLOR.g, AMBER_COLOR.b, 0.78 * pulse * node_reveal)
		draw_style_box(_node_style, Rect2(Vector2(-7.0, -8.0), Vector2(14.0, 16.0)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Subtle '+' cross marker to the right of the node
		var cross_alpha := (0.32 + 0.12 * sin(_elapsed * 2.4 + 1.0)) * node_reveal
		var cross_col := Color(CROSS_COLOR.r, CROSS_COLOR.g, CROSS_COLOR.b, cross_alpha)
		var cross_pos := CROSS_BASE_POS + Vector2(0.0, bob_y * 0.4)
		draw_line(cross_pos + Vector2(0.9, -6.9), cross_pos + Vector2(-0.9, 6.9), cross_col, 1.2, true)
		draw_line(cross_pos + Vector2(-7.0, 0.0), cross_pos + Vector2(7.0, 0.0), cross_col, 1.2, true)


func _get_total_path_length() -> float:
	var length := 0.0
	for i in range(PATH_POINTS.size() - 1):
		length += PATH_POINTS[i].distance_to(PATH_POINTS[i + 1])
	return length


func _draw_partial_dashed_path(max_dist: float) -> void:
	var remaining := max_dist
	for i in range(PATH_POINTS.size() - 1):
		if remaining <= 0.0:
			break
		var a := PATH_POINTS[i]
		var b := PATH_POINTS[i + 1]
		var seg_len := a.distance_to(b)
		if remaining >= seg_len:
			draw_dashed_line(a, b, TRACE_COLOR, 2.0, 6.0, true, true)
			remaining -= seg_len
		else:
			var end_pt := a.lerp(b, remaining / seg_len)
			draw_dashed_line(a, end_pt, TRACE_COLOR, 2.0, 6.0, true, true)
			remaining = 0.0


func _sample_path_at(target_dist: float) -> Vector2:
	var remaining := target_dist
	for i in range(PATH_POINTS.size() - 1):
		var a := PATH_POINTS[i]
		var b := PATH_POINTS[i + 1]
		var seg_len := a.distance_to(b)
		if remaining <= seg_len or i == PATH_POINTS.size() - 2:
			return a.lerp(b, clampf(remaining / maxf(seg_len, 0.001), 0.0, 1.0))
		remaining -= seg_len
	return PATH_POINTS[-1]
