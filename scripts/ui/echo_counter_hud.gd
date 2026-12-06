class_name EchoCounterHud
extends CanvasLayer
## Above-player Echo capacity badge matching HomeScreen & InteractPrompt styling:
## radial Void Black GlowBackdrop, stepped Echo Ash dashed trace, traveling amber spark,
## 5-layer glowing Signal Amber circular orbs for available slots, dimmed Echo Ash for spent slots, and '+'.

const TRACE_ASH := Color(0.431373, 0.462745, 0.505882, 0.62)
const DIM_ASH := Color(0.431373, 0.462745, 0.505882, 0.44)
const SIGNAL_AMBER := Color(0.784314, 0.615686, 0.329412, 1.0)
const COOLDOWN_WARN := Color(0.95, 0.36, 0.25, 1.0)
const CROSS_BONE := Color(0.831373, 0.843137, 0.866667, 0.42)

const SLOT_SPACING: float = 20.0
const PULSE_DURATION: float = 0.65

@export var body: Node2D
@export var echo_recorder: EchoRecorderComponent
@export var world_offset: Vector2 = Vector2(0.0, -11.5)
@export var initial_hold_duration: float = 2.6
@export var change_hold_duration: float = 2.2
@export var fade_in_duration: float = 0.16
@export var fade_out_duration: float = 0.45

@onready var hud_root: Control = $HudRoot
@onready var glow_backdrop: TextureRect = $HudRoot/GlowBackdrop
@onready var trace_canvas: Control = $HudRoot/TraceCanvas

var _active_count: int = 0
var _max_count: int = 1
var _is_visible: bool = false
var _alpha: float = 0.0
var _hold_timer: float = 0.0
var _fade_out_timer: float = 0.0
var _elapsed: float = 0.0
var _signal_t: float = 0.0
var _pulse_age: float = -1.0
var _pulse_slot: int = 0
var _cooldown_flash: float = 0.0


func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	_resolve_references()

	if trace_canvas != null and not trace_canvas.draw.is_connected(_draw_trace_counter):
		trace_canvas.draw.connect(_draw_trace_counter)

	if echo_recorder != null:
		_max_count = maxi(1, echo_recorder.max_echoes)
		_active_count = echo_recorder.get_active_echo_count()
		if not echo_recorder.echo_count_changed.is_connected(_on_echo_count_changed):
			echo_recorder.echo_count_changed.connect(_on_echo_count_changed)
		if not echo_recorder.respawned.is_connected(_on_recorder_respawned):
			echo_recorder.respawned.connect(_on_recorder_respawned)
		if not echo_recorder.sacrifice_blocked_by_cooldown.is_connected(_on_sacrifice_blocked):
			echo_recorder.sacrifice_blocked_by_cooldown.connect(_on_sacrifice_blocked)

	reveal(initial_hold_duration)


func _process(delta: float) -> void:
	if not _is_visible:
		return

	_elapsed += delta
	_signal_t = fposmod(_signal_t + delta * 0.62, 1.45)
	if _pulse_age >= 0.0:
		_pulse_age += delta
		if _pulse_age >= PULSE_DURATION:
			_pulse_age = -1.0
	if _cooldown_flash > 0.0:
		_cooldown_flash = maxf(0.0, _cooldown_flash - delta * 1.4)

	_sync_screen_position()

	if _can_tick_auto_hide():
		if _hold_timer > 0.0:
			_hold_timer = maxf(0.0, _hold_timer - delta)
			_alpha = move_toward(_alpha, 1.0, delta / maxf(fade_in_duration, 0.01))
		else:
			_fade_out_timer = maxf(0.0, _fade_out_timer - delta)
			_alpha = _fade_out_timer / maxf(fade_out_duration, 0.001)
			if _fade_out_timer <= 0.0:
				_is_visible = false
				if hud_root != null:
					hud_root.visible = false
					hud_root.modulate.a = 0.0
				return

	if hud_root != null:
		hud_root.visible = true
		hud_root.modulate.a = _alpha
	if trace_canvas != null:
		trace_canvas.queue_redraw()


func is_counter_visible() -> bool:
	return _is_visible


func get_active_count() -> int:
	return _active_count


func get_max_count() -> int:
	return _max_count


func get_available_count() -> int:
	return maxi(0, _max_count - _active_count)


