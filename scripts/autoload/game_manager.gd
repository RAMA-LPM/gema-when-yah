extends Node
## Campaign manager handling quick level resets (R), sector title-card transitions,
## run stats, toast overlays, ending state, and MusicManager coordination.

signal echo_stats_changed(active_echoes: int, max_echoes: int, cycle_count: int)
signal toast_requested(message: String, duration: float)
signal screen_shake_preference_changed(reduced: bool)
signal ending_triggered(ending_id: StringName)
signal scene_reveal_started(scene_path: String)

const SPLASH_SCENE_PATH := "res://scenes/ui/splash_screen.tscn"
const HOME_SCENE_PATH := "res://scenes/ui/home_screen.tscn"
const ENDING_SCENE_PATH := "res://scenes/ui/ending_screen.tscn"
const CREDITS_SCENE_PATH := "res://scenes/ui/credits_screen.tscn"
const PAUSE_MENU_SCENE := preload("res://scenes/ui/pause_menu.tscn")
const LEVEL_TRANSITION_SCENE := preload("res://scenes/ui/level_transition.tscn")
const INTERACT_PROMPT_SCENE := preload("res://scenes/ui/interact_prompt.tscn")
const FACILITY_BACKDROP_SCENE := preload("res://scenes/effects/facility_backdrop.tscn")
const UI_FONT := preload("res://assets/upheavtt.ttf")
const VOID_BLACK := Color(0.0352941, 0.0431373, 0.054902, 1.0)
const AMBER_ACCENT := Color(0.784, 0.616, 0.329, 1.0)
const CYAN_ACCENT := Color(0.35, 0.90, 0.95, 1.0)
const TOAST_MAX_CONTENT_WIDTH: float = 960.0
const TOAST_MIN_SIDE_MARGIN: float = 72.0

const NON_GAMEPLAY_SCENES := [
	SPLASH_SCENE_PATH,
	HOME_SCENE_PATH,
	ENDING_SCENE_PATH,
	CREDITS_SCENE_PATH,
]

const SAVE_FILE_PATH := "user://save.cfg"
const LEVEL_SECTOR_ORDER := {
	"res://scenes/levels/level_tutorial.tscn": 0,
	"res://scenes/levels/level_01.tscn": 1,
	"res://scenes/levels/level_02.tscn": 2,
	"res://scenes/levels/level_03.tscn": 3,
	"res://scenes/levels/level_04.tscn": 4,
	"res://scenes/levels/level5.tscn": 5,
}

const LEVEL_TITLE_CARDS := {
	"res://scenes/levels/level_tutorial.tscn": {
		"kicker": "SEKTOR 00",
		"title": "PROTOKOL GEMA",
		"accent": CYAN_ACCENT,
		"hold": 1.15,
	},
	"res://scenes/levels/level_01.tscn": {
		"kicker": "SEKTOR 01",
		"title": "PENGORBANAN PERTAMA",
		"accent": AMBER_ACCENT,
		"hold": 1.25,
	},
	"res://scenes/levels/level_02.tscn": {
		"kicker": "SEKTOR 02",
		"title": "DUA KEHIDUPAN",
		"accent": AMBER_ACCENT,
		"hold": 1.15,
	},
	"res://scenes/levels/level_03.tscn": {
		"kicker": "SEKTOR 03",
		"title": "PENGALIH PERHATIAN",
		"accent": AMBER_ACCENT,
		"hold": 1.15,
	},
	"res://scenes/levels/level_04.tscn": {
		"kicker": "SEKTOR 04",
		"title": "RUANG TANPA JALAN KELUAR",
		"accent": AMBER_ACCENT,
		"hold": 1.15,
	},
	"res://scenes/levels/level5.tscn": {
		"kicker": "SEKTOR 05",
		"title": "RUANG INTI ECHO",
		"accent": CYAN_ACCENT,
		"hold": 1.35,
	},
}

var total_echoes_created: int = 0
var total_deaths: int = 0
var level_cycles: int = 0
var reduce_screen_shake: bool = false
var last_ending_id: StringName = &""
var saved_level_path: String = ""
var highest_sector: int = 1
var unlocked_endings: Array[String] = []
var bgm_muted: bool = false

var _is_transitioning: bool = false
var _skip_card_requested: bool = false
var _transition_overlay: LevelTransition
var _interact_prompt: InteractPrompt
var _toast_layer: CanvasLayer
var _toast_margin: MarginContainer
var _toast_panel: Control
var _toast_bg: TextureRect
var _toast_label: Label
var _toast_tween: Tween
var _pause_menu: PauseMenu
var _facility_backdrop: FacilityBackdrop


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_save_data()
	_build_facility_backdrop()
	_build_transition_overlay()
	_build_interact_prompt()
	_build_toast_overlay()
	_build_pause_menu()


