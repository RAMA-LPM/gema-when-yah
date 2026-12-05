# Panduan Membuat Autoload `GameManager` (Versi Visual `.tscn`) di Godot 4.6

Panduan lengkap membuat **Autoload `GameManager`** secara visual di Godot Editor (`res://scenes/autoload/game_manager.tscn`), sehingga kamu bisa mendesain langsung **Title Card antar-level** dan **Toast Terminal** lewat Viewport & Inspector!

> **Catatan Keamanan Proyek:** Karena `GameManager` dipakai oleh banyak script lain (`MC`, `PortalGate`, `Terminal`, `Checkpoint`, `HomeScreen`, `EndingScreen`, `CreditsScreen`), ikuti urutan ini **tanpa menghapus `game_manager.gd` di awal** agar proyek tetap jalan sambil kamu menyusun scene-nya. Di Langkah 4 nanti kamu tinggal mengganti entri Autoload dari `.gd` ke `.tscn`.

---

## Langkah 1 — Buat Scene & Susunan Node `GameManager`

1. Klik **`Scene → New Scene`** (`Ctrl+N`).
2. Pilih **`Other Node` → `Node`** → klik **Create**, lalu ubah namanya menjadi **`GameManager`**.
3. Di Inspector **`GameManager`**, bagian **`Process → Mode`**: ubah ke **`Always`**.

Sekarang buat **2 lapisan UI (`CanvasLayer`)** di bawah `GameManager`:

### A. Lapisan Transisi & Title Card (`FadeLayer`)
1. Klik kanan `GameManager` → **`Add Child Node...`** → pilih **`CanvasLayer`** → beri nama **`FadeLayer`**.
   * Di Inspector `FadeLayer`: atur **`Layer`** = **`100`**, **`Process → Mode`** = **`Always`**.
2. Klik kanan `FadeLayer` → tambah **`ColorRect`** → beri nama **`FadeRect`**:
   * Di toolbar atas Viewport, klik ikon **Anchor Preset** (kotak hijau/putih) → pilih **`Full Rect`**.
   * Di Inspector: **`Color`** = `#090b0e` dengan Alpha **`0`** (`0.035, 0.043, 0.055, 0.0`), **`Mouse → Filter`** = **`Ignore`**, dan **`Visibility → Visible`** = **Uncheck (`Off`)**.
3. Klik kanan `FadeLayer` → tambah **`CenterContainer`** → beri nama **`CardContainer`**:
   * Atur **Anchor Preset** = **`Full Rect`**, **`Mouse → Filter`** = **`Ignore`**, **`Visibility → Visible`** = **Uncheck (`Off`)**.
4. Klik kanan `CardContainer` → tambah **`VBoxContainer`** → beri nama **`VBoxContainer`**:
   * Di Inspector **`Theme Overrides → Constants → Separation`**: isi **`10`**, **`Alignment`** = **`Center`**, **`Mouse → Filter`** = **`Ignore`**.
5. Di dalam `VBoxContainer`, tambahkan **3 node berikut berurutan dari atas ke bawah**:
   * **Node 1 — `Label`** → beri nama **`KickerLabel`**:
     * `Text` = `// INISIALISASI SIKLUS BARU...`
     * `Horizontal Alignment` = `Center`
     * `Theme Overrides → Font Sizes → Font Size` = `14`
     * `Theme Overrides → Colors → Font Color` = `#c89d54` *(amber)*
   * **Node 2 — `CenterContainer`** → beri nama **`AccentLineHolder`** (`Mouse → Filter` = `Ignore`):
     * Di dalam `AccentLineHolder`, tambah **`ColorRect`** → beri nama **`AccentLine`**:
       * `Layout → Custom Minimum Size` = **`(220, 2)`**
       * `Color` = `#c89d54`
       * `Mouse → Filter` = `Ignore`
   * **Node 3 — `Label`** → beri nama **`TitleLabel`**:
     * `Text` = `SEKTOR 01  —  PENGORBANAN PERTAMA`
     * `Horizontal Alignment` = `Center`
     * `Theme Overrides → Font Sizes → Font Size` = `26`
     * `Theme Overrides → Colors → Font Color` = `#ebeff7`
     * *(Opsional)* Kamu bebas mengatur **Font kustom** lewat `Theme Overrides → Fonts → Font`!

### B. Lapisan Toast Log Terminal (`ToastLayer`)
1. Klik kanan `GameManager` → tambah **`CanvasLayer`** → beri nama **`ToastLayer`**.
   * Di Inspector `ToastLayer`: **`Layer`** = **`90`**, **`Process → Mode`** = **`Always`**.
