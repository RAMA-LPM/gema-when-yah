class_name SprintStaminaHud
extends CanvasLayer
## Above-player sprint stamina indicator styled after GEMA's Main Menu & EchoCounterHud:
## boxless radial Void Black halo, stepped Echo Ash dashed trace, echo shadow line,
## glowing Signal Amber / Bone White trace core, 5-layer tip orb, and Cross Bone '+'.

const TRACE_ASH := Color(0.431373, 0.462745, 0.505882, 0.60)
const ECHO_SHADOW := Color(0.431373, 0.462745, 0.505882, 0.24)
const SIGNAL_AMBER := Color(0.784314, 0.615686, 0.329412, 1.0)
const BONE_WHITE := Color(0.952941, 0.968627, 0.980392, 1.0)
const COOLDOWN_WARN := Color(0.95, 0.36, 0.25, 1.0)
const CROSS_BONE := Color(0.831373, 0.843137, 0.866667, 0.42)

const COLOR_READY := SIGNAL_AMBER
const COLOR_SPRINTING := BONE_WHITE
const COLOR_RECOVERING := Color(0.784314, 0.615686, 0.329412, 0.70)
const COLOR_COOLDOWN := COOLDOWN_WARN

const BAR_HALF_WIDTH: float = 20.0
const RING_DURATION: float = 0.55

@export var body: Node2D
@export var input_controller: PlayerInputController
@export var fill_bar: ColorRect
@export var world_offset: Vector2 = Vector2(0.0, -9.2)
@export var initial_hold_duration: float = 2.2
@export var ready_hold_duration: float = 0.95
@export var fade_in_duration: float = 0.12
@export var fade_out_duration: float = 0.35

@onready var hud_root: Control = $HudRoot
@onready var trace_canvas: Control = $HudRoot/TraceCanvas

var _is_on_cooldown: bool = false
var _is_sprinting: bool = false
var _ratio: float = 1.0
var _is_visible: bool = false
var _alpha: float = 0.0
var _hold_timer: float = 0.0
var _fade_out_timer: float = 0.0
var _elapsed: float = 0.0
var _signal_t: float = 0.0
var _ring_age: float = -1.0
var _cooldown_flash: float = 0.0


func _ready() -> void:
	layer = 75
	process_mode = Node.PROCESS_MODE_ALWAYS
	_resolve_references()

	if trace_canvas != null and not trace_canvas.draw.is_connected(_draw_stamina_trace):
		trace_canvas.draw.connect(_draw_stamina_trace)

	if input_controller != null:
		if not input_controller.stamina_changed.is_connected(_on_stamina_changed):
			input_controller.stamina_changed.connect(_on_stamina_changed)
		_apply_state(
			input_controller.get_stamina_ratio(),
			input_controller.is_sprinting(),
			input_controller.is_on_cooldown()
		)
	else:
		_apply_state(1.0, false, false)

	reveal(initial_hold_duration)


func _process(delta: float) -> void:
	if hud_root == null:
		return

	if is_instance_valid(body) and not body.visible:
		hud_root.visible = false
		return

	_elapsed += delta
	_signal_t = fposmod(_signal_t + delta * 0.72, 1.6)
	if _ring_age >= 0.0:
		_ring_age += delta
		if _ring_age >= RING_DURATION:
			_ring_age = -1.0
	if _cooldown_flash > 0.0:
		_cooldown_flash = maxf(0.0, _cooldown_flash - delta * 1.6)

	var active_usage := _is_sprinting or _is_on_cooldown or _ratio < 0.999
	if active_usage:
		_is_visible = true
		_hold_timer = ready_hold_duration
		_fade_out_timer = fade_out_duration
		_alpha = move_toward(_alpha, 1.0, delta / maxf(fade_in_duration, 0.01))
	elif _is_visible and _can_tick_auto_hide():
		if _hold_timer > 0.0:
			_hold_timer = maxf(0.0, _hold_timer - delta)
			_alpha = move_toward(_alpha, 1.0, delta / maxf(fade_in_duration, 0.01))
		else:
			_fade_out_timer = maxf(0.0, _fade_out_timer - delta)
			_alpha = _fade_out_timer / maxf(fade_out_duration, 0.001)
			if _fade_out_timer <= 0.0:
				_is_visible = false
				hud_root.visible = false
				hud_root.modulate.a = 0.0
				return

	if not _is_visible:
		hud_root.visible = false
		return

	_sync_screen_position()
	hud_root.visible = true
	hud_root.modulate.a = _alpha
	if trace_canvas != null:
		trace_canvas.queue_redraw()


