class_name EndingScreen
extends Control
## Layar Epilog Ending GEMA yang menampilkan narasi berbeda untuk Ending A ("escape")
## dan Ending B ("reboot"), lengkap dengan statistik run, sebelum lanjut ke Credits.

const DEFAULT_CONFIRM_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/07_UI_Menus_Clicks/ui_click_select_01.wav")
const CREDITS_SCENE_PATH := "res://scenes/ui/credits_screen.tscn"

const ENDING_DATA := {
	&"escape": {
		"badge": "ENDING A  //  PELARIAN",
		"title": "KELUAR DARI KEGELAPAN",
		"accent": Color(0.784, 0.616, 0.329, 1.0),
		"body": "Gerbang darurat terbuka ke udara malam yang sunyi.\nKau berhasil meninggalkan sektor inti dengan tubuh yang masih utuh—setidaknya untuk saat ini.\n\nNamun di balik dinding baja di belakangmu, mesin ECHO masih berdenyut pelan.\nDi suatu tempat dalam arsipnya, rekaman langkahmu baru saja disimpan untuk siklus berikutnya.",
	},
	&"reboot": {
		"badge": "ENDING B  //  REBOOT INTI ECHO",
		"title": "GEMA TERAKHIR PADAM",
		"accent": Color(0.32, 0.92, 0.82, 1.0),
		"body": "Tanganmu menekan tuas penghenti darurat di pusat Inti ECHO.\nLampu-lampu fasilitas padam satu per satu, dan seluruh bayangan gema dari 409 siklus sebelumnya perlahan luruh menjadi hening.\n\nJika kau memang hanyalah rekonstruksi memori terakhir, maka malam ini—akhirnya—siklus itu benar-benar selesai.",
	},
}

@export_file("*.tscn") var credits_scene_path: String = CREDITS_SCENE_PATH
@export var confirm_sfx: AudioStream = DEFAULT_CONFIRM_SFX

@onready var echo_trace_layer: EchoTraceLayer = $EchoTraceLayer
@onready var content_box: VBoxContainer = $CenterContainer/ContentBox
@onready var badge_label: Label = $CenterContainer/ContentBox/BadgeLabel
@onready var title_label: Label = $CenterContainer/ContentBox/TitleLabel
@onready var accent_line: ColorRect = $CenterContainer/ContentBox/AccentLineHolder/AccentLine
@onready var body_label: Label = $CenterContainer/ContentBox/BodyLabel
@onready var stats_panel: PanelContainer = $CenterContainer/ContentBox/StatsPanel
@onready var stats_label: Label = $CenterContainer/ContentBox/StatsPanel/StatsLabel
@onready var btn_continue: Button = $CenterContainer/ContentBox/BtnContinue
@onready var hint_label: Label = $CenterContainer/ContentBox/HintLabel

var _ending_id: StringName = &"escape"
var _can_continue: bool = false
var _is_transitioning: bool = false


func _ready() -> void:
	_resolve_ending_and_stats()
	btn_continue.pressed.connect(_go_to_credits)
	_play_reveal_animation()


func _unhandled_input(event: InputEvent) -> void:
	if _is_transitioning or not _can_continue:
		return
	if event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_to_credits()


func get_active_ending_id() -> StringName:
	return _ending_id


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
	var accent: Color = data["accent"]

	badge_label.text = String(data["badge"])
	badge_label.add_theme_color_override("font_color", accent)
	title_label.text = String(data["title"])
	accent_line.color = Color(accent.r, accent.g, accent.b, 0.85)
	body_label.text = String(data["body"])
	stats_label.text = "TOTAL GEMA DICIPTAKAN : %d      |      TOTAL KEMATIAN : %d" % [echoes_count, deaths_count]

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.068, 0.086, 0.85)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.45)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 20.0
	style.content_margin_right = 20.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 12.0
	stats_panel.add_theme_stylebox_override("panel", style)


func _play_reveal_animation() -> void:
	badge_label.modulate.a = 0.0
	title_label.modulate.a = 0.0
	accent_line.modulate.a = 0.0
	body_label.modulate.a = 0.0
	stats_panel.modulate.a = 0.0
	btn_continue.modulate.a = 0.0
	hint_label.modulate.a = 0.0

	if echo_trace_layer != null:
		echo_trace_layer.spawn_echo_ring(0.8)

	var tw := create_tween()
	tw.tween_property(badge_label, "modulate:a", 1.0, 0.55).set_delay(0.2).set_ease(Tween.EASE_OUT)
	tw.tween_property(title_label, "modulate:a", 1.0, 0.65).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(accent_line, "modulate:a", 1.0, 0.5).set_ease(Tween.EASE_OUT)
	tw.tween_property(body_label, "modulate:a", 1.0, 0.95).set_delay(0.15).set_ease(Tween.EASE_OUT)
	tw.tween_property(stats_panel, "modulate:a", 1.0, 0.6).set_delay(0.2).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_can_continue = true
		btn_continue.grab_focus()
	)
	tw.tween_property(btn_continue, "modulate:a", 1.0, 0.45).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(hint_label, "modulate:a", 0.78, 0.45).set_ease(Tween.EASE_OUT)


func _go_to_credits() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	if confirm_sfx != null:
		EchoEffects.play_ui_sfx(self, confirm_sfx, -6.0)
	if echo_trace_layer != null:
		echo_trace_layer.trigger_burst()

	var target := credits_scene_path if ResourceLoader.exists(credits_scene_path) else CREDITS_SCENE_PATH
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.call(&"transition_to_scene", target, false, 0.45)
	elif ResourceLoader.exists(target):
		get_tree().change_scene_to_file(target)
