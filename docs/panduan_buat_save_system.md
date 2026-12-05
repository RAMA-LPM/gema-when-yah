# Panduan Membuat Sistem Auto-Save Progress & Settings — GEMA

Panduan langkah demi langkah untuk menerapkan **Auto-Save Level Terakhir & Pengaturan** menggunakan `ConfigFile` (`user://save.cfg`) di Godot 4.6, sesuai struktur `GameManager`, `PauseMenu`, dan `HomeScreen` saat ini.

---

## Ringkasan Cara Kerja

1. **Progress Level:** Setiap kali pemain masuk ke Level 2–5, path level terakhir otomatis tersimpan ke `user://save.cfg`.
2. **Unlock Ending:** Saat menamatkan Level 5 (`"escape"` / `"reboot"`), ID ending dicatat ke file save.
3. **Settings:** Preferensi `Kurangi Guncangan Layar` dan `Bisukan Musik (BGM)` dari `PauseMenu` ikut tersimpan dan otomatis aktif saat game dibuka lagi.
4. **HomeScreen Dinamis:**
   * Jika **belum ada save** (masih baru): hanya tampil **`Mulai`** dan **`Keluar`** (desain Figma awal tetap utuh).
   * Jika **sudah pernah sampai Level 2–5**: muncul **`Lanjutkan`** di atas **`Mulai`** agar pemain bisa langsung meneruskan dari sektor terakhir (atau langsung coba ending kedua di Level 5).

> **Kenapa `user://save.cfg`?**
> Di Godot, folder `user://` otomatis diarahkan ke lokasi yang aman ditulis oleh OS (`AppData\Roaming\Godot\app_userdata\gema` di Windows, dan IndexedDB di browser jika di-export ke Web).

---

## Langkah 1 — Tambahkan Logika Save/Load di `game_manager.gd`