func _unhandled_input(event: InputEvent) -> void:
	if _is_transitioning:
		if _transition_overlay != null and _transition_overlay.is_card_visible():
			if event.is_action_pressed(&"ui_accept") or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed):
				_skip_card_requested = true
				get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		if _is_in_gameplay_scene():
			get_viewport().set_input_as_handled()
			toggle_pause_menu()
			return

	if event.is_action_pressed(&"reset_level") and not event.is_echo():
		if _is_in_gameplay_scene():
			get_viewport().set_input_as_handled()
			restart_current_level()


func reset_run_stats() -> void:
	total_echoes_created = 0
	total_deaths = 0
	level_cycles = 0
	last_ending_id = &""


func set_ending_id(ending: StringName) -> void:
	last_ending_id = ending


func get_ending_id() -> StringName:
	return last_ending_id

func load_save_data(file_path: String = SAVE_FILE_PATH) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(file_path) != OK:
		return

	var loaded_level := String(cfg.get_value("progress", "last_level", ""))
	if not loaded_level.is_empty() and ResourceLoader.exists(loaded_level):
		saved_level_path = loaded_level
	highest_sector = int(cfg.get_value("progress", "highest_sector", 1))

	unlocked_endings.clear()
	var raw_endings: Variant = cfg.get_value("progress", "endings_unlocked", [])
	if raw_endings is Array:
		for item in raw_endings:
			var s := String(item)
			if not s.is_empty() and not (s in unlocked_endings):
				unlocked_endings.append(s)

	reduce_screen_shake = bool(cfg.get_value("settings", "reduce_screen_shake", false))
	bgm_muted = bool(cfg.get_value("settings", "mute_bgm", false))
	_apply_bgm_mute_to_bus(bgm_muted)


func save_game_data(file_path: String = SAVE_FILE_PATH) -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "last_level", saved_level_path)
	cfg.set_value("progress", "highest_sector", highest_sector)
	cfg.set_value("progress", "endings_unlocked", unlocked_endings)
	cfg.set_value("settings", "reduce_screen_shake", reduce_screen_shake)
	cfg.set_value("settings", "mute_bgm", bgm_muted)
	return cfg.save(file_path)


func has_saved_progress() -> bool:
	if saved_level_path.is_empty() or not ResourceLoader.exists(saved_level_path):
		return false
	return int(LEVEL_SECTOR_ORDER.get(saved_level_path, 1)) > 1


func get_saved_level_path() -> String:
	return saved_level_path


func clear_saved_progress(file_path: String = SAVE_FILE_PATH) -> void:
	saved_level_path = ""
	highest_sector = 1
	save_game_data(file_path)


func set_bgm_muted(muted: bool) -> void:
	bgm_muted = muted
	_apply_bgm_mute_to_bus(muted)
	save_game_data()


func _apply_bgm_mute_to_bus(muted: bool) -> void:
	var bgm_idx := AudioServer.get_bus_index(&"BGM")
	if bgm_idx != -1:
		AudioServer.set_bus_mute(bgm_idx, muted)
	else:
		AudioServer.set_bus_mute(0, muted)


func _record_level_progress(scene_path: String) -> void:
	var resolved := _resolve_scene_path(scene_path)
	if not LEVEL_SECTOR_ORDER.has(resolved):
		return
	var sector := int(LEVEL_SECTOR_ORDER[resolved])
	if sector <= 0:
		return
	saved_level_path = resolved
	highest_sector = maxi(highest_sector, sector)
	save_game_data()


func start_new_campaign(first_level_path: String) -> void:
	reset_run_stats()
	transition_to_scene(first_level_path, true)


func trigger_ending(ending: StringName, target_scene_path: String = ENDING_SCENE_PATH) -> void:
	last_ending_id = ending
	var ending_str := String(ending)
	if not ending_str.is_empty() and not (ending_str in unlocked_endings):
		unlocked_endings.append(ending_str)
	save_game_data()
	ending_triggered.emit(ending)
	var dest := target_scene_path if not target_scene_path.is_empty() else ENDING_SCENE_PATH
	transition_to_scene(dest, false, 0.55)


func is_transitioning() -> bool:
	return _is_transitioning


