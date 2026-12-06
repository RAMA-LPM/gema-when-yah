class_name HomeScreen
extends Control
## Pengontrol utama halaman HomeScreen GEMA:
## - Mengatur skala layout Figma (1600x900) agar responsif di semua ukuran jendela
## - Menjalankan animasi intro (pembuka) dan animasi idle (looping)
## - Menangani navigasi menu ("Mulai" dan "Keluar") via keyboard & mouse

# Konstanta ukuran desain asli di Figma dan warna teks menu
const DESIGN_SIZE := Vector2(1600.0, 900.0)
const MENU_REST_Y := 708.0
const COLOR_TEXT_ACTIVE := Color(0.95, 0.96, 0.98, 1.0) # Putih terang saat dipilih
const COLOR_TEXT_IDLE := Color(0.62, 0.65, 0.70, 0.85)  # Abu-abu redup saat tidak dipilih
const FOCUS_OFFSET_X := 36.0 # Jarak horizontal titik indikator dari sisi kiri teks tombol
const DEFAULT_MENU_FONT := preload("res://assets/upheavtt.ttf")
const DEFAULT_HOVER_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/07_UI_Menus_Clicks/ui_click_hover_01.wav")
const DEFAULT_CONFIRM_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/07_UI_Menus_Clicks/ui_click_select_01.wav")

# Bisa diubah langsung lewat Inspector di Godot Editor
@export_file("*.tscn") var game_scene_path: String = "res://scenes/levels/level_tutorial.tscn"
@export_file("*.tscn") var tutorial_scene_path: String = "res://scenes/levels/level_tutorial.tscn"
@export var menu_font: Font = DEFAULT_MENU_FONT # Font utama menu (default Upheaval TT)
@export var glitch_interval_min: float = 2.2
@export var glitch_interval_max: float = 4.5

@export_group("Audio")
@export var ui_hover_sfx: AudioStream = DEFAULT_HOVER_SFX
@export var ui_confirm_sfx: AudioStream = DEFAULT_CONFIRM_SFX
@export var logo_glitch_sfx: AudioStream
@export_range(-40.0, 6.0, 0.5) var logo_glitch_volume_db: float = -12.0

# Referensi node-node UI yang ada di scene home_screen.tscn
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
@onready var menu_ui: VBoxContainer = $Stage/MenuUI
@onready var btn_lanjutkan: Button = $Stage/MenuUI/BtnLanjutkan
@onready var btn_mulai: Button = $Stage/MenuUI/BtnMulai
@onready var btn_tutorial: Button = $Stage/MenuUI/BtnTutorial
@onready var btn_keluar: Button = $Stage/MenuUI/BtnKeluar
@onready var focus_indicator: Control = $Stage/MenuFocusIndicator
@onready var transition_overlay: ColorRect = $TransitionOverlay

# State internal menu dan animasi
var _buttons: Array[Button] = []
var _selected_index: int = 0 # Index tombol aktif dalam _buttons
var _menu_rest_y: float = MENU_REST_Y
var _is_transitioning: bool = false # Mengunci input saat sedang pindah scene / keluar
var _indicator_tween: Tween
var _glitch_base_x: Array[float] = [] # Posisi X asli tiap potongan glitch
var _glitch_timer: float = 1.2 # Hitung mundur menuju kedipan glitch berikutnya


