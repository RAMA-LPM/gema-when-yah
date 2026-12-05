class_name LevelTransition
extends CanvasLayer
## Overlay transisi antar-level bergaya Main Menu GEMA (lantai grid perspektif,
## logo bergema ke bawah, animasi garis terbentuk dari acak, dan judul sektor).

const DEFAULT_TRANSITION_FONT := preload("res://assets/upheavtt.ttf")
const DESIGN_SIZE := Vector2(1600.0, 900.0)
const VOID_BLACK := Color(0.0352941, 0.0431373, 0.054902, 1.0)
const DEFAULT_ACCENT := Color(0.784314, 0.615686, 0.329412, 1.0)
const DEFAULT_TITLE_COLOR := Color("#F3F7FA")
const REVEAL_RING_TIME := 0.88
const KICKER_REST_Y := 524.0
const TITLE_REST_Y := 564.0

@onready var backdrop: ColorRect = $Backdrop
@onready var stage_root: Control = $StageRoot
@onready var bg_spotlight_glow: TextureRect = $StageRoot/BgSpotlightGlow
@onready var stage: Control = $StageRoot/Stage
@onready var bg_floor_grid: ColorRect = $StageRoot/Stage/BgFloorGrid
@onready var logo_gema: Control = $StageRoot/Stage/LogoGEMA
@onready var logo_echo_2: TextureRect = $StageRoot/Stage/LogoGEMA/LogoEcho2
@onready var logo_echo_1: TextureRect = $StageRoot/Stage/LogoGEMA/LogoEcho1
@onready var logo_main: TextureRect = $StageRoot/Stage/LogoGEMA/LogoMain
@onready var echo_trace_layer: EchoTraceLayer = $StageRoot/Stage/EchoTraceLayer
@onready var kicker_label: Label = $StageRoot/Stage/KickerLabel
@onready var sector_label: Label = $StageRoot/Stage/SectorLabel

var _active_tween: Tween
var _glitch_tween: Tween


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS

	if backdrop != null:
		backdrop.visible = false
		backdrop.color = Color(VOID_BLACK.r, VOID_BLACK.g, VOID_BLACK.b, 0.0)

	if stage_root != null:
		stage_root.visible = false
		stage_root.modulate.a = 0.0
		stage_root.process_mode = Node.PROCESS_MODE_DISABLED

	_setup_typography()
	if is_inside_tree() and get_viewport() != null:
		get_viewport().size_changed.connect(_update_stage_scale)
		_update_stage_scale()


func is_card_visible() -> bool:
	return stage_root != null and stage_root.visible


func fade_out(duration: float = 0.24) -> void:
	if backdrop == null or not is_inside_tree():
		return
	_kill_tweens()
	backdrop.visible = true
	backdrop.color = Color(VOID_BLACK.r, VOID_BLACK.g, VOID_BLACK.b, 0.0)

	_active_tween = _create_pause_tween()
	_active_tween.tween_property(backdrop, "color:a", 1.0, maxf(duration, 0.12)).set_ease(Tween.EASE_IN_OUT)
	await _active_tween.finished


