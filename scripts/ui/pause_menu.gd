class_name PauseMenu
extends CanvasLayer
## Menu Pause global bergaya atmosferik GEMA dengan backdrop semi-transparan,
## logo bergema, trace animasi, dan navigasi fokus keyboard/mouse yang aman saat paused.

signal resumed
signal restart_requested
signal main_menu_requested

const DEFAULT_MENU_FONT := preload("res://assets/upheavtt.ttf")
const DEFAULT_HOVER_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/07_UI_Menus_Clicks/ui_click_hover_01.wav")
const DEFAULT_CONFIRM_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/07_UI_Menus_Clicks/ui_click_select_01.wav")
const DEFAULT_BACK_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/07_UI_Menus_Clicks/ui_click_back_01.wav")

const DESIGN_SIZE := Vector2(1600.0, 900.0)
const COLOR_TEXT_ACTIVE := Color("#F3F7FA")
const COLOR_TEXT_IDLE := Color(0.490196, 0.560784, 0.627451, 1.0)
const COLOR_TOGGLE_ON_IDLE := Color(0.784314, 0.615686, 0.329412, 0.95)
const FOCUS_OFFSET_X := 36.0

@onready var root_control: Control = $Root
@onready var backdrop: ColorRect = $Root/Backdrop
@onready var stage: Control = $Root/Stage
@onready var bg_floor_grid: ColorRect = $Root/Stage/BgFloorGrid
@onready var logo_gema: Control = $Root/Stage/LogoGEMA
@onready var logo_echo_2: TextureRect = $Root/Stage/LogoGEMA/LogoEcho2
@onready var logo_echo_1: TextureRect = $Root/Stage/LogoGEMA/LogoEcho1
@onready var logo_main: TextureRect = $Root/Stage/LogoGEMA/LogoMain
@onready var echo_trace_layer: EchoTraceLayer = $Root/Stage/EchoTraceLayer
@onready var menu_ui: VBoxContainer = $Root/Stage/MenuUI
@onready var btn_resume: Button = $Root/Stage/MenuUI/BtnResume
@onready var btn_restart: Button = $Root/Stage/MenuUI/BtnRestart
@onready var chk_reduce_shake: Button = $Root/Stage/MenuUI/ChkReduceShake
@onready var chk_mute_bgm: Button = $Root/Stage/MenuUI/ChkMuteBgm
@onready var btn_main_menu: Button = $Root/Stage/MenuUI/BtnMainMenu
@onready var focus_indicator: MenuFocusIndicator = $Root/Stage/MenuFocusIndicator

var _is_open: bool = false
var _selected_index: int = 0
var _menu_buttons: Array[Button] = []
var _logo_rest_y: float = 112.0
var _open_tween: Tween
var _indicator_tween: Tween
var _glitch_tween: Tween
var _idle_tweens: Array[Tween] = []
var _glitch_timer: float = 0.0
var _next_glitch_wait: float = 2.8
var _syncing_focus: bool = false


func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	if root_control != null:
		root_control.process_mode = Node.PROCESS_MODE_DISABLED
		root_control.modulate.a = 0.0
	if logo_gema != null:
		_logo_rest_y = logo_gema.position.y

	_menu_buttons = [btn_resume, btn_restart, chk_reduce_shake, chk_mute_bgm, btn_main_menu]
	_setup_menu_typography()
	_setup_focus_neighbors()

	btn_resume.pressed.connect(_on_resume_pressed)
	btn_restart.pressed.connect(_on_restart_pressed)
	btn_main_menu.pressed.connect(_on_main_menu_pressed)
	chk_reduce_shake.toggled.connect(_on_reduce_shake_toggled)
	chk_mute_bgm.toggled.connect(_on_mute_bgm_toggled)

	for i in range(_menu_buttons.size()):
		var ctrl := _menu_buttons[i]
		ctrl.mouse_entered.connect(_on_button_hovered.bind(i))
		ctrl.focus_entered.connect(_on_button_focused.bind(i))

	if is_inside_tree() and get_viewport() != null:
		get_viewport().size_changed.connect(_update_stage_scale)
		_update_stage_scale()

	_sync_option_states()
	_select_index(0, false, false)


