class_name EndingScreen
extends Control
## Layar Epilog Ending GEMA bergaya Main Menu (lantai grid perspektif, logo bergema,
## trace sinyal animasi, narasi ending, statistik run tanpa kotak, dan MenuFocusIndicator).

const DESIGN_SIZE := Vector2(1600.0, 900.0)
const COLOR_TEXT_ACTIVE := Color(0.95, 0.96, 0.98, 1.0)
const COLOR_TEXT_IDLE := Color(0.62, 0.65, 0.70, 0.85)
const FOCUS_OFFSET_X := 36.0
const TRACE_ASH := Color(0.431373, 0.462745, 0.505882, 0.52)

const DEFAULT_MENU_FONT := preload("res://assets/upheavtt.ttf")
const DEFAULT_HOVER_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/07_UI_Menus_Clicks/ui_click_hover_01.wav")
const DEFAULT_CONFIRM_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/07_UI_Menus_Clicks/ui_click_select_01.wav")
const CREDITS_SCENE_PATH := "res://scenes/ui/credits_screen.tscn"
const HOME_SCENE_PATH := "res://scenes/ui/home_screen.tscn"

const ENDING_DATA := {
	&"escape": {
		"badge": "ENDING A  //  PELARIAN",
		"title": "KELUAR DARI KEGELAPAN",
		"accent": Color(0.784, 0.616, 0.329, 1.0),
		"body": "Gerbang darurat terbuka ke udara malam yang sunyi.\nKau berhasil meninggalkan sektor inti dengan tubuh yang masih utuh setidaknya untuk saat ini.\n\nNamun di balik dinding baja di belakangmu, mesin ECHO masih berdenyut pelan.\nDi suatu tempat dalam arsipnya, rekaman langkahmu baru saja disimpan untuk siklus berikutnya.",
	},
	&"reboot": {
		"badge": "ENDING B  //  REBOOT INTI ECHO",
		"title": "GEMA TERAKHIR PADAM",
		"accent": Color(0.32, 0.92, 0.82, 1.0),
		"body": "Tanganmu menekan tuas penghenti darurat di pusat Inti ECHO.\nLampu-lampu fasilitas padam satu per satu, dan seluruh bayangan gema dari 409 siklus sebelumnya perlahan luruh menjadi hening.\n\nJika kau memang hanyalah rekonstruksi memori terakhir, maka malam ini—akhirnya—siklus itu benar-benar selesai.",
	},
}

@export_file("*.tscn") var credits_scene_path: String = CREDITS_SCENE_PATH
@export_file("*.tscn") var home_scene_path: String = HOME_SCENE_PATH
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
@onready var badge_label: Label = $Stage/BadgeLabel
@onready var title_group: Control = $Stage/TitleGroup
@onready var title_echo_label: Label = $Stage/TitleGroup/TitleEchoLabel
@onready var title_label: Label = $Stage/TitleGroup/TitleLabel
@onready var body_label: Label = $Stage/BodyLabel
@onready var stats_section: Control = $Stage/StatsSection
@onready var stats_accent: Control = $Stage/StatsSection/StatsAccent
@onready var stats_label: Label = $Stage/StatsSection/StatsLabel
@onready var menu_ui: VBoxContainer = $Stage/MenuUI
@onready var btn_continue: Button = $Stage/MenuUI/BtnContinue
@onready var btn_main_menu: Button = $Stage/MenuUI/BtnMainMenu
@onready var focus_indicator: Control = $Stage/MenuFocusIndicator
@onready var transition_overlay: ColorRect = $TransitionOverlay

var _ending_id: StringName = &"escape"
var _accent_color: Color = Color(0.784, 0.616, 0.329, 1.0)
var _buttons: Array[Button] = []
var _selected_index: int = 0
var _can_continue: bool = false
var _is_transitioning: bool = false
var _syncing_focus: bool = false
var _badge_rest_y: float = 362.0
var _title_rest_y: float = 398.0
var _body_rest_y: float = 468.0
var _stats_rest_y: float = 632.0
var _menu_rest_y: float = 716.0
var _glitch_base_x: Array[float] = []
var _glitch_timer: float = 1.4
var _intro_tween: Tween
var _indicator_tween: Tween
var _glitch_tween: Tween
var _idle_tweens: Array[Tween] = []