func is_pause_menu_open() -> bool:
	return _pause_menu != null and _pause_menu.is_open()


func toggle_pause_menu() -> bool:
	if _pause_menu == null or _is_transitioning:
		return false
	if _pause_menu.is_open():
		_pause_menu.close_menu(true)
		return false
	if not _is_in_gameplay_scene():
		return false
	_pause_menu.open_menu()
	return true


func close_pause_menu(play_sfx: bool = false) -> void:
	if _pause_menu != null and _pause_menu.is_open():
		_pause_menu.close_menu(play_sfx)


func restart_current_level() -> void:
	if not _is_in_gameplay_scene():
		return
	var current_scene := get_tree().current_scene
	if current_scene == null or current_scene.scene_file_path.is_empty():
		return
	close_pause_menu(false)
	EchoEffects.cancel_time_scale_effects()
	level_cycles = 0
	transition_to_scene(current_scene.scene_file_path, false)


func transition_to_scene(scene_path: String, show_title_card: bool = true, fade_out_duration: float = 0.24) -> void:
	if _is_transitioning or not is_inside_tree() or scene_path.is_empty():
		return
	var resolved_path := _resolve_scene_path(scene_path)
	if not ResourceLoader.exists(resolved_path):
		push_warning("GameManager: Scene not found: %s" % scene_path)
		return
	var card_data: Dictionary = LEVEL_TITLE_CARDS.get(resolved_path, {}) if show_title_card else {}
	await _run_fade_transition(func() -> Error:
		return get_tree().change_scene_to_file(resolved_path),
		resolved_path,
		card_data,
		fade_out_duration
	)


func transition_to_packed(packed_scene: PackedScene, show_title_card: bool = true, fade_out_duration: float = 0.24) -> void:
	if _is_transitioning or not is_inside_tree() or packed_scene == null:
		return
	if not packed_scene.can_instantiate():
		return
	level_cycles = 0
	var resolved_path := _resolve_scene_path(packed_scene.resource_path)
	var card_data: Dictionary = LEVEL_TITLE_CARDS.get(resolved_path, {}) if show_title_card else {}
	await _run_fade_transition(func() -> Error:
		return get_tree().change_scene_to_packed(packed_scene),
		resolved_path,
		card_data,
		fade_out_duration
	)


func return_to_main_menu() -> void:
	close_pause_menu(false)
	EchoEffects.cancel_time_scale_effects()
	get_tree().paused = false
	transition_to_scene(HOME_SCENE_PATH, false, 0.35)


func register_echo_created() -> void:
	total_echoes_created += 1
	level_cycles += 1


func register_player_death() -> void:
	total_deaths += 1


func notify_echo_status(active_echoes: int, max_echoes: int) -> void:
	echo_stats_changed.emit(active_echoes, max_echoes, level_cycles)


func request_toast(message: String, duration: float = 3.2) -> void:
	var cleaned := clean_toast_message(message)
	toast_requested.emit(cleaned, duration)
	_show_toast(cleaned, duration)


func clean_toast_message(message: String) -> String:
	var cleaned := message.strip_edges()
	while cleaned.begins_with("["):
		var close_idx := cleaned.find("]")
		if close_idx == -1:
			break
		cleaned = cleaned.substr(close_idx + 1).strip_edges()
	cleaned = cleaned.replace("[Q]", "Q").replace("[A]", "A").replace("[B]", "B").replace("[E]", "E")
	cleaned = cleaned.replace(" // ", " - ").replace("//", "")
	while "  " in cleaned:
		cleaned = cleaned.replace("  ", " ")
	return cleaned.strip_edges()


func set_reduce_screen_shake(enabled: bool) -> void:
	reduce_screen_shake = enabled
	screen_shake_preference_changed.emit(enabled)
	save_game_data()

func get_level_title_card(scene_path: String) -> Dictionary:
	return LEVEL_TITLE_CARDS.get(_resolve_scene_path(scene_path), {})


func get_transition_overlay() -> LevelTransition:
	return _transition_overlay


func get_interact_prompt() -> InteractPrompt:
	return _interact_prompt


func update_interact_prompt(source: Node2D, should_show: bool, world_offset: Vector2 = Vector2(0.0, -16.0), key_text: String = "E") -> void:
	if _interact_prompt == null:
		return
	if should_show and source != null and is_instance_valid(source) and source.is_inside_tree():
		_interact_prompt.show_prompt(source, world_offset, key_text)
	else:
		_interact_prompt.hide_prompt(source)