# Dipanggil Godot 1 kali saat scene selesai dimuat ke Scene Tree
func _ready() -> void:
	var gm := get_node_or_null("/root/GameManager")
	var can_continue := gm != null and bool(gm.call(&"has_saved_progress"))
	if btn_lanjutkan != null:
		btn_lanjutkan.visible = can_continue
	_buttons.clear()
	if can_continue and btn_lanjutkan != null:
		_buttons.append(btn_lanjutkan)
	_buttons.append(btn_mulai)
	if btn_tutorial != null:
		_buttons.append(btn_tutorial)
	_buttons.append(btn_keluar)
	_menu_rest_y = menu_ui.position.y if can_continue else MENU_REST_Y

	# Simpan posisi X awal dari keempat bar pemotong logo agar bisa kembali ke posisi semula
	for cut in glitch_cuts:
		_glitch_base_x.append(cut.position.x)

	# Skala ulang Stage setiap ukuran jendela berubah
	resized.connect(_update_stage_scale)
	_update_stage_scale()

	_setup_menu_typography()
	_setup_menu_signals()
	_prepare_intro_state()

	# call_deferred menunggu layout VBoxContainer selesai dihitung sebelum menaruh titik indikator
	call_deferred("_snap_indicator_to", _selected_index, false)
	_play_intro_sequence()


# Dipanggil setiap frame; delta = durasi antar-frame dalam detik
func _process(delta: float) -> void:
	if _is_transitioning:
		return

	# Kurangi timer; jika habis, picu kedipan glitch kecil pada logo GEMA lalu acak timer lagi
	_glitch_timer -= delta
	if _glitch_timer <= 0.0:
		_glitch_timer = randf_range(glitch_interval_min, glitch_interval_max)
		_play_subtle_glitch_pulse()


# Menangkap input keyboard yang belum ditangani UI lain
func _unhandled_input(event: InputEvent) -> void:
	if _is_transitioning:
		return

	# Navigasi ke atas (Panah Atas / W), pakai modulo (%) agar berputar dari atas ke bawah
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"move_up"):
		_select_index((_selected_index - 1 + _buttons.size()) % _buttons.size())
		get_viewport().set_input_as_handled()
	# Navigasi ke bawah (Panah Bawah / S)
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"move_down"):
		_select_index((_selected_index + 1) % _buttons.size())
		get_viewport().set_input_as_handled()
	# Tekan Enter / Space untuk memilih tombol yang aktif
	elif event.is_action_pressed(&"ui_accept"):
		_activate_selected()
		get_viewport().set_input_as_handled()


# Menskalakan container Stage (1600x900) agar pas dan tetap di tengah layar apa pun resolusinya
func _update_stage_scale() -> void:
	if stage == null:
		return
	var scale_factor := minf(size.x / DESIGN_SIZE.x, size.y / DESIGN_SIZE.y)
	stage.scale = Vector2.ONE * scale_factor
	stage.position = (size - DESIGN_SIZE * scale_factor) * 0.5


# Mengatur font tombol menu (spacing antar-huruf 3 px dan ukuran 24 px)
func _setup_menu_typography() -> void:
	var font_var := FontVariation.new()
	font_var.base_font = menu_font if menu_font != null else DEFAULT_MENU_FONT
	font_var.spacing_glyph = 2
	for btn in [btn_lanjutkan, btn_mulai, btn_tutorial, btn_keluar]:
		if btn != null:
			btn.add_theme_font_override("font", font_var)
			btn.add_theme_font_size_override("font_size", 32)


# Menghubungkan sinyal mouse hover, fokus keyboard, dan klik pada tombol menu
func _setup_menu_signals() -> void:
	for i in range(_buttons.size()):
		var btn := _buttons[i]
		# bind(i) meneruskan nomor index tombol ke _select_index
		btn.mouse_entered.connect(_select_index.bind(i))
		btn.focus_entered.connect(_select_index.bind(i))

	if btn_lanjutkan != null:
		btn_lanjutkan.pressed.connect(_on_lanjutkan_pressed)
	btn_mulai.pressed.connect(_on_mulai_pressed)
	if btn_tutorial != null:
		btn_tutorial.pressed.connect(_on_tutorial_pressed)
	btn_keluar.pressed.connect(_on_keluar_pressed)


