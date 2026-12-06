class_name CreditsScreen
extends Control
## Layar Credits bergaya Main Menu GEMA (lantai grid perspektif, logo bergema,
## trace sinyal animasi, kredit tim & aset bergulir lembut, serta tombol MenuFocusIndicator).
## Tahan Spasi/Enter/S/Panah Bawah untuk mempercepat scroll, atau tekan Esc / klik tombol untuk kembali ke menu.

const DESIGN_SIZE := Vector2(1600.0, 900.0)
const COLOR_TEXT_ACTIVE := Color(0.95, 0.96, 0.98, 1.0)
const COLOR_TEXT_REST := Color(0.84, 0.87, 0.91, 0.94)
const FOCUS_OFFSET_X := 36.0
const TRACE_ASH := Color(0.431373, 0.462745, 0.505882, 0.52)
const AMBER_ACCENT := Color(0.784, 0.616, 0.329, 1.0)
const CYAN_ACCENT := Color(0.32, 0.92, 0.82, 1.0)

const DEFAULT_MENU_FONT := preload("res://assets/upheavtt.ttf")
const DEFAULT_HOVER_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/07_UI_Menus_Clicks/ui_click_hover_01.wav")
const DEFAULT_CONFIRM_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/07_UI_Menus_Clicks/ui_click_select_01.wav")
const HOME_SCENE_PATH := "res://scenes/ui/home_screen.tscn"

@export_range(16.0, 140.0, 2.0) var scroll_speed: float = 46.0
@export_range(1.5, 6.0, 0.25) var fast_scroll_multiplier: float = 3.2
@export_range(0.5, 6.0, 0.25) var end_hold_duration: float = 2.2
@export var menu_font: Font = DEFAULT_MENU_FONT
@export var glitch_interval_min: float = 2.2
@export var glitch_interval_max: float = 4.5

@export_group("Audio")
@export var ui_hover_sfx: AudioStream = DEFAULT_HOVER_SFX
@export var confirm_sfx: AudioStream = DEFAULT_CONFIRM_SFX
@export var logo_glitch_sfx: AudioStream
@export_range(-40.0, 6.0, 0.5) var logo_glitch_volume_db: float = -14.0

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
@onready var scroll_viewport: Control = $Stage/ScrollViewport
@onready var scroll_content: VBoxContainer = $Stage/ScrollViewport/ScrollContent
@onready var team_header: Label = $Stage/ScrollViewport/ScrollContent/TeamHeader
@onready var team_divider: Control = $Stage/ScrollViewport/ScrollContent/TeamDivider
@onready var member_labels: Array[Label] = [
	$Stage/ScrollViewport/ScrollContent/Member1,
	$Stage/ScrollViewport/ScrollContent/Member2,
	$Stage/ScrollViewport/ScrollContent/Member3,
	$Stage/ScrollViewport/ScrollContent/Member4,
	$Stage/ScrollViewport/ScrollContent/Member5,
]
@onready var assets_header: Label = $Stage/ScrollViewport/ScrollContent/AssetsHeader
@onready var assets_divider: Control = $Stage/ScrollViewport/ScrollContent/AssetsDivider
@onready var closing_title: Label = $Stage/ScrollViewport/ScrollContent/ClosingTitle
@onready var menu_ui: VBoxContainer = $Stage/MenuUI
@onready var btn_menu: Button = $Stage/MenuUI/BtnMenu
@onready var focus_indicator: Control = $Stage/MenuFocusIndicator
@onready var hint_label: Label = $Stage/HintLabel
@onready var transition_overlay: ColorRect = $TransitionOverlay

var _is_transitioning: bool = false
var _finished_scrolling: bool = false
var _end_hold_timer: float = 0.0
var _scroll_y: float = 0.0
var _initialized: bool = false
var _menu_rest_y: float = 774.0
var _hint_rest_y: float = 834.0
var _glitch_base_x: Array[float] = []
var _glitch_timer: float = 1.4
var _intro_tween: Tween
var _indicator_tween: Tween
var _glitch_tween: Tween
var _idle_tweens: Array[Tween] = []


