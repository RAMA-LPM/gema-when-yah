# Panduan Membuat Autoload `MusicManager` (Versi Visual `.tscn`) di Godot 4.6

Panduan lengkap dari nol sampai selesai untuk membuat **Autoload `MusicManager`** menggunakan Scene (`.tscn`) di Godot Editor, lengkap dengan fitur **dual-deck crossfade** dan slot **drag-and-drop lagu di Inspector**.

---

## FAQ Cepat: Pilih Scene 2D atau 3D?
**Bukan 2D dan bukan 3D!** Pilih **`Other Node` → `Node`** (ikon lingkaran putih polos).
* **`Node2D`** untuk objek yang punya posisi X/Y di layar (karakter, pintu, tilemap).
* **`Node3D`** untuk objek 3D.
* **`Node`** (dasar) untuk manajer sistem yang tidak tampil di layar—seperti `MusicManager` dan `GameManager`.

---

## Langkah 1 — Membuat Scene & Susunan Node

1. Di Godot Editor, klik menu atas **`Scene → New Scene`** (`Ctrl+N`).
2. Di panel **Scene** (kiri atas), akan muncul pilihan root node:
   * Jangan pilih *2D Scene* atau *3D Scene*.
   * Klik **`Other Node`** → ketik **`Node`** → klik **Create**.
3. Klik dua kali nama node `Node` tersebut dan ubah menjadi **`MusicManager`**.
4. Klik kanan **`MusicManager`** → **`Add Child Node...`** (`Ctrl+A`):
   * Cari **`AudioStreamPlayer`** *(bukan `AudioStreamPlayer2D` ya, karena BGM bersifat global bukan suara dari posisi tertentu)*.
   * Klik **Create**, lalu ubah namanya menjadi **`DeckA`**.
5. Ulangi langkah 4 sekali lagi untuk membuat `AudioStreamPlayer` kedua, ubah namanya menjadi **`DeckB`**.

Struktur panel **Scene** harus terlihat seperti ini:
```text
MusicManager (Node)
├── DeckA (AudioStreamPlayer)
└── DeckB (AudioStreamPlayer)
```

> **Kenapa pakai 2 deck (`DeckA` & `DeckB`)?**  
> Supaya saat ganti lagu antar-level, deck lama bisa *fade out* pelan-pelan sambil deck baru mulai *fade in* bersamaan (**crossfade**).

---

## Langkah 2 — Mengatur Inspector & Simpan Scene

1. Klik node **`DeckA`** → di panel **Inspector** (kanan):
   * **`Bus`**: pilih **`BGM`** *(bus ini sudah tersedia dari `default_bus_layout.tres`)*.
   * **`Volume dB`**: isi **`-48`** *(mulai senyap sebelum fade in)*.
2. Klik node **`DeckB`** → atur sama persis:
   * **`Bus`**: pilih **`BGM`**.
   * **`Volume dB`**: isi **`-48`**.
3. Klik node paling atas **`MusicManager`** → di Inspector cari bagian **`Process`**:
   * **`Mode`**: ubah dari `Inherit` ke **`Always`** *(agar musik tetap berjalan mulus saat transisi atau game di-pause)*.
4. Simpan scene dengan **`Ctrl+S`**:
   * Masuk ke folder `scenes/` → klik **`Create Folder`** → beri nama **`autoload`**.
   * Simpan dengan nama **`music_manager.tscn`** (`res://scenes/autoload/music_manager.tscn`).

---

## Langkah 3 — Memasang Script `music_manager.gd`

1. Klik node paling atas **`MusicManager`**.
2. Klik ikon **Attach Script** (ikon kertas bertanda `+` hijau di atas panel Scene).
3. Pada jendela *Attach Node Script*:
   * **Path**: ubah menjadi **`res://scripts/autoload/music_manager.gd`**.
   * Klik **Create**.
4. Ganti seluruh isi script `music_manager.gd` dengan kode berikut lalu tekan **`Ctrl+S`**:

```gdscript
extends Node
## Autoload MusicManager versi visual (.tscn) dengan dual-deck crossfade.
## Kamu bisa drag-and-drop file lagu langsung lewat Inspector di music_manager.tscn!

signal track_changed(track_path: String)

const MUTE_DB := -48.0
const DEFAULT_FADE_DURATION := 1.15
const FALLBACK_BGM_PATH := "res://assets/audio/bgm/bgm_homescreen.mp3"

@export_group("BGM Slots (Drag-and-Drop di Inspector)")
@export var bgm_homescreen: AudioStream = preload("res://assets/audio/bgm/bgm_homescreen.mp3")
@export var bgm_level_01: AudioStream
@export var bgm_level_02: AudioStream
@export var bgm_level_03: AudioStream
@export var bgm_level_04: AudioStream
@export var bgm_level_05: AudioStream
@export var bgm_ending: AudioStream
@export var bgm_credits: AudioStream

# Mengambil node DeckA dan DeckB yang sudah dibuat secara visual di music_manager.tscn
@onready var deck_a: AudioStreamPlayer = $DeckA
@onready var deck_b: AudioStreamPlayer = $DeckB

var _active_deck: AudioStreamPlayer
var _fade_tween: Tween
var _current_stream: AudioStream
var _current_track_path: String = ""
var _last_synced_scene: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_active_deck = deck_a
	call_deferred(&"sync_to_current_scene", 0.6)


func _process(_delta: float) -> void:
	var current_scene := get_tree().current_scene
	if current_scene == null:
		return
	var scene_path := current_scene.scene_file_path
	if scene_path.is_empty() or scene_path == _last_synced_scene:
		return
	_last_synced_scene = scene_path
	play_for_scene(scene_path, DEFAULT_FADE_DURATION)


func sync_to_current_scene(fade_duration: float = DEFAULT_FADE_DURATION) -> void:
	var current_scene := get_tree().current_scene
	if current_scene == null or current_scene.scene_file_path.is_empty():
		return
	_last_synced_scene = current_scene.scene_file_path
	play_for_scene(_last_synced_scene, fade_duration)


func resolve_track_for_scene(scene_path: String) -> Dictionary:
	var normalized := _normalize_scene_path(scene_path)
	var stream: AudioStream = null
	var vol_db: float = -10.0

	match normalized:
		"res://scenes/ui/home_screen.tscn":
			stream = bgm_homescreen
			vol_db = -8.0
		"res://scenes/levels/level_01.tscn":
			stream = bgm_level_01 if bgm_level_01 != null else bgm_homescreen
			vol_db = -12.0
		"res://scenes/levels/level_02.tscn":
			stream = bgm_level_02 if bgm_level_02 != null else bgm_homescreen
			vol_db = -12.0
		"res://scenes/levels/level_03.tscn":
			stream = bgm_level_03 if bgm_level_03 != null else bgm_homescreen
			vol_db = -11.5
		"res://scenes/levels/level_04.tscn":
			stream = bgm_level_04 if bgm_level_04 != null else bgm_homescreen
			vol_db = -11.0
		"res://scenes/levels/level5.tscn":
			stream = bgm_level_05 if bgm_level_05 != null else bgm_homescreen
			vol_db = -10.5
		"res://scenes/ui/ending_screen.tscn":
			stream = bgm_ending if bgm_ending != null else (bgm_credits if bgm_credits != null else bgm_homescreen)
			vol_db = -9.0
		"res://scenes/ui/credits_screen.tscn":
			stream = bgm_credits if bgm_credits != null else (bgm_ending if bgm_ending != null else bgm_homescreen)
			vol_db = -8.5
		_:
			return {}

	if stream == null and ResourceLoader.exists(FALLBACK_BGM_PATH):
		stream = load(FALLBACK_BGM_PATH) as AudioStream
	if stream == null:
		return {}

	return {
		"stream": stream,
		"path": stream.resource_path,
		"volume_db": vol_db,
	}


func play_for_scene(scene_path: String, fade_duration: float = DEFAULT_FADE_DURATION) -> void:
	var resolved := resolve_track_for_scene(scene_path)
	if resolved.is_empty():
		return
	var stream := resolved["stream"] as AudioStream
	var target_db := float(resolved["volume_db"])
	play_stream(stream, target_db, fade_duration)


func play_stream(stream: AudioStream, target_volume_db: float = -10.0, fade_duration: float = DEFAULT_FADE_DURATION) -> void:
	if stream == null or deck_a == null or deck_b == null:
		return
	_ensure_stream_loops(stream)

	# Jika lagu sama sudah menyala (misal saat tekan R reset level), jangan ulang dari 0:00
	if _current_stream == stream and _active_deck != null and _active_deck.playing:
		_tween_active_volume(target_volume_db, maxf(fade_duration * 0.6, 0.25))
		return

	_current_stream = stream
	_current_track_path = stream.resource_path

	var outgoing := _active_deck
	var incoming := deck_b if _active_deck == deck_a else deck_a
	_active_deck = incoming

	_kill_fade_tween()
	incoming.bus = _get_music_bus_name()
	incoming.stream = stream

	if fade_duration <= 0.05 or not is_inside_tree():
		if outgoing != null and outgoing.playing:
			outgoing.stop()
		incoming.volume_db = target_volume_db
		incoming.play()
		track_changed.emit(_current_track_path)
		return

	incoming.volume_db = MUTE_DB
	incoming.play()

	_fade_tween = create_tween().set_parallel(true)
	_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade_tween.tween_property(incoming, "volume_db", target_volume_db, fade_duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	if outgoing != null and outgoing.playing:
		_fade_tween.tween_property(outgoing, "volume_db", MUTE_DB, fade_duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
		_fade_tween.finished.connect(func() -> void:
			if is_instance_valid(outgoing) and outgoing != _active_deck:
				outgoing.stop()
		)

	track_changed.emit(_current_track_path)


func fade_out(duration: float = 0.75) -> void:
	_kill_fade_tween()
	_current_stream = null
	_current_track_path = ""
	if _active_deck == null or not _active_deck.playing:
		return
	if duration <= 0.05 or not is_inside_tree():
		_active_deck.stop()
		return
	var target_deck := _active_deck
	_fade_tween = create_tween()
	_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade_tween.tween_property(target_deck, "volume_db", MUTE_DB, duration).set_ease(Tween.EASE_IN)
	_fade_tween.finished.connect(func() -> void:
		if is_instance_valid(target_deck):
			target_deck.stop()
	)


func stop_immediate() -> void:
	_kill_fade_tween()
	_current_stream = null
	_current_track_path = ""
	if deck_a != null:
		deck_a.stop()
	if deck_b != null:
		deck_b.stop()


func get_current_track_path() -> String:
	return _current_track_path


func is_playing_bgm() -> bool:
	return _active_deck != null and _active_deck.playing


func _get_music_bus_name() -> StringName:
	if AudioServer.get_bus_index(&"BGM") != -1:
		return &"BGM"
	return &"Master"


func _tween_active_volume(target_volume_db: float, duration: float) -> void:
	if _active_deck == null or is_equal_approx(_active_deck.volume_db, target_volume_db):
		return
	_kill_fade_tween()
	if not is_inside_tree() or duration <= 0.05:
		_active_deck.volume_db = target_volume_db
		return
	_fade_tween = create_tween()
	_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade_tween.tween_property(_active_deck, "volume_db", target_volume_db, duration).set_ease(Tween.EASE_IN_OUT)


func _kill_fade_tween() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null


func _ensure_stream_loops(stream: AudioStream) -> void:
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true


func _normalize_scene_path(scene_path: String) -> String:
	if scene_path.begins_with("uid://"):
		var uid_id := ResourceUID.text_to_id(scene_path)
		if uid_id != ResourceUID.INVALID_ID and ResourceUID.has_id(uid_id):
			return ResourceUID.get_id_path(uid_id)
	return scene_path
```