func clear_interact_prompt(source: Node2D = null) -> void:
	if _interact_prompt != null:
		_interact_prompt.hide_prompt(source)


func _is_in_gameplay_scene() -> bool:
	var current_scene := get_tree().current_scene
	if current_scene == null:
		return false
	var path := _resolve_scene_path(current_scene.scene_file_path)
	return not (path in NON_GAMEPLAY_SCENES)


func _resolve_scene_path(scene_path: String) -> String:
	if scene_path.begins_with("uid://"):
		var uid_id := ResourceUID.text_to_id(scene_path)
		if uid_id != ResourceUID.INVALID_ID and ResourceUID.has_id(uid_id):
			return ResourceUID.get_id_path(uid_id)
	return scene_path


func _build_transition_overlay() -> void:
	if LEVEL_TRANSITION_SCENE == null:
		return
	_transition_overlay = LEVEL_TRANSITION_SCENE.instantiate() as LevelTransition
	if _transition_overlay != null:
		add_child(_transition_overlay)


func _build_interact_prompt() -> void:
	if INTERACT_PROMPT_SCENE == null:
		return
	_interact_prompt = INTERACT_PROMPT_SCENE.instantiate() as InteractPrompt
	if _interact_prompt != null:
		add_child(_interact_prompt)


func _build_toast_overlay() -> void:
	_toast_layer = CanvasLayer.new()
	_toast_layer.layer = 90
	_toast_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_toast_layer)

	var anchor := Control.new()
	anchor.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	anchor.offset_top = -108.0
	anchor.offset_bottom = -16.0
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_layer.add_child(anchor)

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 0.72, 1.0])
	grad.colors = PackedColorArray([
		Color(VOID_BLACK.r, VOID_BLACK.g, VOID_BLACK.b, 0.88),
		Color(VOID_BLACK.r, VOID_BLACK.g, VOID_BLACK.b, 0.76),
		Color(VOID_BLACK.r, VOID_BLACK.g, VOID_BLACK.b, 0.32),
		Color(VOID_BLACK.r, VOID_BLACK.g, VOID_BLACK.b, 0.0),
	])
	var grad_tex := GradientTexture2D.new()
	grad_tex.gradient = grad
	grad_tex.width = 256
	grad_tex.height = 128
	grad_tex.fill = GradientTexture2D.FILL_RADIAL
	grad_tex.fill_from = Vector2(0.5, 0.55)
	grad_tex.fill_to = Vector2(1.0, 0.55)

	_toast_bg = TextureRect.new()
	_toast_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_toast_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_bg.texture = grad_tex
	_toast_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_toast_bg.visible = false
	_toast_bg.modulate.a = 0.0
	anchor.add_child(_toast_bg)

	_toast_margin = MarginContainer.new()
	_toast_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_toast_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(_toast_margin)
	_sync_toast_layout_bounds()
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_sync_toast_layout_bounds):
		vp.size_changed.connect(_sync_toast_layout_bounds)

	_toast_panel = VBoxContainer.new()
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_toast_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_toast_panel.visible = false
	_toast_panel.modulate.a = 0.0
	(_toast_panel as VBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	(_toast_panel as VBoxContainer).add_theme_constant_override("separation", 6)
	_toast_margin.add_child(_toast_panel)

	var trace_accent := Control.new()
	trace_accent.custom_minimum_size = Vector2(360.0, 12.0)
	trace_accent.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	trace_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trace_accent.draw.connect(_draw_toast_trace_accent.bind(trace_accent))
	_toast_panel.add_child(trace_accent)

	_toast_label = Label.new()
	_toast_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.add_theme_font_override(&"font", ThemeDB.fallback_font)
	_toast_label.add_theme_color_override("font_color", Color("#F3F7FA"))
	_toast_label.add_theme_font_size_override("font_size", 18)
	_toast_label.add_theme_constant_override(&"line_spacing", 4)
	_toast_panel.add_child(_toast_label)


func _sync_toast_layout_bounds() -> void:
	if _toast_margin == null or not is_inside_tree():
		return
	var vp := get_viewport()
	if vp == null:
		return
	var vp_width := vp.get_visible_rect().size.x
	if vp_width <= 0.0:
		return
	var side_margin := maxi(int(TOAST_MIN_SIDE_MARGIN), int(roundf((vp_width - TOAST_MAX_CONTENT_WIDTH) * 0.5)))
	_toast_margin.add_theme_constant_override(&"margin_left", side_margin)
	_toast_margin.add_theme_constant_override(&"margin_right", side_margin)


func _draw_toast_trace_accent(ctrl: Control) -> void:
	var ash := Color(0.431373, 0.462745, 0.505882, 0.58)
	var mid_y := ctrl.size.y * 0.5
	var cx := ctrl.size.x * 0.5
	ctrl.draw_dashed_line(Vector2(cx - 160.0, mid_y), Vector2(cx - 12.0, mid_y), ash, 1.5, 5.0, true, false)
	ctrl.draw_dashed_line(Vector2(cx + 12.0, mid_y), Vector2(cx + 160.0, mid_y), ash, 1.5, 5.0, true, false)
	ctrl.draw_circle(Vector2(cx, mid_y), 7.0, Color(AMBER_ACCENT.r, AMBER_ACCENT.g, AMBER_ACCENT.b, 0.2))
	ctrl.draw_circle(Vector2(cx, mid_y), 3.0, AMBER_ACCENT)


func _show_toast(message: String, duration: float) -> void:
	if _toast_panel == null or _toast_label == null or message.strip_edges().is_empty():
		return
	_sync_toast_layout_bounds()
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()

	_toast_label.text = message
	_toast_panel.visible = true
	_toast_panel.modulate.a = 0.0
	if _toast_bg != null:
		_toast_bg.visible = true
		_toast_bg.modulate.a = 0.0

	_toast_tween = create_tween()
	_toast_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_toast_tween.set_parallel(true)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.18).set_ease(Tween.EASE_OUT)
	if _toast_bg != null:
		_toast_tween.tween_property(_toast_bg, "modulate:a", 1.0, 0.18).set_ease(Tween.EASE_OUT)
	_toast_tween.chain().tween_interval(maxf(duration, 0.5))
	_toast_tween.chain().tween_property(_toast_panel, "modulate:a", 0.0, 0.35).set_ease(Tween.EASE_IN)
	if _toast_bg != null:
		_toast_tween.parallel().tween_property(_toast_bg, "modulate:a", 0.0, 0.35).set_ease(Tween.EASE_IN)
	_toast_tween.chain().tween_callback(func() -> void:
		if is_instance_valid(_toast_panel):
			_toast_panel.visible = false
		if is_instance_valid(_toast_bg):
			_toast_bg.visible = false
	)


