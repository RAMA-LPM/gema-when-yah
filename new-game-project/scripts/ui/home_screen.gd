class_name HomeScreen
extends Control
## Controller for the GEMA homescreen: responsive 1600x900 stage scaling, intro/idle animations, and menu navigation.

const DESIGN_SIZE := Vector2(1600.0, 900.0)
const MENU_REST_Y := 719.0
const COLOR_TEXT_ACTIVE := Color(0.95, 0.96, 0.98, 1.0)
const COLOR_TEXT_IDLE := Color(0.62, 0.65, 0.70, 0.85)
const FOCUS_OFFSET_X := 36.0

@export_file("*.tscn") var game_scene_path: String = "res://scenes/test_arena.tscn"
@export var menu_font: Font

@onready var stage: Control = $Stage
@onready var bg_spotlight_glow: TextureRect = $BgSpotlightGlow
@onready var bg_floor_grid: ColorRect = $Stage/BgFloorGrid
@onready var echo_trace_layer: EchoTraceLayer = $Stage/EchoTraceLayer
@onready var logo_gema: Control = $Stage/LogoGEMA
@onready var logo_main: TextureRect = $Stage/LogoGEMA/LogoMain
@onready var logo_echo_1: TextureRect = $Stage/LogoGEMA/LogoEcho1
@onready var logo_echo_2: TextureRect = $Stage/LogoGEMA/LogoEcho2
@onready var glitch_cuts: Array[ColorRect] = [
	$Stage/LogoGEMA/GlitchCut1,
	$Stage/LogoGEMA/GlitchCut2,
	$Stage/LogoGEMA/GlitchCut3,
	$Stage/LogoGEMA/GlitchCut4,
]
@onready var menu_ui: VBoxContainer = $Stage/MenuUI
@onready var btn_mulai: Button = $Stage/MenuUI/BtnMulai
@onready var btn_keluar: Button = $Stage/MenuUI/BtnKeluar
@onready var focus_indicator: Control = $Stage/MenuFocusIndicator
@onready var transition_overlay: ColorRect = $TransitionOverlay

var _buttons: Array[Button] = []
var _selected_index: int = 0
var _is_transitioning: bool = false
var _indicator_tween: Tween
var _glitch_base_x: Array[float] = []
var _glitch_timer: float = 2.6


func _ready() -> void:
	_buttons = [btn_mulai, btn_keluar]
	for cut in glitch_cuts:
		_glitch_base_x.append(cut.position.x)

	resized.connect(_update_stage_scale)
	_update_stage_scale()

	_setup_menu_typography()
	_setup_menu_signals()
	_prepare_intro_state()
	call_deferred("_snap_indicator_to", _selected_index, false)
	_play_intro_sequence()


func _process(delta: float) -> void:
	if _is_transitioning:
		return

	_glitch_timer -= delta
	if _glitch_timer <= 0.0:
		_glitch_timer = randf_range(3.2, 6.0)
		_play_subtle_glitch_pulse()


func _unhandled_input(event: InputEvent) -> void:
	if _is_transitioning:
		return

	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"move_up"):
		_select_index((_selected_index - 1 + _buttons.size()) % _buttons.size())
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"move_down"):
		_select_index((_selected_index + 1) % _buttons.size())
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_accept"):
		_activate_selected()
		get_viewport().set_input_as_handled()


func _update_stage_scale() -> void:
	if stage == null:
		return
	var scale_factor := minf(size.x / DESIGN_SIZE.x, size.y / DESIGN_SIZE.y)
	stage.scale = Vector2.ONE * scale_factor
	stage.position = (size - DESIGN_SIZE * scale_factor) * 0.5


func _setup_menu_typography() -> void:
	var font_var := FontVariation.new()
	font_var.base_font = menu_font if menu_font != null else ThemeDB.fallback_font
	font_var.spacing_glyph = 3
	for btn in _buttons:
		btn.add_theme_font_override("font", font_var)
		btn.add_theme_font_size_override("font_size", 24)


func _setup_menu_signals() -> void:
	for i in range(_buttons.size()):
		var btn := _buttons[i]
		btn.mouse_entered.connect(_select_index.bind(i))
		btn.focus_entered.connect(_select_index.bind(i))

	btn_mulai.pressed.connect(_on_mulai_pressed)
	btn_keluar.pressed.connect(_on_keluar_pressed)


func _prepare_intro_state() -> void:
	bg_spotlight_glow.modulate.a = 0.0
	_set_grid_intro_alpha(0.0)

	logo_main.modulate.a = 0.0
	logo_echo_1.modulate.a = 0.0
	logo_echo_2.modulate.a = 0.0
	logo_echo_1.position.y = 58.0
	logo_echo_2.position.y = 102.0

	echo_trace_layer.trace_progress = 0.0
	echo_trace_layer.node_reveal = 0.0

	menu_ui.modulate.a = 0.0
	menu_ui.position.y = 731.0
	focus_indicator.modulate.a = 0.0

	transition_overlay.color = Color(0.035, 0.043, 0.055, 1.0)
	transition_overlay.visible = true