func _ready() -> void:
	_buttons = [btn_continue, btn_main_menu]
	_badge_rest_y = badge_label.position.y
	_title_rest_y = title_group.position.y
	_body_rest_y = body_label.position.y
	_stats_rest_y = stats_section.position.y
	_menu_rest_y = menu_ui.position.y

	for cut in glitch_cuts:
		_glitch_base_x.append(cut.position.x)

	if stats_accent != null and not stats_accent.draw.is_connected(_draw_stats_accent):
		stats_accent.draw.connect(_draw_stats_accent)

	resized.connect(_update_stage_scale)
	_update_stage_scale()

	_setup_typography()
	_resolve_ending_and_stats()
	_setup_menu_signals()
	_prepare_intro_state()

	call_deferred(&"_snap_indicator_to", _selected_index, false)
	_play_intro_sequence()


func _exit_tree() -> void:
	_kill_tweens()


func _process(delta: float) -> void:
	if _is_transitioning:
		return
	_glitch_timer -= delta
	if _glitch_timer <= 0.0:
		_glitch_timer = randf_range(glitch_interval_min, glitch_interval_max)
		_play_subtle_glitch_pulse()


func _unhandled_input(event: InputEvent) -> void:
	if _is_transitioning:
		return

	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"move_up"):
		_select_index((_selected_index - 1 + _buttons.size()) % _buttons.size(), true)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"move_down"):
		_select_index((_selected_index + 1) % _buttons.size(), true)
		get_viewport().set_input_as_handled()
	elif _can_continue and event.is_action_pressed(&"ui_accept"):
		var focus_owner := get_viewport().gui_get_focus_owner()
		if focus_owner == null or not (focus_owner in _buttons):
			_activate_selected()
			get_viewport().set_input_as_handled()
	elif _can_continue and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_to_credits()


func get_active_ending_id() -> StringName:
	return _ending_id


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

	var badge_font := FontVariation.new()
	badge_font.base_font = base_display_font
	badge_font.spacing_glyph = 4
	badge_label.add_theme_font_override(&"font", badge_font)
	badge_label.add_theme_font_size_override(&"font_size", 20)

	var title_font := FontVariation.new()
	title_font.base_font = base_display_font
	title_font.spacing_glyph = 3
	for lbl in [title_label, title_echo_label]:
		lbl.add_theme_font_override(&"font", title_font)
		lbl.add_theme_font_size_override(&"font_size", 44)

	body_label.add_theme_font_override(&"font", ThemeDB.fallback_font)
	body_label.add_theme_font_size_override(&"font_size", 19)
	body_label.add_theme_constant_override(&"line_spacing", 5)

	var stats_font := FontVariation.new()
	stats_font.base_font = base_display_font
	stats_font.spacing_glyph = 2
	stats_label.add_theme_font_override(&"font", stats_font)
	stats_label.add_theme_font_size_override(&"font_size", 20)

	var btn_font := FontVariation.new()
	btn_font.base_font = base_display_font
	btn_font.spacing_glyph = 2
	for btn in _buttons:
		btn.add_theme_font_override(&"font", btn_font)
		btn.add_theme_font_size_override(&"font_size", 32)


func _resolve_ending_and_stats() -> void:
	var gm := get_node_or_null("/root/GameManager")
	var echoes_count := 0
	var deaths_count := 0
	if gm != null:
		var gm_ending: StringName = gm.call(&"get_ending_id")
		if gm_ending != &"" and ENDING_DATA.has(gm_ending):
			_ending_id = gm_ending
		echoes_count = int(gm.get(&"total_echoes_created"))
		deaths_count = int(gm.get(&"total_deaths"))

	var data: Dictionary = ENDING_DATA.get(_ending_id, ENDING_DATA[&"escape"])
	_accent_color = data["accent"]

	badge_label.text = String(data["badge"])
	badge_label.add_theme_color_override(&"font_color", _accent_color)

	var title_text := String(data["title"])
	title_label.text = title_text
	title_echo_label.text = title_text

	body_label.text = String(data["body"])
	stats_label.text = "TOTAL GEMA DICIPTAKAN : %d   |   TOTAL KEMATIAN : %d" % [echoes_count, deaths_count]

	if bg_floor_grid != null and bg_floor_grid.material is ShaderMaterial:
		(bg_floor_grid.material as ShaderMaterial).set_shader_parameter(&"pulse_color", _accent_color)
	if stats_accent != null:
		stats_accent.queue_redraw()