func _ready() -> void:
	_menu_rest_y = menu_ui.position.y
	_hint_rest_y = hint_label.position.y

	for cut in glitch_cuts:
		_glitch_base_x.append(cut.position.x)

	if team_divider != null and not team_divider.draw.is_connected(_draw_trace_divider):
		team_divider.draw.connect(_draw_trace_divider.bind(team_divider, AMBER_ACCENT))
	if assets_divider != null and not assets_divider.draw.is_connected(_draw_trace_divider):
		assets_divider.draw.connect(_draw_trace_divider.bind(assets_divider, CYAN_ACCENT))

	resized.connect(_on_resized)
	_update_stage_scale()

	_setup_typography()
	btn_menu.pressed.connect(_return_to_menu)
	btn_menu.mouse_entered.connect(_on_menu_hovered)
	btn_menu.mouse_exited.connect(_on_menu_unhovered)

	_prepare_intro_state()
	call_deferred(&"_init_scroll_and_indicator")
	_play_intro_sequence()


func _exit_tree() -> void:
	_kill_tweens()


func _on_resized() -> void:
	_update_stage_scale()
	_recenter_content_x()


func _init_scroll_and_indicator() -> void:
	if scroll_viewport == null or scroll_content == null:
		return
	_recenter_content_x()
	_scroll_y = scroll_viewport.size.y - 24.0
	scroll_content.position.y = _scroll_y
	_initialized = true
	_snap_indicator_to_menu(false)


func _recenter_content_x() -> void:
	if scroll_viewport == null or scroll_content == null:
		return
	var content_w := maxf(scroll_content.size.x, scroll_content.custom_minimum_size.x)
	scroll_content.position.x = (scroll_viewport.size.x - content_w) * 0.5


func _process(delta: float) -> void:
	if _is_transitioning:
		return

	_glitch_timer -= delta
	if _glitch_timer <= 0.0:
		_glitch_timer = randf_range(glitch_interval_min, glitch_interval_max)
		_play_subtle_glitch_pulse()

	if not _initialized or scroll_content == null or scroll_viewport == null:
		return

	if _finished_scrolling:
		_set_grid_scroll_speed(0.08)
		_end_hold_timer += delta
		if _end_hold_timer >= end_hold_duration:
			_return_to_menu()
		return

	var fast_held := _is_fast_forward_held()
	var speed := scroll_speed * (fast_scroll_multiplier if fast_held else 1.0)
	_set_grid_scroll_speed(0.20 if fast_held else 0.08)

	_scroll_y -= speed * delta
	scroll_content.position.y = _scroll_y

	var content_height := scroll_content.get_combined_minimum_size().y
	if _scroll_y + content_height < scroll_viewport.size.y * 0.62:
		_finished_scrolling = true
		_end_hold_timer = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if _is_transitioning:
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_return_to_menu()


func _is_fast_forward_held() -> bool:
	return (
		Input.is_action_pressed(&"ui_accept")
		or Input.is_action_pressed(&"ui_down")
		or Input.is_action_pressed(&"move_down")
	)


func _update_stage_scale() -> void:
	if stage == null:
		return
	var viewport_size := size
	if (viewport_size.x <= 1.0 or viewport_size.y <= 1.0) and is_inside_tree() and get_viewport() != null:
		viewport_size = get_viewport().get_visible_rect().size
	if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
		return
	var scale_factor := minf(viewport_size.x / DESIGN_SIZE.x, viewport_size.y / DESIGN_SIZE.y)
	stage.scale = Vector2.ONE * scale_factor
	stage.position = (viewport_size - DESIGN_SIZE * scale_factor) * 0.5