func _play_intro_sequence() -> void:
	var intro := create_tween().set_parallel(true)

	# Fade screen in & bring up ambient glow + perspective grid
	intro.tween_property(transition_overlay, "color:a", 0.0, 0.55).set_ease(Tween.EASE_OUT)
	intro.tween_property(bg_spotlight_glow, "modulate:a", 1.0, 1.1).set_ease(Tween.EASE_OUT)
	intro.tween_method(_set_grid_intro_alpha, 0.0, 1.0, 1.1).set_ease(Tween.EASE_OUT)

	# Logo main title fades in, then echoes cascade downward
	intro.tween_property(logo_main, "modulate:a", 1.0, 0.65).set_delay(0.15).set_ease(Tween.EASE_OUT)
	intro.tween_property(logo_echo_1, "modulate:a", 0.35, 0.7).set_delay(0.32).set_ease(Tween.EASE_OUT)
	intro.tween_property(logo_echo_1, "position:y", 75.0, 0.75).set_delay(0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	intro.tween_property(logo_echo_2, "modulate:a", 0.12, 0.75).set_delay(0.46).set_ease(Tween.EASE_OUT)
	intro.tween_property(logo_echo_2, "position:y", 127.0, 0.8).set_delay(0.46).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	# Echo trace draws across the floor, then illuminates the amber cube
	intro.tween_property(echo_trace_layer, "trace_progress", 1.0, 1.05).set_delay(0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	intro.tween_property(echo_trace_layer, "node_reveal", 1.0, 0.45).set_delay(1.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# Menu items & focus indicator slide in softly
	intro.tween_property(menu_ui, "modulate:a", 1.0, 0.55).set_delay(0.75).set_ease(Tween.EASE_OUT)
	intro.tween_property(menu_ui, "position:y", 719.0, 0.55).set_delay(0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	intro.tween_property(focus_indicator, "modulate:a", 1.0, 0.45).set_delay(0.95).set_ease(Tween.EASE_OUT)

	intro.finished.connect(_on_intro_finished)


func _on_intro_finished() -> void:
	transition_overlay.visible = false
	echo_trace_layer.spawn_echo_ring(1.0)
	_snap_indicator_to(_selected_index, false)
	_start_idle_echo_loops()


func _start_idle_echo_loops() -> void:
	# Subtle breathing on the two echo reflections of GEMA
	var echo1_loop := create_tween().set_loops()
	echo1_loop.tween_property(logo_echo_1, "modulate:a", 0.22, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	echo1_loop.tween_property(logo_echo_1, "modulate:a", 0.38, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	var echo2_loop := create_tween().set_loops()
	echo2_loop.tween_property(logo_echo_2, "position:y", 131.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	echo2_loop.tween_property(logo_echo_2, "position:y", 125.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# Gentle spotlight breathing
	var glow_loop := create_tween().set_loops()
	glow_loop.tween_property(bg_spotlight_glow, "modulate:a", 0.82, 3.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	glow_loop.tween_property(bg_spotlight_glow, "modulate:a", 1.0, 3.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _play_subtle_glitch_pulse() -> void:
	var idx := randi() % glitch_cuts.size()
	var cut := glitch_cuts[idx]
	var base_x := _glitch_base_x[idx]
	var offset := randf_range(-4.0, 4.0)

	var t := create_tween()
	t.tween_property(cut, "position:x", base_x + offset, 0.04)
	t.tween_property(cut, "position:x", base_x - offset * 0.5, 0.04)
	t.tween_property(cut, "position:x", base_x, 0.05)


func _select_index(index: int) -> void:
	if _is_transitioning:
		return
	var changed := _selected_index != index
	_selected_index = index
	_update_button_visuals()
	_snap_indicator_to(index, changed)


func _update_button_visuals() -> void:
	for i in range(_buttons.size()):
		var is_active := (i == _selected_index)
		var col := COLOR_TEXT_ACTIVE if is_active else COLOR_TEXT_IDLE
		_buttons[i].add_theme_color_override("font_color", col)
		_buttons[i].add_theme_color_override("font_hover_color", col)
		_buttons[i].add_theme_color_override("font_focus_color", col)


func _snap_indicator_to(index: int, animate: bool) -> void:
	var target_btn := _buttons[index]
	var target_pos := Vector2(
		menu_ui.position.x + target_btn.position.x - FOCUS_OFFSET_X,
		MENU_REST_Y + target_btn.position.y + target_btn.size.y * 0.5 - focus_indicator.size.y * 0.5
	)

	if _indicator_tween and _indicator_tween.is_valid():
		_indicator_tween.kill()

	if not animate:
		focus_indicator.position = target_pos
		_update_button_visuals()
		return

	_indicator_tween = create_tween().set_parallel(true)
	_indicator_tween.tween_property(focus_indicator, "position", target_pos, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_indicator_tween.tween_property(focus_indicator, "scale", Vector2(1.22, 1.22), 0.09).set_ease(Tween.EASE_OUT)
	_indicator_tween.tween_property(focus_indicator, "scale", Vector2.ONE, 0.12).set_delay(0.09).set_ease(Tween.EASE_OUT)


func _activate_selected() -> void:
	if _selected_index == 0:
		_on_mulai_pressed()
	else:
		_on_keluar_pressed()


func _on_mulai_pressed() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	echo_trace_layer.trigger_burst()

	transition_overlay.visible = true
	transition_overlay.color = Color(0.035, 0.043, 0.055, 0.0)
	var fade := create_tween()
	fade.tween_property(transition_overlay, "color:a", 1.0, 0.45).set_delay(0.1).set_ease(Tween.EASE_IN_OUT)
	fade.finished.connect(func() -> void:
		get_tree().change_scene_to_file(game_scene_path)
	)


func _on_keluar_pressed() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true

	transition_overlay.visible = true
	transition_overlay.color = Color(0.035, 0.043, 0.055, 0.0)
	var fade := create_tween()
	fade.tween_property(transition_overlay, "color:a", 1.0, 0.3).set_ease(Tween.EASE_IN_OUT)
	fade.finished.connect(func() -> void:
		get_tree().quit()
	)


func _set_grid_intro_alpha(value: float) -> void:
	var mat := bg_floor_grid.material as ShaderMaterial
	if mat:
		mat.set_shader_parameter("intro_alpha", value)