2. Klik kanan `ToastLayer` → tambah **`Control`** → beri nama **`ToastAnchor`**:
   * Atur **Anchor Preset** = **`Bottom Wide`**.
   * Di Inspector **`Layout → Transform / Anchor Offsets`**: **`Top`** = **`-112`**, **`Bottom`** = **`-24`**, **`Mouse → Filter`** = **`Ignore`**.
3. Klik kanan `ToastAnchor` → tambah **`CenterContainer`** (`Full Rect`, `Mouse → Filter` = `Ignore`).
4. Di dalam `CenterContainer`, tambah **`PanelContainer`** → beri nama **`ToastPanel`**:
   * **`Mouse → Filter`** = **`Ignore`**, **`Visibility → Visible`** = **Uncheck (`Off`)**.
   * *(Style kotak bisa diatur di Inspector `Theme Overrides → Styles → Panel → New StyleBoxFlat`, atau biarkan script mengaturnya otomatis saat game berjalan).*
5. Di dalam `ToastPanel`, tambah **`Label`** → beri nama **`ToastLabel`**:
   * `Layout → Custom Minimum Size` = **`(420, 0)`**
   * `Horizontal Alignment` = `Center`
   * `Autowrap Mode` = **`Word (Smart)`**
   * `Theme Overrides → Font Sizes → Font Size` = `15`

### Cek Struktur Final di Panel Scene
```text
GameManager (Node)
├── FadeLayer (CanvasLayer, layer=100)
│   ├── FadeRect (ColorRect)
│   └── CardContainer (CenterContainer)
│       └── VBoxContainer (VBoxContainer)
│           ├── KickerLabel (Label)
│           ├── AccentLineHolder (CenterContainer)
│           │   └── AccentLine (ColorRect)
│           └── TitleLabel (Label)
└── ToastLayer (CanvasLayer, layer=90)
    └── ToastAnchor (Control)
        └── CenterContainer (CenterContainer)
            └── ToastPanel (PanelContainer)
                └── ToastLabel (Label)
```

---

## Langkah 2 — Simpan Scene
Tekan **`Ctrl+S`** dan simpan sebagai:
**`res://scenes/autoload/game_manager.tscn`**

---

## Langkah 3 — Pasang & Perbarui Script `game_manager.gd`

1. Klik node paling atas **`GameManager`**.
2. Di Inspector paling bawah bagian **`Script`**, *drag-and-drop* **`res://scripts/autoload/game_manager.gd`** ke kolom Script *(atau klik **Load**)*.
3. Buka `res://scripts/autoload/game_manager.gd`, lalu ganti isinya dengan versi `@onready` ini agar terhubung ke node visual yang barusan kamu buat (sekaligus menjaga kompatibilitas dengan `PortalGate`, `MC`, `EndingScreen`, `CreditsScreen`, dan `test_runner.gd`):