func _setup_typography() -> void:
	var base_display_font := menu_font if menu_font != null else DEFAULT_MENU_FONT

	var header_font := FontVariation.new()
	header_font.base_font = base_display_font
	header_font.spacing_glyph = 3
	for hdr in [team_header, assets_header]:
		if hdr != null:
			hdr.add_theme_font_override(&"font", header_font)
			hdr.add_theme_font_size_override(&"font_size", 22)

	var member_font := FontVariation.new()
	member_font.base_font = base_display_font
	member_font.spacing_glyph = 2
	for lbl in member_labels:
		if lbl != null:
			lbl.add_theme_font_override(&"font", member_font)
			lbl.add_theme_font_size_override(&"font_size", 26)

	if closing_title != null:
		closing_title.add_theme_font_override(&"font", member_font)
		closing_title.add_theme_font_size_override(&"font_size", 30)

	if btn_menu != null:
		btn_menu.add_theme_font_override(&"font", member_font)
		btn_menu.add_theme_font_size_override(&"font_size", 32)
		_apply_button_color(COLOR_TEXT_REST)


func _prepare_intro_state() -> void:
	bg_spotlight_glow.modulate.a = 0.0
	_set_grid_intro_alpha(0.0)

	logo_main.modulate.a = 0.0
	logo_echo_1.modulate.a = 0.0
	logo_echo_2.modulate.a = 0.0
	logo_echo_1.position.y = 23.0
	logo_echo_2.position.y = 60.0
	_set_logo_glitch_amount(0.0)

	echo_trace_layer.trace_progress = 0.0
	echo_trace_layer.node_reveal = 0.0
	echo_trace_layer.assemble_glitch = 1.0

	scroll_viewport.modulate.a = 0.0

	menu_ui.modulate.a = 0.0
	menu_ui.position.y = _menu_rest_y + 12.0
	focus_indicator.modulate.a = 0.0
	hint_label.modulate.a = 0.0
	hint_label.position.y = _hint_rest_y + 8.0

	transition_overlay.color = Color(0.035, 0.043, 0.055, 1.0)
	transition_overlay.visible = true