func reveal(hold_duration: float = -1.0) -> void:
	var target_hold := hold_duration if hold_duration >= 0.0 else change_hold_duration
	_is_visible = true
	_hold_timer = target_hold
	_fade_out_timer = fade_out_duration
	_alpha = maxf(_alpha, 0.85)
	_sync_screen_position()
	if hud_root != null:
		hud_root.visible = true
		hud_root.modulate.a = _alpha
	if trace_canvas != null:
		trace_canvas.queue_redraw()


func hide_immediately() -> void:
	_is_visible = false
	_alpha = 0.0
	_hold_timer = 0.0
	_fade_out_timer = 0.0
	_pulse_age = -1.0
	_cooldown_flash = 0.0
	if hud_root != null:
		hud_root.visible = false
		hud_root.modulate.a = 0.0


func _resolve_references() -> void:
	if body == null and get_parent() is Node2D:
		body = get_parent() as Node2D
	if echo_recorder == null and get_parent() != null:
		for child in get_parent().get_children():
			if child is EchoRecorderComponent:
				echo_recorder = child as EchoRecorderComponent
				break


func _can_tick_auto_hide() -> bool:
	var tree := get_tree()
	if tree != null and tree.paused:
		return false
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and bool(gm.get(&"_is_transitioning")):
		return false
	return true


func _on_echo_count_changed(active_count: int, max_count: int) -> void:
	var prev_active := _active_count
	var prev_max := _max_count
	_active_count = maxi(0, active_count)
	_max_count = maxi(1, max_count)

	if _active_count > prev_active:
		_pulse_slot = clampi(get_available_count(), 0, _max_count - 1)
		_pulse_age = 0.0
	elif _active_count != prev_active or _max_count != prev_max:
		_pulse_slot = clampi(maxi(0, get_available_count() - 1), 0, _max_count - 1)
		_pulse_age = 0.0

	if _active_count != prev_active or _max_count != prev_max:
		reveal(change_hold_duration)
	else:
		reveal(_hold_timer if _is_visible else initial_hold_duration)


func _on_recorder_respawned(_spawn_position: Vector2) -> void:
	if echo_recorder != null:
		_active_count = echo_recorder.get_active_echo_count()
		_max_count = maxi(1, echo_recorder.max_echoes)
	_pulse_slot = clampi(get_available_count(), 0, _max_count - 1)
	_pulse_age = 0.0
	reveal(change_hold_duration)


func _on_sacrifice_blocked(_remaining: float) -> void:
	_cooldown_flash = 1.0
	_pulse_slot = 0
	_pulse_age = 0.0
	reveal(1.4)


func _sync_screen_position() -> void:
	if hud_root == null or not is_instance_valid(body) or not body.is_inside_tree():
		return
	var vp := body.get_viewport()
	var world_pt := body.global_position + world_offset
	var screen_pt := vp.get_canvas_transform() * world_pt if vp != null else world_pt
	if vp != null:
		var vp_rect := vp.get_visible_rect()
		screen_pt.x = clampf(screen_pt.x, 48.0, maxf(48.0, vp_rect.size.x - 48.0))
		screen_pt.y = clampf(screen_pt.y, 20.0, maxf(20.0, vp_rect.size.y - 24.0))
	var shake_x := sin(_elapsed * 42.0) * 2.5 * _cooldown_flash if _cooldown_flash > 0.0 else 0.0
	hud_root.position = Vector2(roundf(screen_pt.x + shake_x), roundf(screen_pt.y))


