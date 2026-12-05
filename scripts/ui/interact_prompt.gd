class_name InteractPrompt
extends CanvasLayer
## Badge petunjuk tombol interaksi [E] bergaya Main Menu GEMA (tanpa kotak,
## aura gelap radial lembut, garis trace mini + titik amber berpendar, dan E bergema)
## yang dirender 1:1 piksel layar agar selalu tajam di segala zoom kamera.

const PROMPT_FONT := preload("res://assets/upheavtt.ttf")
const SIGNAL_AMBER := Color(0.784314, 0.615686, 0.329412, 1.0)
const TRACE_ASH := Color(0.431373, 0.462745, 0.505882, 0.56)
const CROSS_BONE := Color(0.831373, 0.843137, 0.866667, 0.38)
const TEXT_ACTIVE := Color("#F3F7FA")
const ECHO_ASH := Color(0.431373, 0.462745, 0.505882, 0.34)

@onready var prompt_root: Control = $PromptRoot
@onready var anchor: Control = $PromptRoot/Anchor
@onready var glow_backdrop: TextureRect = $PromptRoot/Anchor/GlowBackdrop
@onready var menu_accent: Control = $PromptRoot/Anchor/MenuAccent
@onready var echo_key_label: Label = $PromptRoot/Anchor/EchoKeyLabel
@onready var key_label: Label = $PromptRoot/Anchor/KeyLabel

var _target: Node2D = null
var _world_offset: Vector2 = Vector2(0.0, -16.0)
var _is_visible: bool = false
var _elapsed: float = 0.0
var _reveal_progress: float = 1.0
var _reveal_offset_y: float = 0.0
var _fade_tween: Tween


func _ready() -> void:
	layer = 85
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply_main_menu_typography()

	if menu_accent != null:
		menu_accent.draw.connect(_draw_menu_accent)

	if prompt_root != null:
		prompt_root.visible = false
		prompt_root.modulate.a = 0.0
		prompt_root.process_mode = Node.PROCESS_MODE_DISABLED


func _process(delta: float) -> void:
	if not _is_visible:
		return
	if not is_instance_valid(_target) or not _target.is_inside_tree():
		hide_prompt()
		return

	_elapsed += delta
	_sync_screen_position()
	if menu_accent != null:
		menu_accent.queue_redraw()


func is_prompt_visible() -> bool:
	return _is_visible


func show_prompt(target: Node2D, world_offset: Vector2 = Vector2(0.0, -16.0), key_text: String = "E") -> void:
	if target == null or not is_instance_valid(target):
		return

	var target_changed := _target != target
	_target = target
	_world_offset = world_offset
	var clean_key := key_text if not key_text.is_empty() else "E"
	if key_label != null:
		key_label.text = clean_key
	if echo_key_label != null:
		echo_key_label.text = clean_key

	if prompt_root != null:
		prompt_root.process_mode = Node.PROCESS_MODE_ALWAYS
		prompt_root.visible = true

	var was_visible := _is_visible
	_is_visible = true
	_sync_screen_position()

	if not was_visible or target_changed:
		_elapsed = 0.0
		_kill_tween()
		_reveal_offset_y = 6.0
		_reveal_progress = 0.0
		if prompt_root != null:
			prompt_root.modulate.a = 0.0
		if is_inside_tree():
			_fade_tween = create_tween().set_parallel(true)
			_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			if prompt_root != null:
				_fade_tween.tween_property(prompt_root, "modulate:a", 1.0, 0.16).set_ease(Tween.EASE_OUT)
			_fade_tween.tween_property(self, "_reveal_offset_y", 0.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_fade_tween.tween_property(self, "_reveal_progress", 1.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			_reveal_offset_y = 0.0
			_reveal_progress = 1.0
			if prompt_root != null:
				prompt_root.modulate.a = 1.0


func hide_prompt(target: Node2D = null) -> void:
	if target != null and _target != null and _target != target:
		return

	_target = null
	_is_visible = false
	_kill_tween()

	if prompt_root != null:
		prompt_root.visible = false
		prompt_root.modulate.a = 0.0
		prompt_root.process_mode = Node.PROCESS_MODE_DISABLED


func _apply_main_menu_typography() -> void:
	var font_var := FontVariation.new()
	font_var.base_font = PROMPT_FONT if PROMPT_FONT != null else ThemeDB.fallback_font
	font_var.spacing_glyph = 1

	for lbl in [key_label, echo_key_label]:
		if lbl != null:
			lbl.add_theme_font_override(&"font", font_var)
			lbl.add_theme_font_size_override(&"font_size", 28)

	if key_label != null:
		key_label.add_theme_color_override(&"font_color", TEXT_ACTIVE)
	if echo_key_label != null:
		echo_key_label.add_theme_color_override(&"font_color", ECHO_ASH)


func _sync_screen_position() -> void:
	if prompt_root == null or anchor == null or not is_instance_valid(_target):
		return

	var vp := _target.get_viewport()
	var world_pt := _target.global_position + _world_offset
	var screen_pt := vp.get_canvas_transform() * world_pt if vp != null else world_pt
	if vp != null:
		var vp_rect := vp.get_visible_rect()
		screen_pt.x = clampf(screen_pt.x, 42.0, maxf(42.0, vp_rect.size.x - 42.0))
		screen_pt.y = clampf(screen_pt.y, 52.0, maxf(52.0, vp_rect.size.y - 16.0))

	var bob_y := sin(_elapsed * 3.0) * 1.5
	anchor.position = Vector2(0.0, roundf(_reveal_offset_y + bob_y))
	prompt_root.position = Vector2(roundf(screen_pt.x), roundf(screen_pt.y))


func _draw_menu_accent() -> void:
	if menu_accent == null:
		return
	var t := clampf(_reveal_progress, 0.0, 1.0)
	var trace_start := Vector2(4.0, 26.0)
	var trace_bend := Vector2(14.0, 26.0)
	var trace_end := Vector2(20.0, 20.0)

	if t > 0.05:
		var p1 := trace_start.lerp(trace_bend, clampf(t * 1.6, 0.0, 1.0))
		menu_accent.draw_dashed_line(trace_start, p1, TRACE_ASH, 1.4, 3.0, true, false)
	if t > 0.45:
		var p2 := trace_bend.lerp(trace_end, clampf((t - 0.45) / 0.55, 0.0, 1.0))
		menu_accent.draw_dashed_line(trace_bend, p2, TRACE_ASH, 1.4, 3.0, true, false)

	var orb_pos := Vector2(26.0, 20.0)
	var pulse := 0.86 + 0.14 * sin(_elapsed * 3.4)
	for step in range(4):
		var r := lerpf(13.0, 4.5, float(step) / 3.0) * pulse * t
		var a := lerpf(0.04, 0.22, float(step) / 3.0) * t
		menu_accent.draw_circle(orb_pos, r, Color(SIGNAL_AMBER.r, SIGNAL_AMBER.g, SIGNAL_AMBER.b, a))
	menu_accent.draw_circle(orb_pos, 3.5 * maxf(t, 0.2), SIGNAL_AMBER)

	var cross_pos := Vector2(65.0, 18.0)
	var cross_col := Color(CROSS_BONE.r, CROSS_BONE.g, CROSS_BONE.b, CROSS_BONE.a * t)
	menu_accent.draw_line(cross_pos + Vector2(0.0, -4.0), cross_pos + Vector2(0.0, 4.0), cross_col, 1.0, false)
	menu_accent.draw_line(cross_pos + Vector2(-4.0, 0.0), cross_pos + Vector2(4.0, 0.0), cross_col, 1.0, false)


func _kill_tween() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
