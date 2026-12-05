extends Node
## Campaign manager handling quick level resets (R), sector title-card transitions,
## run stats, toast overlays, ending state, and MusicManager coordination.

signal echo_stats_changed(active_echoes: int, max_echoes: int, cycle_count: int)
signal toast_requested(message: String, duration: float)
signal screen_shake_preference_changed(reduced: bool)
signal ending_triggered(ending_id: StringName)

const HOME_SCENE_PATH := "res://scenes/ui/home_screen.tscn"
const ENDING_SCENE_PATH := "res://scenes/ui/ending_screen.tscn"
const CREDITS_SCENE_PATH := "res://scenes/ui/credits_screen.tscn"
const PAUSE_MENU_SCENE := preload("res://scenes/ui/pause_menu.tscn")
const VOID_BLACK := Color(0.0352941, 0.0431373, 0.054902, 1.0)
const AMBER_ACCENT := Color(0.784, 0.616, 0.329, 1.0)
const CYAN_ACCENT := Color(0.35, 0.90, 0.95, 1.0)

const NON_GAMEPLAY_SCENES := [
	HOME_SCENE_PATH,
	ENDING_SCENE_PATH,
	CREDITS_SCENE_PATH,
]

const SAVE_FILE_PATH := "user://save.cfg"
const LEVEL_SECTOR_ORDER := {
	"res://scenes/levels/level_01.tscn": 1,
	"res://scenes/levels/level_02.tscn": 2,
	"res://scenes/levels/level_03.tscn": 3,
	"res://scenes/levels/level_04.tscn": 4,
	"res://scenes/levels/level5.tscn": 5,
}

const LEVEL_TITLE_CARDS := {
	"res://scenes/levels/level_01.tscn": {
		"kicker": "INISIALISASI SIKLUS BARU...",
		"title": "SEKTOR 01  —  PENGORBANAN PERTAMA",
		"accent": AMBER_ACCENT,
		"hold": 1.65,
	},
	"res://scenes/levels/level_02.tscn": {
		"kicker": "SIKLUS TERSIMPAN  //  SEKTOR 02",
		"title": "DUA KEHIDUPAN",
		"accent": AMBER_ACCENT,
		"hold": 1.45,
	},
	"res://scenes/levels/level_03.tscn": {
		"kicker": "SIKLUS TERSIMPAN  //  SEKTOR 03",
		"title": "PENGALIH PERHATIAN",
		"accent": AMBER_ACCENT,
		"hold": 1.45,
	},
	"res://scenes/levels/level_04.tscn": {
		"kicker": "SIKLUS TERSIMPAN  //  SEKTOR 04",
		"title": "RUANG TANPA JALAN KELUAR",
		"accent": AMBER_ACCENT,
		"hold": 1.45,
	},
	"res://scenes/levels/level5.tscn": {
		"kicker": "PERINGATAN  //  MEMASUKI SEKTOR FINAL",
		"title": "RUANG INTI ECHO",
		"accent": CYAN_ACCENT,
		"hold": 1.75,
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
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _card_container: CenterContainer
var _card_kicker_label: Label
var _card_title_label: Label
var _card_accent_line: ColorRect
var _toast_layer: CanvasLayer
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_tween: Tween
var _pause_menu: PauseMenu


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_save_data()
	_build_transition_overlay()
	_build_toast_overlay()
	_build_pause_menu()


func _unhandled_input(event: InputEvent) -> void:
	if _is_transitioning:
		if _card_container != null and _card_container.visible:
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
	toast_requested.emit(message, duration)
	_show_toast(message, duration)


func set_reduce_screen_shake(enabled: bool) -> void:
	reduce_screen_shake = enabled
	screen_shake_preference_changed.emit(enabled)
	save_game_data()

func get_level_title_card(scene_path: String) -> Dictionary:
	return LEVEL_TITLE_CARDS.get(_resolve_scene_path(scene_path), {})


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
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 100
	_fade_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_fade_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.color = Color(VOID_BLACK.r, VOID_BLACK.g, VOID_BLACK.b, 0.0)
	_fade_rect.visible = false
	_fade_layer.add_child(_fade_rect)

	_card_container = CenterContainer.new()
	_card_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_container.visible = false
	_card_container.modulate.a = 0.0
	_fade_layer.add_child(_card_container)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 10)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_container.add_child(vbox)

	_card_kicker_label = Label.new()
	_card_kicker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_kicker_label.add_theme_font_size_override("font_size", 14)
	_card_kicker_label.add_theme_color_override("font_color", AMBER_ACCENT)
	vbox.add_child(_card_kicker_label)

	var line_holder := CenterContainer.new()
	line_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(line_holder)

	_card_accent_line = ColorRect.new()
	_card_accent_line.custom_minimum_size = Vector2(220.0, 2.0)
	_card_accent_line.color = AMBER_ACCENT
	_card_accent_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line_holder.add_child(_card_accent_line)

	_card_title_label = Label.new()
	_card_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_title_label.add_theme_font_size_override("font_size", 26)
	_card_title_label.add_theme_color_override("font_color", Color(0.92, 0.94, 0.97, 1.0))
	vbox.add_child(_card_title_label)


func _build_toast_overlay() -> void:
	_toast_layer = CanvasLayer.new()
	_toast_layer.layer = 90
	_toast_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_toast_layer)

	var anchor := Control.new()
	anchor.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	anchor.offset_top = -112.0
	anchor.offset_bottom = -24.0
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_layer.add_child(anchor)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(center)

	_toast_panel = PanelContainer.new()
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.visible = false
	_toast_panel.modulate.a = 0.0

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0352941, 0.0431373, 0.054902, 0.90)
	style.border_color = Color(0.784, 0.616, 0.329, 0.65)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	_toast_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.custom_minimum_size = Vector2(420.0, 0.0)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.add_theme_color_override("font_color", Color(0.831373, 0.843137, 0.866667, 1.0))
	_toast_label.add_theme_font_size_override("font_size", 15)
	_toast_panel.add_child(_toast_label)


