class_name CreditsScreen
extends Control
## Layar Credits bergulir otomatis untuk tim pembuat GEMA dan kredit pemilik aset asli.
## Tahan Spasi/S/Panah Bawah untuk mempercepat scroll, atau tekan Esc / klik tombol untuk kembali ke menu.

const DEFAULT_CONFIRM_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/07_UI_Menus_Clicks/ui_click_select_01.wav")
const HOME_SCENE_PATH := "res://scenes/ui/home_screen.tscn"

@export_range(16.0, 140.0, 2.0) var scroll_speed: float = 46.0
@export_range(1.5, 6.0, 0.25) var fast_scroll_multiplier: float = 3.2
@export_range(0.5, 6.0, 0.25) var end_hold_duration: float = 2.2
@export var confirm_sfx: AudioStream = DEFAULT_CONFIRM_SFX

@onready var echo_trace_layer: EchoTraceLayer = $EchoTraceLayer
@onready var scroll_viewport: Control = $ScrollViewport
@onready var scroll_content: VBoxContainer = $ScrollViewport/ScrollContent
@onready var btn_menu: Button = $FooterBar/BtnMenu

var _is_transitioning: bool = false
var _finished_scrolling: bool = false
var _end_hold_timer: float = 0.0
var _scroll_y: float = 0.0
var _initialized: bool = false


func _ready() -> void:
	btn_menu.pressed.connect(_return_to_menu)
	resized.connect(_recenter_content_x)
	call_deferred(&"_init_scroll_position")


func _init_scroll_position() -> void:
	if scroll_viewport == null or scroll_content == null:
		return
	_recenter_content_x()
	_scroll_y = scroll_viewport.size.y + 36.0
	scroll_content.position.y = _scroll_y
	_initialized = true
	if echo_trace_layer != null:
		echo_trace_layer.spawn_echo_ring(0.7)


func _recenter_content_x() -> void:
	if scroll_viewport == null or scroll_content == null:
		return
	var content_w := maxf(scroll_content.size.x, scroll_content.custom_minimum_size.x)
	scroll_content.position.x = (scroll_viewport.size.x - content_w) * 0.5


func _process(delta: float) -> void:
	if not _initialized or _is_transitioning or scroll_content == null or scroll_viewport == null:
		return

	if _finished_scrolling:
		_end_hold_timer += delta
		if _end_hold_timer >= end_hold_duration:
			_return_to_menu()
		return

	var speed := scroll_speed
	if _is_fast_forward_held():
		speed *= fast_scroll_multiplier

	_scroll_y -= speed * delta
	scroll_content.position.y = _scroll_y

	var content_height := scroll_content.get_combined_minimum_size().y
	if _scroll_y + content_height < scroll_viewport.size.y * 0.42:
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


func _return_to_menu() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	if confirm_sfx != null:
		EchoEffects.play_ui_sfx(self, confirm_sfx, -6.0)
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.call(&"return_to_main_menu")
	elif ResourceLoader.exists(HOME_SCENE_PATH):
		get_tree().change_scene_to_file(HOME_SCENE_PATH)
