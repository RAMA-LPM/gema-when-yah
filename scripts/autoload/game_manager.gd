extends Node
## Lightweight campaign manager handling quick level resets (R), fade transitions, and run stats.

signal echo_stats_changed(active_echoes: int, max_echoes: int, cycle_count: int)
signal toast_requested(message: String, duration: float)
signal screen_shake_preference_changed(reduced: bool)

const HOME_SCENE_PATH := "res://scenes/ui/home_screen.tscn"
const VOID_BLACK := Color(0.0352941, 0.0431373, 0.054902, 1.0)

var total_echoes_created: int = 0
var total_deaths: int = 0
var level_cycles: int = 0
var reduce_screen_shake: bool = false

var _is_transitioning: bool = false
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_transition_overlay()


func _unhandled_input(event: InputEvent) -> void:
	if _is_transitioning:
		return
	if event.is_action_pressed(&"reset_level") and not event.is_echo():
		if _is_in_gameplay_scene():
			get_viewport().set_input_as_handled()
			restart_current_level()


func reset_run_stats() -> void:
	total_echoes_created = 0
	total_deaths = 0
	level_cycles = 0


func restart_current_level() -> void:
	if not _is_in_gameplay_scene():
		return
	var current_scene := get_tree().current_scene
	if current_scene == null or current_scene.scene_file_path.is_empty():
		return
	level_cycles = 0
	transition_to_scene(current_scene.scene_file_path)


func transition_to_scene(scene_path: String) -> void:
	if _is_transitioning or not is_inside_tree() or scene_path.is_empty():
		return
	if not ResourceLoader.exists(scene_path):
		push_warning("GameManager: Scene not found: %s" % scene_path)
		return
	await _run_fade_transition(func() -> Error:
		return get_tree().change_scene_to_file(scene_path)
	)


func transition_to_packed(packed_scene: PackedScene) -> void:
	if _is_transitioning or not is_inside_tree() or packed_scene == null:
		return
	if not packed_scene.can_instantiate():
		return
	level_cycles = 0
	await _run_fade_transition(func() -> Error:
		return get_tree().change_scene_to_packed(packed_scene)
	)


func return_to_main_menu() -> void:
	get_tree().paused = false
	transition_to_scene(HOME_SCENE_PATH)


func register_echo_created() -> void:
	total_echoes_created += 1
	level_cycles += 1


func register_player_death() -> void:
	total_deaths += 1


func notify_echo_status(active_echoes: int, max_echoes: int) -> void:
	echo_stats_changed.emit(active_echoes, max_echoes, level_cycles)


func request_toast(message: String, duration: float = 3.2) -> void:
	toast_requested.emit(message, duration)


func set_reduce_screen_shake(enabled: bool) -> void:
	reduce_screen_shake = enabled
	screen_shake_preference_changed.emit(enabled)


func _is_in_gameplay_scene() -> bool:
	var current_scene := get_tree().current_scene
	if current_scene == null:
		return false
	return current_scene.scene_file_path != HOME_SCENE_PATH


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


func _run_fade_transition(change_call: Callable) -> void:
	_is_transitioning = true
	get_tree().paused = false
	_fade_rect.visible = true
	_fade_rect.color = Color(VOID_BLACK.r, VOID_BLACK.g, VOID_BLACK.b, 0.0)

	var fade_out := create_tween()
	fade_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_out.tween_property(_fade_rect, "color:a", 1.0, 0.22).set_ease(Tween.EASE_IN_OUT)
	await fade_out.finished

	if not is_inside_tree():
		return
	change_call.call()
	await get_tree().process_frame

	var fade_in := create_tween()
	fade_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_in.tween_property(_fade_rect, "color:a", 0.0, 0.25).set_ease(Tween.EASE_IN_OUT)
	await fade_in.finished

	_fade_rect.visible = false
	_is_transitioning = false