func play_title_card(card_data: Dictionary, skip_checker: Callable = Callable()) -> void:
	if stage_root == null or not is_inside_tree():
		return

	var accent: Color = card_data.get("accent", DEFAULT_ACCENT)
	var hold_duration: float = float(card_data.get("hold", 1.15))

	if kicker_label != null:
		var kicker_text := String(card_data.get("kicker", ""))
		kicker_label.text = kicker_text
		kicker_label.visible = not kicker_text.is_empty()
		kicker_label.add_theme_color_override(&"font_color", accent)

	if sector_label != null:
		sector_label.text = String(card_data.get("title", ""))
		sector_label.add_theme_color_override(&"font_color", DEFAULT_TITLE_COLOR)

	_prepare_stage_visuals(accent)
	stage_root.process_mode = Node.PROCESS_MODE_ALWAYS
	stage_root.visible = true
	stage_root.modulate.a = 1.0
	_update_stage_scale()

	_animate_reveal()

	var total_wait := REVEAL_RING_TIME + hold_duration
	var elapsed := 0.0
	var ring_emitted := false
	while elapsed < total_wait and is_inside_tree():
		if not ring_emitted and elapsed >= REVEAL_RING_TIME:
			ring_emitted = true
			if echo_trace_layer != null:
				echo_trace_layer.spawn_echo_ring(1.0)
		if elapsed >= 0.35 and skip_checker.is_valid() and bool(skip_checker.call()):
			break
		await get_tree().process_frame
		elapsed += get_process_delta_time()

	if not is_inside_tree():
		return

	_kill_tweens()
	_active_tween = _create_pause_tween()
	_active_tween.tween_property(stage_root, "modulate:a", 0.0, 0.24).set_ease(Tween.EASE_IN)
	await _active_tween.finished

	_reset_stage_visuals()
	stage_root.visible = false
	stage_root.process_mode = Node.PROCESS_MODE_DISABLED


func fade_in(duration: float = 0.32) -> void:
	if backdrop == null or not is_inside_tree():
		return
	_kill_tweens()
	_active_tween = _create_pause_tween()
	_active_tween.tween_property(backdrop, "color:a", 0.0, maxf(duration, 0.12)).set_ease(Tween.EASE_IN_OUT)
	await _active_tween.finished
	if is_instance_valid(backdrop):
		backdrop.visible = false


func _prepare_stage_visuals(accent: Color) -> void:
	if bg_spotlight_glow != null:
		bg_spotlight_glow.modulate.a = 0.0
	if bg_floor_grid != null and bg_floor_grid.material is ShaderMaterial:
		var grid_mat := bg_floor_grid.material as ShaderMaterial
		grid_mat.set_shader_parameter(&"pulse_color", accent)
		grid_mat.set_shader_parameter(&"intro_alpha", 0.0)
	if logo_main != null:
		logo_main.modulate.a = 0.0
		if logo_main.material is ShaderMaterial:
			(logo_main.material as ShaderMaterial).set_shader_parameter(&"glitch_amount", 0.85)
	if logo_echo_1 != null:
		logo_echo_1.modulate.a = 0.0
		logo_echo_1.position.y = 26.0
	if logo_echo_2 != null:
		logo_echo_2.modulate.a = 0.0
		logo_echo_2.position.y = 68.0
	if echo_trace_layer != null:
		echo_trace_layer.trace_progress = 0.0
		echo_trace_layer.node_reveal = 0.0
		echo_trace_layer.assemble_glitch = 1.0
	if kicker_label != null:
		kicker_label.modulate.a = 0.0
		kicker_label.position.y = KICKER_REST_Y + 10.0
	if sector_label != null:
		sector_label.modulate.a = 0.0
		sector_label.position.y = TITLE_REST_Y + 12.0