func is_stamina_visible() -> bool:
	return _is_visible


func reveal(hold_duration: float = -1.0) -> void:
	var target_hold := hold_duration if hold_duration >= 0.0 else ready_hold_duration
	_is_visible = true
	_hold_timer = target_hold
	_fade_out_timer = fade_out_duration
	_alpha = maxf(_alpha, 0.9)
	_sync_screen_position()
	if hud_root != null:
		var body_hidden := is_instance_valid(body) and not body.visible
		hud_root.visible = not body_hidden
		hud_root.modulate.a = _alpha
	if trace_canvas != null:
		trace_canvas.queue_redraw()


func _resolve_references() -> void:
	if body == null and get_parent() is Node2D:
		body = get_parent() as Node2D
	if input_controller == null and get_parent() != null:
		for child in get_parent().get_children():
			if child is PlayerInputController:
				input_controller = child as PlayerInputController
				return


func _can_tick_auto_hide() -> bool:
	var tree := get_tree()
	if tree != null and tree.paused:
		return false
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and bool(gm.get(&"_is_transitioning")):
		return false
	return true


func _sync_screen_position() -> void:
	if hud_root == null or not is_instance_valid(body) or not body.is_inside_tree():
		return
	var vp := body.get_viewport()
	var world_pt := body.global_position + world_offset
	var screen_pt := vp.get_canvas_transform() * world_pt if vp != null else world_pt
	if vp != null:
		var vp_rect := vp.get_visible_rect()
		screen_pt.x = clampf(screen_pt.x, 38.0, maxf(38.0, vp_rect.size.x - 38.0))
		screen_pt.y = clampf(screen_pt.y, 16.0, maxf(16.0, vp_rect.size.y - 16.0))
	var shake_x := sin(_elapsed * 42.0) * 1.8 * _cooldown_flash if _cooldown_flash > 0.0 else 0.0
	hud_root.position = Vector2(roundf(screen_pt.x + shake_x), roundf(screen_pt.y))


func _on_stamina_changed(
	stamina_ratio: float,
	sprinting: bool,
	on_cooldown: bool,
	_cooldown_remaining: float
) -> void:
	_apply_state(stamina_ratio, sprinting, on_cooldown)


func _apply_state(stamina_ratio: float, sprinting: bool, on_cooldown: bool) -> void:
	var prev_ratio := _ratio
	var prev_cooldown := _is_on_cooldown
	_ratio = clampf(stamina_ratio, 0.0, 1.0)
	_is_sprinting = sprinting
	_is_on_cooldown = on_cooldown

	if _is_on_cooldown and not prev_cooldown:
		_cooldown_flash = 1.0
	elif not _is_on_cooldown and _ratio >= 0.999 and (prev_ratio < 0.999 or prev_cooldown):
		_ring_age = 0.0

	var state_col := _resolve_state_color()
	if fill_bar != null:
		fill_bar.anchor_right = _ratio
		fill_bar.color = state_col

	if _is_sprinting or _is_on_cooldown or _ratio < 0.999:
		reveal(ready_hold_duration)
	elif trace_canvas != null:
		trace_canvas.queue_redraw()


func _resolve_state_color() -> Color:
	if _is_on_cooldown:
		return COLOR_COOLDOWN
	if _is_sprinting:
		return COLOR_SPRINTING
	if _ratio < 0.999:
		return COLOR_RECOVERING
	return COLOR_READY