---

## Langkah 4 — Pasang Lagu Lewat Inspector (Kelebihan Versi `.tscn`!)

1. Kembali ke tab scene **`music_manager.tscn`**, lalu klik node **`MusicManager`**.
2. Di panel **Inspector** (kanan), sekarang muncul grup **`BGM Slots (Drag-and-Drop di Inspector)`**:
   * **`Bgm Homescreen`** sudah otomatis terisi `bgm_homescreen.mp3`.
   * Kalau kamu sudah punya file lagu lain di `assets/audio/bgm/`, tinggal **drag-and-drop** ke `Bgm Level 01`, `Bgm Level 02`, dst.
   * Slot yang masih kosong otomatis memakai `bgm_homescreen.mp3` sebagai cadangan (tidak akan error!).
3. Tekan **`Ctrl+S`** untuk menyimpan `music_manager.tscn`.

---

## Langkah 5 — Daftarkan `music_manager.tscn` sebagai Autoload

1. Di menu atas Godot, buka **`Project → Project Settings...`**.
2. Pilih tab **`Globals`** → **`Autoload`**.
3. Di kolom **Path**, klik ikon folder → pilih **`res://scenes/autoload/music_manager.tscn`** *(pastikan yang dipilih `.tscn`, bukan `.gd`!)*.
4. Di kolom **Node Name**, ketik persis: **`MusicManager`**.
5. Klik **`+ Add`**, pastikan centang **`Enable`** aktif, lalu klik **Close**.

---

## Langkah 6 — Uji Coba & Verifikasi

1. Tekan **`F5`** untuk menjalankan game dari `HomeScreen`.
2. Cek di panel **Scene** (kiri atas) → klik tab **`Remote`**:
   * Di bawah `root`, kamu akan melihat `GameManager` dan **`MusicManager`** (beserta `DeckA` dan `DeckB` di dalamnya!).
3. Klik **Mulai** → masuk ke Level 1:
   * Musik akan bertransisi halus sesuai slot `Bgm Level 01`.
4. Coba tekan **`R`** (Reset Level):
   * Level akan ulang dari awal, **tetapi musik tidak terpotong / tidak mengulang dari detik 0**.
5. Cek juga panel **Audio** (di bagian bawah Godot Editor) → kamu bisa melihat meteran volume bergerak pada bus **`BGM`**!