func _hide_toast_immediately() -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	if _toast_panel != null:
		_toast_panel.visible = false
		_toast_panel.modulate.a = 0.0
	if _toast_bg != null:
		_toast_bg.visible = false
		_toast_bg.modulate.a = 0.0


func _build_facility_backdrop() -> void:
	if FACILITY_BACKDROP_SCENE == null:
		return
	_facility_backdrop = FACILITY_BACKDROP_SCENE.instantiate() as FacilityBackdrop
	if _facility_backdrop == null:
		return
	add_child(_facility_backdrop)


func _build_pause_menu() -> void:
	if PAUSE_MENU_SCENE == null:
		return
	_pause_menu = PAUSE_MENU_SCENE.instantiate() as PauseMenu
	if _pause_menu == null:
		return
	add_child(_pause_menu)
	_pause_menu.restart_requested.connect(restart_current_level)
	_pause_menu.main_menu_requested.connect(return_to_main_menu)


func _run_fade_transition(change_call: Callable, target_scene_path: String = "", card_data: Dictionary = {}, fade_out_duration: float = 0.24) -> void:
	_is_transitioning = true
	_skip_card_requested = false
	EchoEffects.cancel_time_scale_effects()
	close_pause_menu(false)
	_hide_toast_immediately()
	clear_interact_prompt()
	get_tree().paused = false

	if _transition_overlay != null:
		await _transition_overlay.fade_out(fade_out_duration)

	if not is_inside_tree():
		return

	if not target_scene_path.is_empty():
		_record_level_progress(target_scene_path)

	var music_mgr := get_node_or_null("/root/MusicManager")
	if music_mgr != null and not target_scene_path.is_empty():
		music_mgr.call(&"play_for_scene", target_scene_path, 1.15)

	change_call.call()
	await get_tree().process_frame
	if _facility_backdrop != null:
		_facility_backdrop.sync_to_current_scene()

	if not card_data.is_empty() and _transition_overlay != null:
		await _transition_overlay.play_title_card(card_data, func() -> bool: return _skip_card_requested)

	if not is_inside_tree():
		return

	scene_reveal_started.emit(target_scene_path)
	if _transition_overlay != null:
		await _transition_overlay.fade_in(0.32)
	_is_transitioning = false