func _setup_menu_signals() -> void:
	var count := _buttons.size()
	for i in range(count):
		var btn := _buttons[i]
		var prev_btn := _buttons[(i - 1 + count) % count]
		var next_btn := _buttons[(i + 1) % count]
		btn.focus_neighbor_top = btn.get_path_to(prev_btn)
		btn.focus_neighbor_bottom = btn.get_path_to(next_btn)
		btn.mouse_entered.connect(_on_button_hovered.bind(i))
		btn.focus_entered.connect(_on_button_focused.bind(i))

	btn_continue.pressed.connect(_go_to_credits)
	btn_main_menu.pressed.connect(_go_to_main_menu)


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

	badge_label.modulate.a = 0.0
	badge_label.position.y = _badge_rest_y + 10.0

	title_group.modulate.a = 0.0
	title_group.position.y = _title_rest_y + 12.0

	body_label.modulate.a = 0.0
	body_label.position.y = _body_rest_y + 12.0

	stats_section.modulate.a = 0.0
	stats_section.position.y = _stats_rest_y + 10.0

	menu_ui.modulate.a = 0.0
	menu_ui.position.y = _menu_rest_y + 12.0
	focus_indicator.modulate.a = 0.0
	_update_button_visuals()

	transition_overlay.color = Color(0.035, 0.043, 0.055, 1.0)
	transition_overlay.visible = true