# Menyiapkan kondisi awal (tersembunyi & bergeser sedikit) sebelum animasi intro dimulai
func _prepare_intro_state() -> void:
	bg_spotlight_glow.modulate.a = 0.0
	_set_grid_intro_alpha(0.0)

	logo_main.modulate.a = 0.0
	logo_echo_1.modulate.a = 0.0
	logo_echo_2.modulate.a = 0.0
	logo_echo_1.position.y = 26.0
	logo_echo_2.position.y = 68.0
	_set_logo_glitch_amount(0.0)

	echo_trace_layer.trace_progress = 0.0
	echo_trace_layer.node_reveal = 0.0

	menu_ui.modulate.a = 0.0
	menu_ui.position.y = _menu_rest_y + 12.0
	focus_indicator.modulate.a = 0.0

	transition_overlay.color = Color(0.035, 0.043, 0.055, 1.0)
	transition_overlay.visible = true


# Menjalankan rangkaian animasi pembuka menggunakan Tween secara paralel
func _play_intro_sequence() -> void:
	var intro := create_tween().set_parallel(true)

	# 1. Layar fade-in dari gelap, lalu spotlight dan grid lantai muncul perlahan
	intro.tween_property(transition_overlay, "color:a", 0.0, 0.55).set_ease(Tween.EASE_OUT)
	intro.tween_property(bg_spotlight_glow, "modulate:a", 1.0, 1.1).set_ease(Tween.EASE_OUT)
	intro.tween_method(_set_grid_intro_alpha, 0.0, 1.0, 1.1).set_ease(Tween.EASE_OUT)

	# 2. Logo utama muncul, disusul dua bayangan gema yang turun ke posisinya
	intro.tween_property(logo_main, "modulate:a", 1.0, 0.65).set_delay(0.15).set_ease(Tween.EASE_OUT)
	intro.tween_property(logo_echo_1, "modulate:a", 0.35, 0.7).set_delay(0.32).set_ease(Tween.EASE_OUT)
	intro.tween_property(logo_echo_1, "position:y", 44.0, 0.75).set_delay(0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	intro.tween_property(logo_echo_2, "modulate:a", 0.14, 0.75).set_delay(0.46).set_ease(Tween.EASE_OUT)
	intro.tween_property(logo_echo_2, "position:y", 96.0, 0.8).set_delay(0.46).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	# 3. Garis putus-putus digambar dari kiri ke kanan, lalu kotak amber menyala
	intro.tween_property(echo_trace_layer, "trace_progress", 1.0, 1.05).set_delay(0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	intro.tween_property(echo_trace_layer, "node_reveal", 1.0, 0.45).set_delay(1.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# 4. Tombol menu naik perlahan & titik fokus muncul
	intro.tween_property(menu_ui, "modulate:a", 1.0, 0.55).set_delay(0.75).set_ease(Tween.EASE_OUT)
	intro.tween_property(menu_ui, "position:y", _menu_rest_y, 0.55).set_delay(0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	intro.tween_property(focus_indicator, "modulate:a", 1.0, 0.45).set_delay(0.95).set_ease(Tween.EASE_OUT)

	intro.finished.connect(_on_intro_finished)


# Dipanggil otomatis saat seluruh animasi intro selesai
func _on_intro_finished() -> void:
	transition_overlay.visible = false
	echo_trace_layer.spawn_echo_ring(1.0)
	_snap_indicator_to(_selected_index, false)
	_start_idle_echo_loops()
	_play_subtle_glitch_pulse()


# Menyalakan animasi looping (bernapas pelan) untuk bayangan logo dan cahaya latar
func _start_idle_echo_loops() -> void:
	# Bayangan gema 1 berkedip lembut (alpha 0.24 <-> 0.42)
	var echo1_loop := create_tween().set_loops()
	echo1_loop.tween_property(logo_echo_1, "modulate:a", 0.24, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	echo1_loop.tween_property(logo_echo_1, "modulate:a", 0.42, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# Bayangan gema 2 naik-turun tipis (posisi Y 101 <-> 94)
	var echo2_loop := create_tween().set_loops()
	echo2_loop.tween_property(logo_echo_2, "position:y", 101.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	echo2_loop.tween_property(logo_echo_2, "position:y", 94.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# Cahaya spotlight di lantai berdenyut perlahan
	var glow_loop := create_tween().set_loops()
	glow_loop.tween_property(bg_spotlight_glow, "modulate:a", 0.82, 3.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	glow_loop.tween_property(bg_spotlight_glow, "modulate:a", 1.0, 3.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# Memicu glitch sesaat pada shader LogoMain serta menggeser potongan GlitchCut dan Echo1
func _play_subtle_glitch_pulse() -> void:
	if logo_glitch_sfx != null:
		EchoEffects.play_ui_sfx(self, logo_glitch_sfx, logo_glitch_volume_db, randf_range(0.92, 1.08))

	var idx := randi() % glitch_cuts.size()
	var cut := glitch_cuts[idx]
	var base_x := _glitch_base_x[idx]
	var offset := randf_range(-7.0, 7.0)

	var t := create_tween()
	t.tween_method(_set_logo_glitch_amount, 0.0, 1.0, 0.05)
	t.parallel().tween_property(cut, "position:x", base_x + offset, 0.05)
	t.parallel().tween_property(logo_echo_1, "position:x", offset * 0.5, 0.05)

	t.tween_method(_set_logo_glitch_amount, 1.0, 0.35, 0.05)
	t.parallel().tween_property(cut, "position:x", base_x - offset * 0.6, 0.05)
	t.parallel().tween_property(logo_echo_1, "position:x", -offset * 0.35, 0.05)

	t.tween_method(_set_logo_glitch_amount, 0.35, 0.85, 0.04)
	t.tween_method(_set_logo_glitch_amount, 0.85, 0.0, 0.07)
	t.parallel().tween_property(cut, "position:x", base_x, 0.07)
	t.parallel().tween_property(logo_echo_1, "position:x", 0.0, 0.07)


# Memilih tombol menu berdasarkan index dan memperbarui tampilan
func _select_index(index: int) -> void:
	if _is_transitioning:
		return
	var changed := _selected_index != index
	_selected_index = index
	_update_button_visuals()
	_snap_indicator_to(index, changed)
	if changed:
		EchoEffects.play_ui_sfx(self, ui_hover_sfx, -10.0, randf_range(0.97, 1.03))


# Menerangkan teks tombol yang aktif dan meredupkan tombol lainnya
func _update_button_visuals() -> void:
	for i in range(_buttons.size()):
		var is_active := (i == _selected_index)
		var col := COLOR_TEXT_ACTIVE if is_active else COLOR_TEXT_IDLE
		_buttons[i].add_theme_color_override("font_color", col)
		_buttons[i].add_theme_color_override("font_hover_color", col)
		_buttons[i].add_theme_color_override("font_focus_color", col)


# Memindahkan titik indikator amber ke samping tombol target (langsung atau pakai animasi Tween)
func _snap_indicator_to(index: int, animate: bool) -> void:
	var target_btn := _buttons[index]
	var target_pos := Vector2(
		menu_ui.position.x + target_btn.position.x - FOCUS_OFFSET_X,
		_menu_rest_y + target_btn.position.y + target_btn.size.y * 0.5 - focus_indicator.size.y * 0.5
	)

	# Batalkan tween indikator sebelumnya jika pemain mengganti pilihan dengan cepat
	if _indicator_tween and _indicator_tween.is_valid():
		_indicator_tween.kill()

	if not animate:
		focus_indicator.position = target_pos
		_update_button_visuals()
		return

	# Geser halus titik indikator + efek membesar sesaat (scale bounce)
	_indicator_tween = create_tween().set_parallel(true)
	_indicator_tween.tween_property(focus_indicator, "position", target_pos, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_indicator_tween.tween_property(focus_indicator, "scale", Vector2(1.22, 1.22), 0.09).set_ease(Tween.EASE_OUT)
	_indicator_tween.tween_property(focus_indicator, "scale", Vector2.ONE, 0.12).set_delay(0.09).set_ease(Tween.EASE_OUT)


# Menjalankan aksi tombol sesuai menu yang sedang dipilih (dipakai saat tekan Enter/Space)
func _activate_selected() -> void:
	if _selected_index >= 0 and _selected_index < _buttons.size():
		_buttons[_selected_index].emit_signal(&"pressed")


# Aksi saat "Lanjutkan" dipilih: muat sektor terakhir yang tersimpan
func _on_lanjutkan_pressed() -> void:
	if _is_transitioning:
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		_on_mulai_pressed()
		return
	var saved_path := String(gm.call(&"get_saved_level_path"))
	if saved_path.is_empty() or not ResourceLoader.exists(saved_path):
		_on_mulai_pressed()
		return
	_launch_scene_transition(saved_path, false)


# Aksi saat "Mulai" dipilih: mulai kampanye baru dari level tutorial
func _on_mulai_pressed() -> void:
	var target_path := game_scene_path if ResourceLoader.exists(game_scene_path) else "res://scenes/levels/level_01.tscn"
	_launch_scene_transition(target_path, true)


# Aksi saat "Tutorial" dipilih: mainkan level tutorial tanpa menghapus save progres
func _on_tutorial_pressed() -> void:
	var target_path := tutorial_scene_path if ResourceLoader.exists(tutorial_scene_path) else "res://scenes/levels/level_tutorial.tscn"
	_launch_scene_transition(target_path, false)


func _launch_scene_transition(target_path: String, as_new_campaign: bool) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	EchoEffects.play_ui_sfx(self, ui_confirm_sfx, -6.0)
	echo_trace_layer.trigger_burst()

	var gm := get_node_or_null("/root/GameManager")
	if gm != null and ResourceLoader.exists(target_path):
		var delay_tw := create_tween()
		delay_tw.tween_interval(0.28)
		delay_tw.finished.connect(func() -> void:
			if as_new_campaign:
				gm.call(&"start_new_campaign", target_path)
			else:
				gm.call(&"reset_run_stats")
				gm.call(&"transition_to_scene", target_path, true)
		)
		return

	transition_overlay.visible = true
	transition_overlay.color = Color(0.035, 0.043, 0.055, 0.0)
	var fade := create_tween()
	fade.tween_property(transition_overlay, "color:a", 1.0, 0.45).set_delay(0.1).set_ease(Tween.EASE_IN_OUT)
	fade.finished.connect(func() -> void:
		if ResourceLoader.exists(target_path):
			get_tree().change_scene_to_file(target_path)
		else:
			_is_transitioning = false
			transition_overlay.visible = false
	)


# Aksi saat "Keluar" dipilih: fade-out singkat lalu tutup game
func _on_keluar_pressed() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true

	transition_overlay.visible = true
	transition_overlay.color = Color(0.035, 0.043, 0.055, 0.0)
	var fade := create_tween()
	fade.tween_property(transition_overlay, "color:a", 1.0, 0.3).set_ease(Tween.EASE_IN_OUT)
	fade.finished.connect(func() -> void:
		get_tree().quit()
	)


# Helper untuk mengubah parameter uniform 'intro_alpha' pada shader floor grid
func _set_grid_intro_alpha(value: float) -> void:
	var mat := bg_floor_grid.material as ShaderMaterial
	if mat:
		mat.set_shader_parameter("intro_alpha", value)


# Helper untuk mengubah intensitas glitch pada shader LogoMain
func _set_logo_glitch_amount(value: float) -> void:
	var mat := logo_main.material as ShaderMaterial
	if mat:
		mat.set_shader_parameter("glitch_amount", value)
