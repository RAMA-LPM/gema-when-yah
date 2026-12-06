## You can download demo splash screen here
## https://github.com/duongvituan/godot-awesome-splash
## Import a demo AweSplashScreen you like to your project.
## Drag and drop it to SplashContainer.
@icon("res://addons/awesome_splash/assets/icon/splash_container_icon.png")
@tool
extends "res://addons/awesome_splash/core/BaseSplashContainer.gd"
class_name SplashContainer


var _finished_emitted: bool = false


func _ready():
	super._ready()
	if not Engine.is_editor_hint():
		finished_all.connect(self._on_finished_all_splash_screen)
		start_play_list_screen()


# Working only for screen type AweSplashScreen and you much set
# type skip = SKIP_ONE_SCREEN_WHEN_CLICKED or SKIP_ALL_SCREEN_WHEN_CLICKED
func _skip_awe_splash_by_event(event) -> bool:
	if not event.is_pressed() or event.is_echo():
		return false
	if event is InputEventMouseButton and event.button_index == 1:
		return true
	if event is InputEventScreenTouch:
		return true
	if event.is_action(&"ui_accept") or event.is_action(&"ui_cancel"):
		return true
	return false


func _on_finished_all_splash_screen():
	if _finished_emitted:
		return
	_finished_emitted = true
	if move_to_scene != null:
		get_tree().change_scene_to_packed(move_to_scene)
	else:
		push_error("Please set move_to_scene in SplashContainer")