func _play_intro_sequence() -> void:
	_intro_tween = create_tween().set_parallel(true)

	# 1. Layar fade-in dari gelap, spotlight & grid perspektif muncul perlahan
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

	# 4. Badge, judul ending, epilog, dan statistik muncul bertahap tanpa kotak
	_intro_tween.tween_property(badge_label, "modulate:a", 1.0, 0.48).set_delay(0.42).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(badge_label, "position:y", _badge_rest_y, 0.48).set_delay(0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	_intro_tween.tween_property(title_group, "modulate:a", 1.0, 0.55).set_delay(0.52).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(title_group, "position:y", _title_rest_y, 0.55).set_delay(0.52).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	_intro_tween.tween_property(body_label, "modulate:a", 1.0, 0.72).set_delay(0.66).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(body_label, "position:y", _body_rest_y, 0.65).set_delay(0.66).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	_intro_tween.tween_property(stats_section, "modulate:a", 1.0, 0.55).set_delay(0.84).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(stats_section, "position:y", _stats_rest_y, 0.55).set_delay(0.84).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	# 5. Menu aksi dan indikator fokus amber muncul seperti HomeScreen
	_intro_tween.tween_property(menu_ui, "modulate:a", 1.0, 0.52).set_delay(0.75).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(menu_ui, "position:y", _menu_rest_y, 0.52).set_delay(0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(focus_indicator, "modulate:a", 1.0, 0.45).set_delay(0.9).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_callback(_enable_navigation).set_delay(0.75)

	_intro_tween.finished.connect(_on_intro_finished)


func _enable_navigation() -> void:
	_can_continue = true
	if is_inside_tree() and not _buttons.is_empty():
		var active_btn := _buttons[clampi(_selected_index, 0, _buttons.size() - 1)]
		if active_btn.focus_mode != Control.FOCUS_NONE:
			_syncing_focus = true
			active_btn.grab_focus()
			_syncing_focus = false


func _on_intro_finished() -> void:
	transition_overlay.visible = false
	echo_trace_layer.spawn_echo_ring(1.0)
	_snap_indicator_to(_selected_index, false)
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


func _draw_stats_accent() -> void:
	if stats_accent == null:
		return
	var mid_y := stats_accent.size.y * 0.5
	var cx := stats_accent.size.x * 0.5
	stats_accent.draw_dashed_line(Vector2(cx - 280.0, mid_y), Vector2(cx - 16.0, mid_y), TRACE_ASH, 1.5, 6.0, true, false)
	stats_accent.draw_dashed_line(Vector2(cx + 16.0, mid_y), Vector2(cx + 280.0, mid_y), TRACE_ASH, 1.5, 6.0, true, false)
	stats_accent.draw_circle(Vector2(cx, mid_y), 7.0, Color(_accent_color.r, _accent_color.g, _accent_color.b, 0.2))
	stats_accent.draw_circle(Vector2(cx, mid_y), 3.0, _accent_color)


func _on_button_hovered(index: int) -> void:
	_select_index(index, true)


func _on_button_focused(index: int) -> void:
	if _syncing_focus:
		return
	_select_index(index, _selected_index != index)


func _select_index(index: int, play_sfx: bool = false) -> void:
	if _is_transitioning or _buttons.is_empty():
		return
	var clamped := clampi(index, 0, _buttons.size() - 1)
	var changed := _selected_index != clamped
	_selected_index = clamped

	var target_btn := _buttons[_selected_index]
	if _can_continue and is_inside_tree() and target_btn.focus_mode != Control.FOCUS_NONE and not target_btn.has_focus():
		_syncing_focus = true
		target_btn.grab_focus()
		_syncing_focus = false

	_update_button_visuals()
	_snap_indicator_to(_selected_index, changed)

	if play_sfx and changed and ui_hover_sfx != null and is_inside_tree():
		EchoEffects.play_ui_sfx(self, ui_hover_sfx, -10.0, randf_range(0.97, 1.03))


func _update_button_visuals() -> void:
	for i in range(_buttons.size()):
		var btn := _buttons[i]
		var is_active := (i == _selected_index)
		var col := COLOR_TEXT_ACTIVE if is_active else COLOR_TEXT_IDLE
		btn.add_theme_color_override(&"font_color", col)
		btn.add_theme_color_override(&"font_hover_color", COLOR_TEXT_ACTIVE)
		btn.add_theme_color_override(&"font_focus_color", COLOR_TEXT_ACTIVE)
		btn.add_theme_color_override(&"font_pressed_color", COLOR_TEXT_ACTIVE)


func _snap_indicator_to(index: int, animate: bool) -> void:
	if focus_indicator == null or menu_ui == null or _buttons.is_empty():
		return
	var clamped := clampi(index, 0, _buttons.size() - 1)
	var target_btn := _buttons[clamped]
	var target_pos := Vector2(
		menu_ui.position.x + target_btn.position.x - FOCUS_OFFSET_X,
		_menu_rest_y + target_btn.position.y + target_btn.size.y * 0.5 - focus_indicator.size.y * 0.5
	)

	if _indicator_tween != null and _indicator_tween.is_valid():
		_indicator_tween.kill()

	if not animate:
		focus_indicator.position = target_pos
		focus_indicator.scale = Vector2.ONE
		return

	_indicator_tween = create_tween().set_parallel(true)
	_indicator_tween.tween_property(focus_indicator, "position", target_pos, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_indicator_tween.tween_property(focus_indicator, "scale", Vector2(1.22, 1.22), 0.09).set_ease(Tween.EASE_OUT)
	_indicator_tween.tween_property(focus_indicator, "scale", Vector2.ONE, 0.12).set_delay(0.09).set_ease(Tween.EASE_OUT)


func _activate_selected() -> void:
	if _selected_index >= 0 and _selected_index < _buttons.size():
		_buttons[_selected_index].emit_signal(&"pressed")


func _go_to_credits() -> void:
	var target := credits_scene_path if ResourceLoader.exists(credits_scene_path) else CREDITS_SCENE_PATH
	_transition_out(target, false, 0.45)


func _go_to_main_menu() -> void:
	var target := home_scene_path if ResourceLoader.exists(home_scene_path) else HOME_SCENE_PATH
	_transition_out(target, true, 0.35)


func _transition_out(target_path: String, via_main_menu: bool, fade_duration: float) -> void:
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
			if via_main_menu:
				gm.call(&"return_to_main_menu")
			else:
				gm.call(&"transition_to_scene", target_path, false, fade_duration)
		)
		return

	transition_overlay.visible = true
	transition_overlay.color = Color(0.035, 0.043, 0.055, 0.0)
	var fade := create_tween()
	fade.tween_property(transition_overlay, "color:a", 1.0, fade_duration).set_delay(0.1).set_ease(Tween.EASE_IN_OUT)
	fade.finished.connect(func() -> void:
		if ResourceLoader.exists(target_path):
			get_tree().change_scene_to_file(target_path)
	)


func _set_grid_intro_alpha(value: float) -> void:
	if bg_floor_grid != null and bg_floor_grid.material is ShaderMaterial:
		(bg_floor_grid.material as ShaderMaterial).set_shader_parameter(&"intro_alpha", value)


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