```gdscript
extends Node
## Campaign manager (versi visual .tscn) yang menangani reset level (R),
## transisi Title Card antar-sektor, Toast log terminal, statistik run, dan koordinasi MusicManager.

signal echo_stats_changed(active_echoes: int, max_echoes: int, cycle_count: int)
signal toast_requested(message: String, duration: float)
signal screen_shake_preference_changed(reduced: bool)
signal ending_triggered(ending_id: StringName)

const HOME_SCENE_PATH := "res://scenes/ui/home_screen.tscn"
const ENDING_SCENE_PATH := "res://scenes/ui/ending_screen.tscn"
const CREDITS_SCENE_PATH := "res://scenes/ui/credits_screen.tscn"
const VOID_BLACK := Color(0.0352941, 0.0431373, 0.054902, 1.0)
const AMBER_ACCENT := Color(0.784, 0.616, 0.329, 1.0)
const CYAN_ACCENT := Color(0.35, 0.90, 0.95, 1.0)

const NON_GAMEPLAY_SCENES := [
	HOME_SCENE_PATH,
	ENDING_SCENE_PATH,
	CREDITS_SCENE_PATH,
]

const LEVEL_TITLE_CARDS := {
	"res://scenes/levels/level_01.tscn": {
		"kicker": "// INISIALISASI SIKLUS BARU...",
		"title": "SEKTOR 01  —  PENGORBANAN PERTAMA",
		"accent": AMBER_ACCENT,
		"hold": 1.65,
	},
	"res://scenes/levels/level_02.tscn": {
		"kicker": "// SIKLUS TERSIMPAN  //  SEKTOR 02",
		"title": "DUA KEHIDUPAN",
		"accent": AMBER_ACCENT,
		"hold": 1.45,
	},
	"res://scenes/levels/level_03.tscn": {
		"kicker": "// SIKLUS TERSIMPAN  //  SEKTOR 03",
		"title": "PENGALIH PERHATIAN",
		"accent": AMBER_ACCENT,
		"hold": 1.45,
	},
	"res://scenes/levels/level_04.tscn": {
		"kicker": "// SIKLUS TERSIMPAN  //  SEKTOR 04",
		"title": "RUANG TANPA JALAN KELUAR",
		"accent": AMBER_ACCENT,
		"hold": 1.45,
	},
	"res://scenes/levels/level5.tscn": {
		"kicker": "// PERINGATAN  //  MEMASUKI SEKTOR FINAL",
		"title": "RUANG INTI ECHO",
		"accent": CYAN_ACCENT,
		"hold": 1.75,
	},
}

@onready var _fade_rect: ColorRect = $FadeLayer/FadeRect
@onready var _card_container: CenterContainer = $FadeLayer/CardContainer
@onready var _card_kicker_label: Label = $FadeLayer/CardContainer/VBoxContainer/KickerLabel
@onready var _card_accent_line: ColorRect = $FadeLayer/CardContainer/VBoxContainer/AccentLineHolder/AccentLine
@onready var _card_title_label: Label = $FadeLayer/CardContainer/VBoxContainer/TitleLabel
@onready var _toast_panel: PanelContainer = $ToastLayer/ToastAnchor/CenterContainer/ToastPanel
@onready var _toast_label: Label = $ToastLayer/ToastAnchor/CenterContainer/ToastPanel/ToastLabel

var total_echoes_created: int = 0
var total_deaths: int = 0
var level_cycles: int = 0
var reduce_screen_shake: bool = false
var last_ending_id: StringName = &""

var _is_transitioning: bool = false
var _skip_card_requested: bool = false
var _toast_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _fade_rect != null:
		_fade_rect.visible = false
		_fade_rect.color = Color(VOID_BLACK.r, VOID_BLACK.g, VOID_BLACK.b, 0.0)
	if _card_container != null:
		_card_container.visible = false
		_card_container.modulate.a = 0.0
	_ensure_toast_style()


func _unhandled_input(event: InputEvent) -> void:
	if _is_transitioning:
		if _card_container != null and _card_container.visible:
			if event.is_action_pressed(&"ui_accept") or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed):
				_skip_card_requested = true
				get_viewport().set_input_as_handled()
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


func start_new_campaign(first_level_path: String) -> void:
	reset_run_stats()
	transition_to_scene(first_level_path, true)


func trigger_ending(ending: StringName, target_scene_path: String = ENDING_SCENE_PATH) -> void:
	last_ending_id = ending
	ending_triggered.emit(ending)
	var dest := target_scene_path if not target_scene_path.is_empty() else ENDING_SCENE_PATH
	transition_to_scene(dest, false, 0.55)


func restart_current_level() -> void:
	if not _is_in_gameplay_scene():
		return
	var current_scene := get_tree().current_scene
	if current_scene == null or current_scene.scene_file_path.is_empty():
		return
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


func _ensure_toast_style() -> void:
	if _toast_panel == null:
		return
	_toast_panel.visible = false
	_toast_panel.modulate.a = 0.0
	if not _toast_panel.has_theme_stylebox_override("panel"):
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
	if _toast_label != null and not _toast_label.has_theme_color_override("font_color"):
		_toast_label.add_theme_color_override("font_color", Color(0.831373, 0.843137, 0.866667, 1.0))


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


func _run_fade_transition(change_call: Callable, target_scene_path: String = "", card_data: Dictionary = {}, fade_out_duration: float = 0.24) -> void:
	_is_transitioning = true
	_skip_card_requested = false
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
```

4. Tekan **`Ctrl+S`** di script dan di **`game_manager.tscn`**.

---

## Langkah 4 — Ganti Autoload dari `.gd` ke `.tscn`

1. Buka **`Project → Project Settings... → Globals → Autoload`**.
2. Pada baris **`GameManager`** lama (yang masih mengarah ke `res://scripts/autoload/game_manager.gd`), klik **ikon tempat sampah** di ujung kanan untuk melepas entri lama.
3. Di bagian atas, isi **Path** dengan **`res://scenes/autoload/game_manager.tscn`** dan **Node Name** = **`GameManager`**.
4. Klik **`+ Add`** → pastikan **`Enable`** aktif → klik **Close**.

---

## Langkah 5 — Uji Coba & Edit Tampilan Sesuka Hati

* Jalankan game (`F5`) → klik **Mulai** → Title Card yang muncul sekarang langsung berasal dari **`game_manager.tscn`**.
* Untuk mengubah posisi, ukuran font, atau menambah background/logo pada Title Card, cukup buka **`game_manager.tscn`** di Godot Editor, nyalakan mata (visibility) pada `FadeRect` + `CardContainer` sementara saat mengedit, lalu **matikan lagi visibility-nya (`Visible = Off`) sebelum `Ctrl+S` dan menjalankan game**.