Buka [game_manager.gd](file:///D:/Season5/Gamedev/gema-when-yah/scripts/autoload/game_manager.gd), lalu lakukan penambahan berikut:

### 1A. Tambahkan Konstanta & Variabel Save (di bawah `NON_GAMEPLAY_SCENES` dan `last_ending_id`)

```gdscript
const SAVE_FILE_PATH := "user://save.cfg"
const LEVEL_SECTOR_ORDER := {
	"res://scenes/levels/level_01.tscn": 1,
	"res://scenes/levels/level_02.tscn": 2,
	"res://scenes/levels/level_03.tscn": 3,
	"res://scenes/levels/level_04.tscn": 4,
	"res://scenes/levels/level5.tscn": 5,
}
```

Di bagian variabel state (sekitar baris 60, tepat di bawah `var last_ending_id: StringName = &""`):

```gdscript
var saved_level_path: String = ""
var highest_sector: int = 1
var unlocked_endings: Array[String] = []
var bgm_muted: bool = false
```

### 1B. Panggil `load_save_data()` saat `_ready()`

Di dalam `func _ready()`, tambahkan `load_save_data()` di baris paling atas sebelum `_build_transition_overlay()`:

```gdscript
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_save_data()
	_build_transition_overlay()
	_build_toast_overlay()
	_build_pause_menu()
```

### 1C. Tambahkan Fungsi Save / Load / Helper

Taruh blok fungsi berikut di `game_manager.gd` (misalnya di bawah `get_ending_id()`):

```gdscript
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
```

### 1D. Hubungkan Save Otomatis ke Momen Penting

Perbarui 3 fungsi yang sudah ada di `game_manager.gd`:

1. **`trigger_ending()`** — catat ending yang terbuka lalu simpan:

```gdscript
func trigger_ending(ending: StringName, target_scene_path: String = ENDING_SCENE_PATH) -> void:
	last_ending_id = ending
	var ending_str := String(ending)
	if not ending_str.is_empty() and not (ending_str in unlocked_endings):
		unlocked_endings.append(ending_str)
	save_game_data()
	ending_triggered.emit(ending)
	var dest := target_scene_path if not target_scene_path.is_empty() else ENDING_SCENE_PATH
	transition_to_scene(dest, false, 0.55)
```

2. **`set_reduce_screen_shake()`** — simpan preferensi guncangan layar:

```gdscript
func set_reduce_screen_shake(enabled: bool) -> void:
	reduce_screen_shake = enabled
	screen_shake_preference_changed.emit(enabled)
	save_game_data()
```

3. **`_run_fade_transition()`** — catat progres setiap kali berpindah ke level (`level_01..level5`):

```gdscript
	if not target_scene_path.is_empty():
		_record_level_progress(target_scene_path)
```

*(Taruh baris tersebut tepat di atas `var music_mgr := get_node_or_null("/root/MusicManager")` di dalam `_run_fade_transition()`.)*

---

## Langkah 2 — Sinkronkan Mute BGM di `pause_menu.gd`

Buka [pause_menu.gd](file:///D:/Season5/Gamedev/gema-when-yah/scripts/ui/pause_menu.gd), lalu perbarui `_on_mute_bgm_toggled()` agar memakai `GameManager.set_bgm_muted()` sehingga langsung tersimpan ke `user://save.cfg`:

```gdscript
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
```

---

## Langkah 3 — Tambah Tombol `Lanjutkan` di `home_screen.tscn` (Lewat Godot Editor!)

1. Buka [home_screen.tscn](file:///D:/Season5/Gamedev/gema-when-yah/scenes/ui/home_screen.tscn) di Godot Editor.
2. Di panel **Scene**, buka node **`Stage → MenuUI`**.
3. Klik kanan **`BtnMulai`** → **`Duplicate`** (`Ctrl+D`), lalu ubah nama hasil duplikasinya menjadi **`BtnLanjutkan`**.
4. Seret **`BtnLanjutkan`** ke urutan paling atas di dalam `MenuUI` (sehingga urutannya: `BtnLanjutkan`, `BtnMulai`, `BtnKeluar`).
5. Klik **`BtnLanjutkan`** → di **Inspector**:
   * **`Text`**: isi **`Lanjutkan`**.
   * **`Visibility → Visible`**: matikan sementara (`Off`) — script nanti yang menyalakannya otomatis jika ada file save.
6. *(Opsional)* Klik **`MenuUI`** → naikkan sedikit **`Position Y`** dari `719` ke sekitar **`692`** (atau biarkan `719` jika jarak ke bawah layar masih lega) agar saat 3 tombol muncul tetap seimbang di tengah bawah layar.
7. Tekan **`Ctrl+S`**.

---

## Langkah 4 — Perbarui `home_screen.gd` untuk Mengaktifkan `BtnLanjutkan`

Buka [home_screen.gd](file:///D:/Season5/Gamedev/gema-when-yah/scripts/ui/home_screen.gd) dan lakukan penyesuaian berikut:

### 4A. Referensikan `BtnLanjutkan` di `@onready` (sekitar baris 45)

```gdscript
@onready var menu_ui: VBoxContainer = $Stage/MenuUI
@onready var btn_lanjutkan: Button = $Stage/MenuUI/BtnLanjutkan
@onready var btn_mulai: Button = $Stage/MenuUI/BtnMulai
@onready var btn_keluar: Button = $Stage/MenuUI/BtnKeluar
```

### 4B. Atur Daftar Tombol Aktif di `_ready()`

Ganti `_buttons = [btn_mulai, btn_keluar]` menjadi pengecekan save:

```gdscript
	var gm := get_node_or_null("/root/GameManager")
	var can_continue := gm != null and bool(gm.call(&"has_saved_progress"))
	if btn_lanjutkan != null:
		btn_lanjutkan.visible = can_continue
	_buttons = [btn_lanjutkan, btn_mulai, btn_keluar] if can_continue else [btn_mulai, btn_keluar]
```

*(Catatan: di `_setup_menu_typography()`, terapkan font ke semua `[btn_lanjutkan, btn_mulai, btn_keluar]` agar `BtnLanjutkan` ikut rapi, dan di `_setup_menu_signals()` sambungkan juga `btn_lanjutkan.pressed.connect(_on_lanjutkan_pressed)`).*

### 4C. Perbarui `_activate_selected()` dan Tambah `_on_lanjutkan_pressed()`

Ganti `_activate_selected()` (baris 292) supaya langsung mengeksekusi tombol yang sedang dipilih (tidak hardcode index 0/1):

```gdscript
func _activate_selected() -> void:
	if _selected_index >= 0 and _selected_index < _buttons.size():
		_buttons[_selected_index].emit_signal(&"pressed")
```

Lalu tambahkan fungsi `_on_lanjutkan_pressed()` tepat di atas `_on_mulai_pressed()`:

```gdscript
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

	_is_transitioning = true
	EchoEffects.play_ui_sfx(self, ui_confirm_sfx, -6.0)
	echo_trace_layer.trigger_burst()

	var delay_tw := create_tween()
	delay_tw.tween_interval(0.28)
	delay_tw.finished.connect(func() -> void:
		gm.call(&"reset_run_stats")
		gm.call(&"transition_to_scene", saved_path, true)
	)
```

*(Pastikan juga di `_snap_indicator_to()` baris 272 memakai `menu_ui.position.y + target_btn.position.y ...` jika kamu mengubah posisi Y `MenuUI`, atau ganti `MENU_REST_Y` dengan `menu_ui.position.y` agar posisi titik indikator amber selalu tepat di samping `BtnLanjutkan`, `BtnMulai`, maupun `BtnKeluar`!)*

---

## Langkah 5 — Cara Uji Coba di Godot Editor

1. Jalankan game (`F5`) → pada run pertama, di `HomeScreen` hanya tampil **`Mulai`** dan **`Keluar`**.
2. Tekan **Mulai** → selesaikan Level 1 masuk ke **Level 2**.
3. Tekan **`Esc`** → aktifkan **Bisukan Musik (BGM)** → klik **Kembali ke Menu Utama**.
4. Cek hasil:
   * Tombol **`Lanjutkan`** sekarang muncul paling atas di `HomeScreen`!
   * Musik tetap terbisukan sesuai pengaturan terakhir.
   * Klik **`Lanjutkan`** → langsung masuk ke **Level 2** lewat Title Card.
5. **Cara Reset Save saat Testing:**
   * Di Godot Editor, klik menu **`Project → Open User Data Folder`**, lalu hapus file **`save.cfg`** di folder yang terbuka.

---

## Opsional: Checklist Unit Test untuk `tests/test_runner.gd`

Kalau sudah selesai diterapkan, tambahkan fungsi tes sederhana di `tests/test_runner.gd` untuk menguji ke path sementara (bukan `user://save.cfg` asli agar tidak mengotori save pribadi):

1. Uji `save_game_data("user://test_save_tmp.cfg")` dengan `saved_level_path = "res://scenes/levels/level_04.tscn"`, `reduce_screen_shake = true`, `bgm_muted = true`.
2. Reset nilai variabel di `GameManager`, lalu panggil `load_save_data("user://test_save_tmp.cfg")` dan pastikan seluruh nilai kembali persis dan `has_saved_progress() == true`.
3. Hapus file sementara `"user://test_save_tmp.cfg"` dengan `DirAccess.remove_absolute(...)`.