func _animate_reveal() -> void:
	_kill_tweens()
	_active_tween = _create_pause_tween()
	_active_tween.set_parallel(true)

	if bg_spotlight_glow != null:
		_active_tween.tween_property(bg_spotlight_glow, "modulate:a", 1.0, 0.75).set_ease(Tween.EASE_OUT)
	if bg_floor_grid != null and bg_floor_grid.material is ShaderMaterial:
		var grid_mat := bg_floor_grid.material as ShaderMaterial
		_active_tween.tween_property(grid_mat, "shader_parameter/intro_alpha", 1.0, 0.78).set_ease(Tween.EASE_OUT)

	if logo_main != null:
		_active_tween.tween_property(logo_main, "modulate:a", 1.0, 0.45).set_delay(0.08).set_ease(Tween.EASE_OUT)
	if logo_echo_1 != null:
		_active_tween.tween_property(logo_echo_1, "modulate:a", 0.35, 0.55).set_delay(0.2).set_ease(Tween.EASE_OUT)
		_active_tween.tween_property(logo_echo_1, "position:y", 44.0, 0.6).set_delay(0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if logo_echo_2 != null:
		_active_tween.tween_property(logo_echo_2, "modulate:a", 0.14, 0.6).set_delay(0.3).set_ease(Tween.EASE_OUT)
		_active_tween.tween_property(logo_echo_2, "position:y", 96.0, 0.65).set_delay(0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	if echo_trace_layer != null:
		_active_tween.tween_property(echo_trace_layer, "trace_progress", 1.0, 0.76).set_delay(0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_active_tween.tween_property(echo_trace_layer, "assemble_glitch", 0.0, 0.68).set_delay(0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_active_tween.tween_property(echo_trace_layer, "node_reveal", 1.0, 0.36).set_delay(0.68).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if kicker_label != null and kicker_label.visible:
		_active_tween.tween_property(kicker_label, "modulate:a", 1.0, 0.42).set_delay(0.36).set_ease(Tween.EASE_OUT)
		_active_tween.tween_property(kicker_label, "position:y", KICKER_REST_Y, 0.42).set_delay(0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if sector_label != null:
		_active_tween.tween_property(sector_label, "modulate:a", 1.0, 0.48).set_delay(0.46).set_ease(Tween.EASE_OUT)
		_active_tween.tween_property(sector_label, "position:y", TITLE_REST_Y, 0.48).set_delay(0.46).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	if logo_main != null and logo_main.material is ShaderMaterial:
		var logo_mat := logo_main.material as ShaderMaterial
		_glitch_tween = _create_pause_tween()
		_glitch_tween.tween_property(logo_mat, "shader_parameter/glitch_amount", 0.3, 0.14).set_delay(0.12)
		_glitch_tween.tween_property(logo_mat, "shader_parameter/glitch_amount", 0.0, 0.16)


func _reset_stage_visuals() -> void:
	if logo_main != null and logo_main.material is ShaderMaterial:
		(logo_main.material as ShaderMaterial).set_shader_parameter(&"glitch_amount", 0.0)
	if logo_echo_1 != null:
		logo_echo_1.position.y = 44.0
		logo_echo_1.modulate.a = 0.35
	if logo_echo_2 != null:
		logo_echo_2.position.y = 96.0
		logo_echo_2.modulate.a = 0.14
	if echo_trace_layer != null:
		echo_trace_layer.assemble_glitch = 0.0
	if kicker_label != null:
		kicker_label.position.y = KICKER_REST_Y
	if sector_label != null:
		sector_label.position.y = TITLE_REST_Y


func _update_stage_scale() -> void:
	if stage == null or not is_inside_tree() or get_viewport() == null:
		return
	var vp_size := get_viewport().get_visible_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return
	var scale_factor := minf(vp_size.x / DESIGN_SIZE.x, vp_size.y / DESIGN_SIZE.y)
	stage.scale = Vector2(scale_factor, scale_factor)
	stage.position = (vp_size - DESIGN_SIZE * scale_factor) * 0.5


func _setup_typography() -> void:
	var base_font: Font = DEFAULT_TRANSITION_FONT if DEFAULT_TRANSITION_FONT != null else ThemeDB.fallback_font
	if base_font == null:
		return
	if kicker_label != null:
		var kicker_font := FontVariation.new()
		kicker_font.base_font = base_font
		kicker_font.spacing_glyph = 4
		kicker_label.add_theme_font_override(&"font", kicker_font)
		kicker_label.add_theme_font_size_override(&"font_size", 22)
	if sector_label != null:
		var sector_font := FontVariation.new()
		sector_font.base_font = base_font
		sector_font.spacing_glyph = 4
		sector_label.add_theme_font_override(&"font", sector_font)
		sector_label.add_theme_font_size_override(&"font_size", 42)


func _create_pause_tween() -> Tween:
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	return tw


func _kill_tweens() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	if _glitch_tween != null and _glitch_tween.is_valid():
		_glitch_tween.kill()