func _draw_trace_counter() -> void:
	if trace_canvas == null:
		return

	var count := maxi(1, _max_count)
	var available := get_available_count()
	var cx := trace_canvas.size.x * 0.5
	var cy := trace_canvas.size.y * 0.5
	var total_span := float(count - 1) * SLOT_SPACING
	var start_x := cx - total_span * 0.5
	var last_x := cx + total_span * 0.5

	var trace_col := TRACE_ASH.lerp(COOLDOWN_WARN, _cooldown_flash * 0.65)
	var amber_col := SIGNAL_AMBER.lerp(COOLDOWN_WARN, _cooldown_flash * 0.75)
	var pulse := 0.88 + 0.12 * sin(_elapsed * 3.4)

	# Stepped diagonal dashed trace identical to InteractPrompt & HomeScreen EchoTraceLayer
	var lead_pts: Array[Vector2] = [
		Vector2(start_x - 22.0, cy + 5.0),
		Vector2(start_x - 13.0, cy + 5.0),
		Vector2(start_x - 8.0, cy),
		Vector2(start_x - 6.0, cy),
	]
	for p_i in range(lead_pts.size() - 1):
		trace_canvas.draw_dashed_line(lead_pts[p_i], lead_pts[p_i + 1], trace_col, 1.4, 3.0, true, false)

	# Horizontal dashed connectors between adjacent circular slots
	for i in range(count - 1):
		var x0 := start_x + float(i) * SLOT_SPACING + 6.0
		var x1 := start_x + float(i + 1) * SLOT_SPACING - 6.0
		if x1 > x0:
			trace_canvas.draw_dashed_line(Vector2(x0, cy), Vector2(x1, cy), trace_col, 1.4, 3.0, true, false)

	# Right dash cap & upright Cross Bone '+' matching InteractPrompt
	trace_canvas.draw_dashed_line(Vector2(last_x + 6.0, cy), Vector2(last_x + 11.5, cy), trace_col, 1.4, 3.0, true, false)
	var cross_pos := Vector2(last_x + 17.5, cy)
	var cross_col := Color(CROSS_BONE.r, CROSS_BONE.g, CROSS_BONE.b, CROSS_BONE.a)
	trace_canvas.draw_line(cross_pos + Vector2(0.0, -3.5), cross_pos + Vector2(0.0, 3.5), cross_col, 1.0, false)
	trace_canvas.draw_line(cross_pos + Vector2(-3.5, 0.0), cross_pos + Vector2(3.5, 0.0), cross_col, 1.0, false)

	# Traveling Signal Amber packet along the dashed trace
	if _signal_t <= 1.0:
		var spine := [lead_pts[0], lead_pts[1], lead_pts[2], Vector2(last_x, cy)]
		var sig_pos := _sample_polyline(spine, _signal_t)
		trace_canvas.draw_circle(sig_pos, 3.6, Color(amber_col.r, amber_col.g, amber_col.b, 0.24))
		trace_canvas.draw_circle(sig_pos, 1.6, amber_col)

	for i in range(count):
		var orb_pos := Vector2(start_x + float(i) * SLOT_SPACING, cy)
		if i < available:
			# Available slot: 5-layer radial Signal Amber bloom + bright orb matching MenuFocusIndicator & InteractPrompt
			for step in range(5):
				var r := lerpf(13.5, 5.0, float(step) / 4.0) * pulse
				var a := lerpf(0.03, 0.20, float(step) / 4.0)
				trace_canvas.draw_circle(orb_pos, r, Color(amber_col.r, amber_col.g, amber_col.b, a))
			trace_canvas.draw_circle(orb_pos, 4.2, Color(amber_col.r, amber_col.g, amber_col.b, 0.96))
		else:
			# Spent/occupied slot: dimmed Echo Ash matching inactive Main Menu items
			trace_canvas.draw_circle(orb_pos, 3.0, DIM_ASH)
			trace_canvas.draw_arc(orb_pos, 4.0, 0.0, TAU, 24, Color(TRACE_ASH.r, TRACE_ASH.g, TRACE_ASH.b, 0.55), 1.1, true)

		if _pulse_age >= 0.0 and i == _pulse_slot:
			var t := clampf(_pulse_age / PULSE_DURATION, 0.0, 1.0)
			var ease_t := 1.0 - pow(1.0 - t, 3.0)
			var ring_col := COOLDOWN_WARN if _cooldown_flash > 0.2 else amber_col
			trace_canvas.draw_arc(orb_pos, lerpf(5.0, 15.0, ease_t), 0.0, TAU, 28, Color(ring_col.r, ring_col.g, ring_col.b, (1.0 - t) * 0.72), 1.3, true)


func _sample_polyline(pts: Array, t: float) -> Vector2:
	var total := 0.0
	for i in range(pts.size() - 1):
		total += (pts[i] as Vector2).distance_to(pts[i + 1] as Vector2)
	if total <= 0.001:
		return pts[0] as Vector2
	var dist := clampf(t, 0.0, 1.0) * total
	for i in range(pts.size() - 1):
		var a := pts[i] as Vector2
		var b := pts[i + 1] as Vector2
		var seg := a.distance_to(b)
		if dist <= seg or i == pts.size() - 2:
			return a.lerp(b, clampf(dist / maxf(seg, 0.001), 0.0, 1.0))
		dist -= seg
	return pts[-1] as Vector2