func _process(delta: float) -> void:
	if not _is_open:
		return

	_glitch_timer += delta
	if _glitch_timer >= _next_glitch_wait:
		_glitch_timer = 0.0
		_next_glitch_wait = randf_range(2.6, 4.8)
		_play_subtle_glitch_pulse()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return

	var count := _menu_buttons.size()
	if count == 0:
		return

	if event.is_action_pressed(&"move_up") or event.is_action_pressed(&"ui_up"):
		_select_index((_selected_index - 1 + count) % count, true)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"move_down") or event.is_action_pressed(&"ui_down"):
		_select_index((_selected_index + 1) % count, true)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_accept"):
		var focus_owner := get_viewport().gui_get_focus_owner()
		if focus_owner == null or not (focus_owner in _menu_buttons):
			_activate_selected()
			get_viewport().set_input_as_handled()


func is_open() -> bool:
	return _is_open


func open_menu() -> void:
	if _is_open:
		return
	_is_open = true
	_sync_option_states()
	visible = true

	if root_control != null:
		root_control.process_mode = Node.PROCESS_MODE_ALWAYS
		root_control.modulate.a = 0.0

	_update_stage_scale()

	if is_inside_tree():
		get_tree().paused = true
		EchoEffects.play_ui_sfx(self, DEFAULT_CONFIRM_SFX, -8.0, 0.96)

	_kill_all_tweens()
	_glitch_timer = 0.0
	_next_glitch_wait = 2.6

	if logo_echo_1 != null:
		logo_echo_1.modulate.a = 0.0
		logo_echo_1.position.y = 26.0
	if logo_echo_2 != null:
		logo_echo_2.modulate.a = 0.0
		logo_echo_2.position.y = 68.0
	if logo_main != null and logo_main.material is ShaderMaterial:
		(logo_main.material as ShaderMaterial).set_shader_parameter(&"glitch_amount", 0.75)

	if is_inside_tree():
		_open_tween = _create_pause_tween()
		_open_tween.set_parallel(true)
		if root_control != null:
			_open_tween.tween_property(root_control, "modulate:a", 1.0, 0.22).set_ease(Tween.EASE_OUT)
		if bg_floor_grid != null and bg_floor_grid.material is ShaderMaterial:
			var grid_mat := bg_floor_grid.material as ShaderMaterial
			grid_mat.set_shader_parameter(&"intro_alpha", 0.0)
			_open_tween.tween_property(grid_mat, "shader_parameter/intro_alpha", 1.0, 0.72).set_ease(Tween.EASE_OUT)
		if logo_echo_1 != null:
			_open_tween.tween_property(logo_echo_1, "modulate:a", 0.35, 0.5).set_delay(0.14).set_ease(Tween.EASE_OUT)
			_open_tween.tween_property(logo_echo_1, "position:y", 44.0, 0.55).set_delay(0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if logo_echo_2 != null:
			_open_tween.tween_property(logo_echo_2, "modulate:a", 0.14, 0.55).set_delay(0.24).set_ease(Tween.EASE_OUT)
			_open_tween.tween_property(logo_echo_2, "position:y", 96.0, 0.6).set_delay(0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if logo_main != null and logo_main.material is ShaderMaterial:
			var logo_mat := logo_main.material as ShaderMaterial
			_open_tween.tween_property(logo_mat, "shader_parameter/glitch_amount", 0.0, 0.28).set_delay(0.06).set_ease(Tween.EASE_OUT)
		if echo_trace_layer != null:
			echo_trace_layer.trace_progress = 0.0
			echo_trace_layer.node_reveal = 0.0
			echo_trace_layer.assemble_glitch = 1.0
			_open_tween.tween_property(echo_trace_layer, "trace_progress", 1.0, 0.72).set_delay(0.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			_open_tween.tween_property(echo_trace_layer, "assemble_glitch", 0.0, 0.64).set_delay(0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_open_tween.tween_property(echo_trace_layer, "node_reveal", 1.0, 0.36).set_delay(0.62).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_open_tween.finished.connect(_on_open_animation_finished)

	_select_index(0, false, false)
	call_deferred(&"_focus_selected_deferred")
	call_deferred(&"_snap_indicator_deferred")


func _on_open_animation_finished() -> void:
	if not _is_open:
		return
	if echo_trace_layer != null:
		echo_trace_layer.spawn_echo_ring(1.0)
	_start_idle_echo_loops()


func close_menu(play_sfx: bool = true) -> void:
	if not _is_open and not visible:
		if root_control != null:
			root_control.process_mode = Node.PROCESS_MODE_DISABLED
		return

	_is_open = false
	_kill_all_tweens()
	_reset_logo_visuals()
	visible = false

	if root_control != null:
		if is_inside_tree() and get_viewport() != null:
			var focus_owner := get_viewport().gui_get_focus_owner()
			if focus_owner != null and root_control.is_ancestor_of(focus_owner):
				focus_owner.release_focus()
		root_control.modulate.a = 0.0
		root_control.process_mode = Node.PROCESS_MODE_DISABLED

	if is_inside_tree():
		get_tree().paused = false
		if play_sfx:
			EchoEffects.play_ui_sfx(self, DEFAULT_BACK_SFX, -8.0, 0.98)


func _create_pause_tween() -> Tween:
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	return tw


func _update_stage_scale() -> void:
	if stage == null or not is_inside_tree() or get_viewport() == null:
		return
	var vp_size := get_viewport().get_visible_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return
	var scale_factor := minf(vp_size.x / DESIGN_SIZE.x, vp_size.y / DESIGN_SIZE.y)
	stage.scale = Vector2(scale_factor, scale_factor)
	stage.position = (vp_size - DESIGN_SIZE * scale_factor) * 0.5


func _setup_menu_typography() -> void:
	var base_font: Font = DEFAULT_MENU_FONT if DEFAULT_MENU_FONT != null else ThemeDB.fallback_font
	if base_font == null:
		return

	var btn_font := FontVariation.new()
	btn_font.base_font = base_font
	btn_font.spacing_glyph = 2
	for btn in _menu_buttons:
		btn.add_theme_font_override(&"font", btn_font)
		btn.add_theme_font_size_override(&"font_size", 28)


func _setup_focus_neighbors() -> void:
	var count := _menu_buttons.size()
	if count == 0:
		return
	for i in range(count):
		var btn := _menu_buttons[i]
		var prev_btn := _menu_buttons[(i - 1 + count) % count]
		var next_btn := _menu_buttons[(i + 1) % count]
		btn.focus_neighbor_top = btn.get_path_to(prev_btn)
		btn.focus_neighbor_bottom = btn.get_path_to(next_btn)


func _start_idle_echo_loops() -> void:
	if not is_inside_tree():
		return

	if logo_echo_1 != null:
		var tw1 := _create_pause_tween()
		tw1.set_loops()
		tw1.tween_property(logo_echo_1, "modulate:a", 0.24, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw1.tween_property(logo_echo_1, "modulate:a", 0.42, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_idle_tweens.append(tw1)

	if logo_echo_2 != null:
		var tw2 := _create_pause_tween()
		tw2.set_loops()
		tw2.tween_property(logo_echo_2, "position:y", 101.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw2.tween_property(logo_echo_2, "position:y", 94.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_idle_tweens.append(tw2)

	if logo_gema != null:
		var tw_logo := _create_pause_tween()
		tw_logo.set_loops()
		tw_logo.tween_property(logo_gema, "position:y", _logo_rest_y - 3.0, 2.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw_logo.tween_property(logo_gema, "position:y", _logo_rest_y + 2.0, 2.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_idle_tweens.append(tw_logo)


func _play_subtle_glitch_pulse() -> void:
	if not is_inside_tree() or logo_main == null or not (logo_main.material is ShaderMaterial):
		return
	var mat := logo_main.material as ShaderMaterial
	if _glitch_tween != null and _glitch_tween.is_valid():
		_glitch_tween.kill()
	_glitch_tween = _create_pause_tween()
	_glitch_tween.tween_property(mat, "shader_parameter/glitch_amount", 0.35, 0.04)
	_glitch_tween.tween_property(mat, "shader_parameter/glitch_amount", 0.0, 0.08)


func _reset_logo_visuals() -> void:
	if logo_main != null and logo_main.material is ShaderMaterial:
		(logo_main.material as ShaderMaterial).set_shader_parameter(&"glitch_amount", 0.0)
	if logo_gema != null:
		logo_gema.position.y = _logo_rest_y
	if logo_echo_1 != null:
		logo_echo_1.position.y = 44.0
		logo_echo_1.modulate.a = 0.35
	if logo_echo_2 != null:
		logo_echo_2.position.y = 96.0
		logo_echo_2.modulate.a = 0.14
	if echo_trace_layer != null:
		echo_trace_layer.assemble_glitch = 0.0


func _select_index(idx: int, play_sfx: bool = false, animate_indicator: bool = true) -> void:
	if _menu_buttons.is_empty():
		return
	var clamped_idx := clampi(idx, 0, _menu_buttons.size() - 1)
	var changed := _selected_index != clamped_idx
	_selected_index = clamped_idx

	if _is_open and is_inside_tree():
		var target_btn := _menu_buttons[_selected_index]
		if target_btn.focus_mode != Control.FOCUS_NONE and not target_btn.has_focus():
			_syncing_focus = true
			target_btn.grab_focus()
			_syncing_focus = false

	_update_button_visuals()
	_snap_indicator_to(_selected_index, not animate_indicator)

	if play_sfx and changed and _is_open and is_inside_tree():
		_play_hover_sfx()
		if echo_trace_layer != null:
			echo_trace_layer.spawn_echo_ring(0.85)


func _update_button_visuals() -> void:
	for i in range(_menu_buttons.size()):
		var btn := _menu_buttons[i]
		var is_active := (i == _selected_index)
		var col := COLOR_TEXT_ACTIVE if is_active else COLOR_TEXT_IDLE
		var pressed_col := COLOR_TEXT_ACTIVE if is_active else (COLOR_TOGGLE_ON_IDLE if btn.toggle_mode else COLOR_TEXT_IDLE)
		btn.add_theme_color_override(&"font_color", col)
		btn.add_theme_color_override(&"font_focus_color", COLOR_TEXT_ACTIVE)
		btn.add_theme_color_override(&"font_hover_color", COLOR_TEXT_ACTIVE)
		btn.add_theme_color_override(&"font_pressed_color", pressed_col)
		btn.add_theme_color_override(&"font_hover_pressed_color", COLOR_TEXT_ACTIVE)
		btn.add_theme_color_override(&"font_focus_pressed_color", COLOR_TEXT_ACTIVE)


func _snap_indicator_to(idx: int, immediate: bool = false) -> void:
	if focus_indicator == null or menu_ui == null or _menu_buttons.is_empty():
		return
	if idx < 0 or idx >= _menu_buttons.size():
		return

	var btn := _menu_buttons[idx]
	var font := btn.get_theme_font(&"font")
	var font_size := btn.get_theme_font_size(&"font_size")
	var text_width := font.get_string_size(btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x if font != null else 180.0
	var btn_width := btn.size.x if btn.size.x > 1.0 else menu_ui.size.x
	var btn_height := btn.size.y if btn.size.y > 1.0 else 44.0
	var btn_center_x := menu_ui.position.x + btn.position.x + btn_width * 0.5
	var target_x := btn_center_x - text_width * 0.5 - FOCUS_OFFSET_X
	var target_y := menu_ui.position.y + btn.position.y + btn_height * 0.5 - focus_indicator.size.y * 0.5
	var target_pos := Vector2(target_x, target_y)

	if _indicator_tween != null and _indicator_tween.is_valid():
		_indicator_tween.kill()

	if immediate or not is_inside_tree():
		focus_indicator.position = target_pos
		focus_indicator.scale = Vector2.ONE
		return

	focus_indicator.scale = Vector2(1.22, 1.22)
	_indicator_tween = _create_pause_tween()
	_indicator_tween.set_parallel(true)
	_indicator_tween.tween_property(focus_indicator, "position", target_pos, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_indicator_tween.tween_property(focus_indicator, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _snap_indicator_deferred() -> void:
	_snap_indicator_to(_selected_index, true)


func _focus_selected_deferred() -> void:
	if not _is_open or _menu_buttons.is_empty():
		return
	var target_btn := _menu_buttons[clampi(_selected_index, 0, _menu_buttons.size() - 1)]
	if target_btn.focus_mode != Control.FOCUS_NONE and not target_btn.has_focus():
		_syncing_focus = true
		target_btn.grab_focus()
		_syncing_focus = false


func _activate_selected() -> void:
	if _menu_buttons.is_empty():
		return
	if _selected_index < 0 or _selected_index >= _menu_buttons.size():
		return
	var btn := _menu_buttons[_selected_index]
	if btn.toggle_mode:
		btn.button_pressed = not btn.button_pressed
	else:
		btn.emit_signal(&"pressed")


func _on_button_hovered(idx: int) -> void:
	_select_index(idx, true)


func _on_button_focused(idx: int) -> void:
	if _syncing_focus:
		return
	_select_index(idx, _is_open and idx != _selected_index)


func _sync_option_states() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		chk_reduce_shake.set_pressed_no_signal(bool(gm.get(&"reduce_screen_shake")))
	var bgm_idx := AudioServer.get_bus_index(&"BGM")
	if bgm_idx != -1:
		chk_mute_bgm.set_pressed_no_signal(AudioServer.is_bus_mute(bgm_idx))
	else:
		chk_mute_bgm.set_pressed_no_signal(AudioServer.is_bus_mute(0))
	_refresh_option_labels()


func _refresh_option_labels() -> void:
	if chk_reduce_shake != null:
		chk_reduce_shake.text = "Guncangan Layar: Dikurangi" if chk_reduce_shake.button_pressed else "Guncangan Layar: Normal"
	if chk_mute_bgm != null:
		chk_mute_bgm.text = "Musik BGM: Bisu" if chk_mute_bgm.button_pressed else "Musik BGM: Nyala"
	_update_button_visuals()
	if is_inside_tree():
		call_deferred(&"_snap_indicator_deferred")


func _play_hover_sfx() -> void:
	if _is_open and is_inside_tree():
		EchoEffects.play_ui_sfx(self, DEFAULT_HOVER_SFX, -12.0, randf_range(0.97, 1.03))


func _on_resume_pressed() -> void:
	close_menu(true)
	resumed.emit()


func _on_restart_pressed() -> void:
	close_menu(false)
	if is_inside_tree():
		EchoEffects.play_ui_sfx(self, DEFAULT_CONFIRM_SFX, -7.0, 1.0)
	restart_requested.emit()


func _on_main_menu_pressed() -> void:
	close_menu(false)
	if is_inside_tree():
		EchoEffects.play_ui_sfx(self, DEFAULT_CONFIRM_SFX, -7.0, 0.94)
	main_menu_requested.emit()


func _on_reduce_shake_toggled(toggled_on: bool) -> void:
	if chk_reduce_shake != null:
		chk_reduce_shake.set_pressed_no_signal(toggled_on)
	_refresh_option_labels()
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.call(&"set_reduce_screen_shake", toggled_on)
	if is_inside_tree():
		EchoEffects.play_ui_sfx(self, DEFAULT_HOVER_SFX, -9.0, 1.04)


func _on_mute_bgm_toggled(toggled_on: bool) -> void:
	if chk_mute_bgm != null:
		chk_mute_bgm.set_pressed_no_signal(toggled_on)
	_refresh_option_labels()
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method(&"set_bgm_muted"):
		gm.call(&"set_bgm_muted", toggled_on)
	else:
		var bgm_idx := AudioServer.get_bus_index(&"BGM")
		if bgm_idx != -1:
			AudioServer.set_bus_mute(bgm_idx, toggled_on)
		else:
			AudioServer.set_bus_mute(0, toggled_on)
	if is_inside_tree():
		EchoEffects.play_ui_sfx(self, DEFAULT_HOVER_SFX, -9.0, 1.0)


func _kill_all_tweens() -> void:
	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()
	if _indicator_tween != null and _indicator_tween.is_valid():
		_indicator_tween.kill()
	if _glitch_tween != null and _glitch_tween.is_valid():
		_glitch_tween.kill()
	for tw in _idle_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_idle_tweens.clear()