func _show_toast(message: String, duration: float) -> void:
	if _toast_panel == null or _toast_label == null or message.strip_edges().is_empty():
		return
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()

	_toast_label.text = message
	_toast_panel.visible = true
	_toast_panel.modulate.a = 0.0

	_toast_tween = create_tween()
	_toast_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.16).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_interval(maxf(duration, 0.5))
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.35).set_ease(Tween.EASE_IN)
	_toast_tween.tween_callback(func() -> void:
		if is_instance_valid(_toast_panel):
			_toast_panel.visible = false
	)


func _hide_toast_immediately() -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	if _toast_panel != null:
		_toast_panel.visible = false
		_toast_panel.modulate.a = 0.0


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
	close_pause_menu(false)
	_hide_toast_immediately()
	get_tree().paused = false
	_fade_rect.visible = true
	_fade_rect.color = Color(VOID_BLACK.r, VOID_BLACK.g, VOID_BLACK.b, 0.0)

	var fade_out := create_tween()
	fade_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_out.tween_property(_fade_rect, "color:a", 1.0, maxf(fade_out_duration, 0.12)).set_ease(Tween.EASE_IN_OUT)
	await fade_out.finished

	if not is_inside_tree():
		return

	if not target_scene_path.is_empty():
		_record_level_progress(target_scene_path)

	var music_mgr := get_node_or_null("/root/MusicManager")
	if music_mgr != null and not target_scene_path.is_empty():
		music_mgr.call(&"play_for_scene", target_scene_path, 1.15)

	change_call.call()
	await get_tree().process_frame

	if not card_data.is_empty() and _card_container != null:
		await _play_title_card(card_data)

	if not is_inside_tree():
		return

	var fade_in := create_tween()
	fade_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_in.tween_property(_fade_rect, "color:a", 0.0, 0.32).set_ease(Tween.EASE_IN_OUT)
	await fade_in.finished

	_fade_rect.visible = false
	_is_transitioning = false


func _play_title_card(card_data: Dictionary) -> void:
	var accent: Color = card_data.get("accent", AMBER_ACCENT)
	var hold_duration: float = float(card_data.get("hold", 1.45))

	_card_kicker_label.text = String(card_data.get("kicker", ""))
	_card_kicker_label.add_theme_color_override("font_color", accent)
	_card_accent_line.color = Color(accent.r, accent.g, accent.b, 0.72)
	_card_title_label.text = String(card_data.get("title", ""))

	_card_container.visible = true
	_card_container.modulate.a = 0.0
	_skip_card_requested = false

	var card_in := create_tween()
	card_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	card_in.tween_property(_card_container, "modulate:a", 1.0, 0.28).set_ease(Tween.EASE_OUT)
	await card_in.finished

	var elapsed := 0.0
	while elapsed < hold_duration and is_inside_tree():
		if _skip_card_requested and elapsed >= 0.35:
			break
		await get_tree().process_frame
		elapsed += get_process_delta_time()

	if not is_inside_tree():
		return

	var card_out := create_tween()
	card_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	card_out.tween_property(_card_container, "modulate:a", 0.0, 0.25).set_ease(Tween.EASE_IN)
	await card_out.finished
	_card_container.visible = false
