class_name PauseMenu
extends CanvasLayer
## Menu Pause global saat pemain menekan Esc (ui_cancel) di dalam level gameplay.
## Menyediakan aksi Lanjutkan, Ulangi Level, opsi aksesibilitas/audio, dan Kembali ke Menu.

signal resumed
signal restart_requested
signal main_menu_requested

const DEFAULT_HOVER_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/07_UI_Menus_Clicks/ui_click_hover_01.wav")
const DEFAULT_CONFIRM_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/07_UI_Menus_Clicks/ui_click_select_01.wav")
const DEFAULT_BACK_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/07_UI_Menus_Clicks/ui_click_back_01.wav")

@onready var root_control: Control = $Root
@onready var backdrop: ColorRect = $Root/Backdrop
@onready var panel: PanelContainer = $Root/CenterContainer/Panel
@onready var btn_resume: Button = $Root/CenterContainer/Panel/Margin/VBox/BtnResume
@onready var btn_restart: Button = $Root/CenterContainer/Panel/Margin/VBox/BtnRestart
@onready var chk_reduce_shake: CheckButton = $Root/CenterContainer/Panel/Margin/VBox/OptionsBox/ChkReduceShake
@onready var chk_mute_bgm: CheckButton = $Root/CenterContainer/Panel/Margin/VBox/OptionsBox/ChkMuteBgm
@onready var btn_main_menu: Button = $Root/CenterContainer/Panel/Margin/VBox/BtnMainMenu

var _is_open: bool = false
var _fade_tween: Tween


func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	if root_control != null:
		root_control.modulate.a = 0.0

	btn_resume.pressed.connect(_on_resume_pressed)
	btn_restart.pressed.connect(_on_restart_pressed)
	btn_main_menu.pressed.connect(_on_main_menu_pressed)
	chk_reduce_shake.toggled.connect(_on_reduce_shake_toggled)
	chk_mute_bgm.toggled.connect(_on_mute_bgm_toggled)

	for ctrl in [btn_resume, btn_restart, chk_reduce_shake, chk_mute_bgm, btn_main_menu]:
		ctrl.mouse_entered.connect(_play_hover_sfx)

	_sync_option_states()


func is_open() -> bool:
	return _is_open


func open_menu() -> void:
	if _is_open:
		return
	_is_open = true
	_sync_option_states()
	visible = true
	if is_inside_tree():
		get_tree().paused = true
		EchoEffects.play_ui_sfx(self, DEFAULT_CONFIRM_SFX, -8.0, 0.96)

	_kill_tween()
	if root_control != null and is_inside_tree():
		root_control.modulate.a = 0.0
		_fade_tween = create_tween()
		_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_fade_tween.tween_property(root_control, "modulate:a", 1.0, 0.14).set_ease(Tween.EASE_OUT)

	btn_resume.call_deferred(&"grab_focus")


func close_menu(play_sfx: bool = true) -> void:
	if not _is_open:
		return
	_is_open = false
	if is_inside_tree():
		get_tree().paused = false
		if play_sfx:
			EchoEffects.play_ui_sfx(self, DEFAULT_BACK_SFX, -8.0, 1.0)

	_kill_tween()
	visible = false
	if root_control != null:
		root_control.modulate.a = 0.0


func _sync_option_states() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		chk_reduce_shake.set_pressed_no_signal(bool(gm.get(&"reduce_screen_shake")))
	var bgm_idx := AudioServer.get_bus_index(&"BGM")
	if bgm_idx != -1:
		chk_mute_bgm.set_pressed_no_signal(AudioServer.is_bus_mute(bgm_idx))
	else:
		chk_mute_bgm.set_pressed_no_signal(AudioServer.is_bus_mute(0))


func _on_resume_pressed() -> void:
	close_menu(true)
	resumed.emit()


func _on_restart_pressed() -> void:
	if is_inside_tree():
		EchoEffects.play_ui_sfx(self, DEFAULT_CONFIRM_SFX, -6.0, 1.0)
	close_menu(false)
	restart_requested.emit()


func _on_main_menu_pressed() -> void:
	if is_inside_tree():
		EchoEffects.play_ui_sfx(self, DEFAULT_CONFIRM_SFX, -6.0, 0.94)
	close_menu(false)
	main_menu_requested.emit()


func _on_reduce_shake_toggled(toggled_on: bool) -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.call(&"set_reduce_screen_shake", toggled_on)
	if is_inside_tree():
		EchoEffects.play_ui_sfx(self, DEFAULT_HOVER_SFX, -9.0, 1.04)


func _on_mute_bgm_toggled(toggled_on: bool) -> void:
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

func _play_hover_sfx() -> void:
	if _is_open and is_inside_tree():
		EchoEffects.play_ui_sfx(self, DEFAULT_HOVER_SFX, -12.0, randf_range(0.97, 1.03))


func _kill_tween() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null