func _play_intro_sequence() -> void:
	_intro_tween = create_tween().set_parallel(true)

	# 1. Layar fade-in dari gelap, spotlight & grid lantai muncul
	_intro_tween.tween_property(transition_overlay, "color:a", 0.0, 0.55).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(bg_spotlight_glow, "modulate:a", 1.0, 1.1).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_method(_set_grid_intro_alpha, 0.0, 1.0, 1.1).set_ease(Tween.EASE_OUT)

	# 2. Logo GEMA dan dua bayangan gemanya muncul
	_intro_tween.tween_property(logo_main, "modulate:a", 1.0, 0.55).set_delay(0.12).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(logo_echo_1, "modulate:a", 0.35, 0.65).set_delay(0.26).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(logo_echo_1, "position:y", 39.0, 0.7).set_delay(0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(logo_echo_2, "modulate:a", 0.14, 0.7).set_delay(0.38).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(logo_echo_2, "position:y", 85.0, 0.75).set_delay(0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	# 3. Garis trace menyatu dari acak lalu node amber menyala
	_intro_tween.tween_property(echo_trace_layer, "trace_progress", 1.0, 0.9).set_delay(0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_intro_tween.tween_property(echo_trace_layer, "assemble_glitch", 0.0, 0.82).set_delay(0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(echo_trace_layer, "node_reveal", 1.0, 0.42).set_delay(0.88).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# 4. Area credits, tombol kembali ke menu, dan indikator fokus muncul
	_intro_tween.tween_property(scroll_viewport, "modulate:a", 1.0, 0.65).set_delay(0.45).set_ease(Tween.EASE_OUT)

	_intro_tween.tween_property(menu_ui, "modulate:a", 1.0, 0.52).set_delay(0.75).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(menu_ui, "position:y", _menu_rest_y, 0.52).set_delay(0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(focus_indicator, "modulate:a", 1.0, 0.45).set_delay(0.9).set_ease(Tween.EASE_OUT)

	_intro_tween.tween_property(hint_label, "modulate:a", 1.0, 0.5).set_delay(0.92).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(hint_label, "position:y", _hint_rest_y, 0.5).set_delay(0.92).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	_intro_tween.finished.connect(_on_intro_finished)


func _on_intro_finished() -> void:
	transition_overlay.visible = false
	echo_trace_layer.spawn_echo_ring(1.0)
	_snap_indicator_to_menu(false)
	_start_idle_echo_loops()
	_play_subtle_glitch_pulse()


func _start_idle_echo_loops() -> void:
	var echo1_loop := create_tween().set_loops()
	echo1_loop.tween_property(logo_echo_1, "modulate:a", 0.24, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	echo1_loop.tween_property(logo_echo_1, "modulate:a", 0.42, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_idle_tweens.append(echo1_loop)

	var echo2_loop := create_tween().set_loops()
	echo2_loop.tween_property(logo_echo_2, "position:y", 90.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	echo2_loop.tween_property(logo_echo_2, "position:y", 83.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_idle_tweens.append(echo2_loop)

	var glow_loop := create_tween().set_loops()
	glow_loop.tween_property(bg_spotlight_glow, "modulate:a", 0.82, 3.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	glow_loop.tween_property(bg_spotlight_glow, "modulate:a", 1.0, 3.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_idle_tweens.append(glow_loop)


func _play_subtle_glitch_pulse() -> void:
	if glitch_cuts.is_empty():
		return
	if logo_glitch_sfx != null and is_inside_tree():
		EchoEffects.play_ui_sfx(self, logo_glitch_sfx, logo_glitch_volume_db, randf_range(0.92, 1.08))

	var idx := randi() % glitch_cuts.size()
	var cut := glitch_cuts[idx]
	var base_x := _glitch_base_x[idx]
	var offset := randf_range(-7.0, 7.0)

	if _glitch_tween != null and _glitch_tween.is_valid():
		_glitch_tween.kill()
	_glitch_tween = create_tween()
	_glitch_tween.tween_method(_set_logo_glitch_amount, 0.0, 1.0, 0.05)
	_glitch_tween.parallel().tween_property(cut, "position:x", base_x + offset, 0.05)
	_glitch_tween.parallel().tween_property(logo_echo_1, "position:x", offset * 0.5, 0.05)

	_glitch_tween.tween_method(_set_logo_glitch_amount, 1.0, 0.35, 0.05)
	_glitch_tween.parallel().tween_property(cut, "position:x", base_x - offset * 0.6, 0.05)
	_glitch_tween.parallel().tween_property(logo_echo_1, "position:x", -offset * 0.35, 0.05)

	_glitch_tween.tween_method(_set_logo_glitch_amount, 0.35, 0.85, 0.04)
	_glitch_tween.tween_method(_set_logo_glitch_amount, 0.85, 0.0, 0.07)
	_glitch_tween.parallel().tween_property(cut, "position:x", base_x, 0.07)
	_glitch_tween.parallel().tween_property(logo_echo_1, "position:x", 0.0, 0.07)


func _draw_trace_divider(ctrl: Control, accent: Color) -> void:
	if ctrl == null:
		return
	var mid_y := ctrl.size.y * 0.5
	var cx := ctrl.size.x * 0.5
	ctrl.draw_dashed_line(Vector2(cx - 220.0, mid_y), Vector2(cx - 14.0, mid_y), TRACE_ASH, 1.5, 6.0, true, false)
	ctrl.draw_dashed_line(Vector2(cx + 14.0, mid_y), Vector2(cx + 220.0, mid_y), TRACE_ASH, 1.5, 6.0, true, false)
	ctrl.draw_circle(Vector2(cx, mid_y), 6.5, Color(accent.r, accent.g, accent.b, 0.2))
	ctrl.draw_circle(Vector2(cx, mid_y), 2.8, accent)


func _on_menu_hovered() -> void:
	if _is_transitioning:
		return
	_apply_button_color(COLOR_TEXT_ACTIVE)
	_snap_indicator_to_menu(true)
	if ui_hover_sfx != null and is_inside_tree():
		EchoEffects.play_ui_sfx(self, ui_hover_sfx, -10.0, randf_range(0.97, 1.03))


func _on_menu_unhovered() -> void:
	if _is_transitioning:
		return
	_apply_button_color(COLOR_TEXT_REST)


func _apply_button_color(col: Color) -> void:
	if btn_menu == null:
		return
	btn_menu.add_theme_color_override(&"font_color", col)
	btn_menu.add_theme_color_override(&"font_hover_color", COLOR_TEXT_ACTIVE)
	btn_menu.add_theme_color_override(&"font_focus_color", COLOR_TEXT_ACTIVE)
	btn_menu.add_theme_color_override(&"font_pressed_color", COLOR_TEXT_ACTIVE)


func _snap_indicator_to_menu(animate: bool) -> void:
	if focus_indicator == null or menu_ui == null or btn_menu == null:
		return
	var target_pos := Vector2(
		menu_ui.position.x + btn_menu.position.x - FOCUS_OFFSET_X,
		_menu_rest_y + btn_menu.position.y + btn_menu.size.y * 0.5 - focus_indicator.size.y * 0.5
	)
	if _indicator_tween != null and _indicator_tween.is_valid():
		_indicator_tween.kill()

	focus_indicator.position = target_pos
	if not animate:
		focus_indicator.scale = Vector2.ONE
		return

	_indicator_tween = create_tween()
	_indicator_tween.tween_property(focus_indicator, "scale", Vector2(1.22, 1.22), 0.09).set_ease(Tween.EASE_OUT)
	_indicator_tween.tween_property(focus_indicator, "scale", Vector2.ONE, 0.12).set_ease(Tween.EASE_OUT)


func _return_to_menu() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	if confirm_sfx != null and is_inside_tree():
		EchoEffects.play_ui_sfx(self, confirm_sfx, -6.0)
	if echo_trace_layer != null:
		echo_trace_layer.trigger_burst()

	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		var delay_tw := create_tween()
		delay_tw.tween_interval(0.24)
		delay_tw.finished.connect(func() -> void:
			gm.call(&"return_to_main_menu")
		)
		return

	var target := HOME_SCENE_PATH
	transition_overlay.visible = true
	transition_overlay.color = Color(0.035, 0.043, 0.055, 0.0)
	var fade := create_tween()
	fade.tween_property(transition_overlay, "color:a", 1.0, 0.35).set_delay(0.1).set_ease(Tween.EASE_IN_OUT)
	fade.finished.connect(func() -> void:
		if ResourceLoader.exists(target):
			get_tree().change_scene_to_file(target)
	)


func _set_grid_intro_alpha(value: float) -> void:
	if bg_floor_grid != null and bg_floor_grid.material is ShaderMaterial:
		(bg_floor_grid.material as ShaderMaterial).set_shader_parameter(&"intro_alpha", value)


func _set_grid_scroll_speed(value: float) -> void:
	if bg_floor_grid != null and bg_floor_grid.material is ShaderMaterial:
		(bg_floor_grid.material as ShaderMaterial).set_shader_parameter(&"scroll_speed", value)


func _set_logo_glitch_amount(value: float) -> void:
	if logo_main != null and logo_main.material is ShaderMaterial:
		(logo_main.material as ShaderMaterial).set_shader_parameter(&"glitch_amount", value)


func _kill_tweens() -> void:
	if _intro_tween != null and _intro_tween.is_valid():
		_intro_tween.kill()
	if _indicator_tween != null and _indicator_tween.is_valid():
		_indicator_tween.kill()
	if _glitch_tween != null and _glitch_tween.is_valid():
		_glitch_tween.kill()
	for tw in _idle_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_idle_tweens.clear()