func _draw_stamina_trace() -> void:
	if trace_canvas == null:
		return

	var cx := trace_canvas.size.x * 0.5
	var cy := trace_canvas.size.y * 0.5
	var start_x := cx - BAR_HALF_WIDTH
	var end_x := cx + BAR_HALF_WIDTH
	var tip_x := lerpf(start_x, end_x, _ratio)

	var trace_col := TRACE_ASH.lerp(COOLDOWN_WARN, _cooldown_flash * 0.55)
	var core_col := _resolve_state_color()
	var bloom_col := COOLDOWN_WARN if _is_on_cooldown else SIGNAL_AMBER
	var pulse := 0.88 + 0.12 * sin(_elapsed * 3.6)
	if _is_on_cooldown:
		pulse *= 0.72 + 0.28 * absf(sin(_elapsed * 9.0))

	# Stepped diagonal dashed lead-in matching HomeScreen EchoTraceLayer & EchoCounterHud
	var lead_pts: Array[Vector2] = [
		Vector2(start_x - 16.0, cy + 4.5),
		Vector2(start_x - 9.0, cy + 4.5),
		Vector2(start_x - 4.5, cy),
		Vector2(start_x, cy),
	]
	for p_i in range(lead_pts.size() - 1):
		trace_canvas.draw_dashed_line(lead_pts[p_i], lead_pts[p_i + 1], trace_col, 1.3, 2.8, true, false)

	# Full dashed circuit track + right cap + upright Cross Bone '+'
	trace_canvas.draw_dashed_line(
		Vector2(start_x, cy),
		Vector2(end_x, cy),
		Color(trace_col.r, trace_col.g, trace_col.b, 0.45),
		1.4,
		3.0,
		true,
		false
	)
	trace_canvas.draw_dashed_line(Vector2(end_x + 3.5, cy), Vector2(end_x + 8.5, cy), trace_col, 1.3, 2.8, true, false)
	var cross_pos := Vector2(end_x + 13.5, cy)
	trace_canvas.draw_line(cross_pos + Vector2(0.0, -3.0), cross_pos + Vector2(0.0, 3.0), CROSS_BONE, 1.0, false)
	trace_canvas.draw_line(cross_pos + Vector2(-3.0, 0.0), cross_pos + Vector2(3.0, 0.0), CROSS_BONE, 1.0, false)

	# Traveling signal packet along lead-in into the active trace
	if _signal_t <= 1.0 and not _is_on_cooldown:
		var sig_pos := _sample_polyline(lead_pts, _signal_t)
		trace_canvas.draw_circle(sig_pos, 3.0, Color(SIGNAL_AMBER.r, SIGNAL_AMBER.g, SIGNAL_AMBER.b, 0.22))
		trace_canvas.draw_circle(sig_pos, 1.3, SIGNAL_AMBER)

	# Active stamina trace: echo reflection underneath + layered Main Menu glow + crisp core
	if tip_x > start_x + 0.5:
		var from_pt := Vector2(start_x, cy)
		var to_pt := Vector2(tip_x, cy)
		trace_canvas.draw_line(
			from_pt + Vector2(0.0, 2.2),
			to_pt + Vector2(0.0, 2.2),
			Color(ECHO_SHADOW.r, ECHO_SHADOW.g, ECHO_SHADOW.b, ECHO_SHADOW.a),
			1.2,
			true
		)
		trace_canvas.draw_line(from_pt, to_pt, Color(bloom_col.r, bloom_col.g, bloom_col.b, 0.11 * pulse), 6.0, true)
		trace_canvas.draw_line(from_pt, to_pt, Color(bloom_col.r, bloom_col.g, bloom_col.b, 0.26 * pulse), 3.4, true)
		trace_canvas.draw_line(from_pt, to_pt, core_col, 1.8, true)

	# 5-layer glowing tip orb matching MenuFocusIndicator & EchoCounterHud
	var tip_pos := Vector2(tip_x, cy)
	for step in range(5):
		var r := lerpf(9.0, 3.2, float(step) / 4.0) * pulse
		var a := lerpf(0.03, 0.20, float(step) / 4.0)
		trace_canvas.draw_circle(tip_pos, r, Color(bloom_col.r, bloom_col.g, bloom_col.b, a))
	trace_canvas.draw_circle(tip_pos, 2.6, Color(core_col.r, core_col.g, core_col.b, 0.96))

	# Expanding echo ring on full stamina recharge
	if _ring_age >= 0.0:
		var t := clampf(_ring_age / RING_DURATION, 0.0, 1.0)
		var ease_t := 1.0 - pow(1.0 - t, 3.0)
		trace_canvas.draw_arc(
			tip_pos,
			lerpf(3.5, 12.5, ease_t),
			0.0,
			TAU,
			24,
			Color(SIGNAL_AMBER.r, SIGNAL_AMBER.g, SIGNAL_AMBER.b, (1.0 - t) * 0.72),
			1.2,
			true
		)


func _sample_polyline(pts: Array[Vector2], t: float) -> Vector2:
	var total := 0.0
	for i in range(pts.size() - 1):
		total += pts[i].distance_to(pts[i + 1])
	if total <= 0.001:
		return pts[0]
	var dist := clampf(t, 0.0, 1.0) * total
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var seg := a.distance_to(b)
		if dist <= seg or i == pts.size() - 2:
			return a.lerp(b, clampf(dist / maxf(seg, 0.001), 0.0, 1.0))
		dist -= seg
	return pts[-1]
