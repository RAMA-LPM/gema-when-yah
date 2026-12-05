# Rencana Implementasi Jebakan & Rintangan (GEMA)

Dokumen ini menjadi panduan teknis bagi developer dan AI Agent untuk membangun jebakan/rintangan baru **menggunakan aset yang sudah ada di proyek**.

> **Status saat ini:** `LaserTrap` (`scenes/interactables/laser_trap.tscn` & `scripts/interactables/laser_trap.gd`) **sudah selesai** dan siap dipakai di semua level.

---

## Konvensi Proyek yang Wajib Diikuti

* **Collision Layers (`project.godot`):**
  * Layer `1` (`1`): `World` (dinding, `BulkheadGate`, `FacilityCrate`)
  * Layer `2` (`2`): `Player` (`MC`)
  * Layer `3` (`4`): `Echo` (`EchoClone` — **kebal terhadap `KillZoneComponent`**)
  * Layer `4` (`8`): `Enemy` (`YellowGuard`, `OrangeGuard`)
  * Layer `5` (`16`): `Interactable`
* **Reset Siklus Gema:** Semua jebakan yang punya timer, state, atau proyektil harus masuk grup `&"echo_resettable"` dan mengimplementasikan `reset_for_echo_loop()`.
* **Audio & VFX:** Gunakan `EchoEffects` (`play_echo_sfx`, `play_world_sfx`, `spawn_echo_pulse`) serta `res://scenes/effects/soft_point_light.tscn`.

---

## 1. Sensor Alarm / Tripwire (`NoiseTrap`) — *Prioritas 1*

Jebakan lantai yang tidak membunuh, melainkan mengeluarkan gelombang suara keras untuk **memanggil Guard terdekat** ke titik sensor. Berbahaya jika terinjak `MC`, tetapi **bisa dimanfaatkan `EchoClone` sebagai umpan jarak jauh**.

* **Target File:**
  * Scene: `res://scenes/interactables/noise_trap.tscn`
  * Script: `res://scripts/interactables/noise_trap.gd` (`class_name NoiseTrap`, `extends Area2D`)
* **Aset yang Dipakai:**
  * Sprite: `res://assets/sprites/sci_fi_facility/noisemaker_small_spritesheet.png` (atau `noisemaker_large_spritesheet.png`)
  * SFX: `res://assets/audio/sfx/free_game_sfx_sampler/10_Foley_Shields_Alarms/combat_fx_alarm_01.wav`
  * Lampu: `res://scenes/effects/soft_point_light.tscn`
* **Struktur Node:**
  * `NoiseTrap` (`Area2D`, `collision_layer = 16`, `collision_mask = 6` untuk Player + Echo)
    * `AnimatedSprite2D`
    * `CollisionShape2D` (`CircleShape2D`, radius `10.0`)
    * `AlertLight` (`SoftPointLight`)
* **Properti `@export`:**
  * `alert_radius: float = 160.0`
  * `cooldown_duration: float = 3.0`
  * `trigger_on_echo: bool = true`
  * `reset_on_echo_loop: bool = true`
* **Integrasi ke `GuardAIController` (`scripts/components/guard_ai_controller.gd`):**
  * Daftarkan `GuardAIController` ke grup `&"sound_listeners"` di `_ready()`.
  * Tambahkan method `on_acoustic_pulse(source_pos: Vector2, radius: float, _source: Node2D) -> void`: jika `mover.body.global_position.distance_to(source_pos) <= radius` dan guard tidak sedang `CHASE`, set `_last_known_pos = source_pos`, tampilkan `NoticeIcon`, dan alihkan state ke `State.SEARCH` atau `State.CHASE` menuju `source_pos`.
  * `NoiseTrap` cukup memanggil `get_tree().call_group(&"sound_listeners", &"on_acoustic_pulse", global_position, alert_radius, self)` + `EchoEffects.spawn_echo_pulse(...)`.

---

## 2. Zona Bocoran Radioaktif (`ToxicZone`) — *Prioritas 1*

Area bahaya di sekitar tong bocor yang membunuh `MC` jika berada di dalamnya melewati batas waktu paparan, namun **aman ditembus/ditahan oleh `EchoClone`** (cocok untuk puzzle *plate* di zona beracun).

* **Target File:**
  * Scene: `res://scenes/interactables/toxic_zone.tscn`
  * Script: `res://scripts/interactables/toxic_zone.gd` (`class_name ToxicZone`, `extends Area2D`)
* **Aset yang Dipakai:**
  * Sprite: `res://assets/sprites/robot_lab/radioactive_barrel.png` (8 frame horizontal)
  * SFX: `res://assets/audio/sfx/free_game_sfx_sampler/06_Hits_Damage/hit_damage_hurt_01.wav`
  * Lampu: `res://scenes/effects/soft_point_light.tscn` (warna hijau/cyan pucat)
* **Struktur Node:**
  * `ToxicZone` (`Area2D`, `collision_layer = 16`, `collision_mask = 2` — khusus `MC` hidup)
    * `BarrelSprite` (`AnimatedSprite2D` dari `radioactive_barrel.png`, autoplay)
    * `SolidBody` (`StaticBody2D`, `collision_layer = 1`, kotak `12×12` di tengah tong agar tong fisik tidak tertembus)
    * `HazardArea` (`CollisionShape2D`, `CircleShape2D` radius `24.0`)
    * `ToxicLight` (`SoftPointLight`)
* **Properti `@export` & Perilaku:**
  * `exposure_limit: float = 1.0` (detik sebelum `MC` mati)
  * Selama `MC` berada di dalam `Area2D`, naikkan timer paparan & beri tint hijau/berkedip pada sprite `MC` sebagai peringatan; jika `>= exposure_limit`, panggil `EchoRecorderComponent.die()`. Jika `MC` keluar sebelum habis, reset timer.
  * Implementasikan `reset_for_echo_loop()` untuk mereset timer paparan.

---

## 3. Auto-Turret / Penembak Dart (`DartTurret`) — *Prioritas 2*

Menembakkan proyektil lurus secara periodik melintasi koridor dan hancur saat mengenai dinding/`FacilityCrate`/`BulkheadGate`.

* **Target File:**
  * Scene: `res://scenes/interactables/dart_turret.tscn` & `res://scenes/interactables/dart_projectile.tscn`
  * Script: `res://scripts/interactables/dart_turret.gd` & `scripts/interactables/dart_projectile.gd`
* **Aset yang Dipakai:**
  * Sprite proyektil: `res://assets/sprites/sci_fi_facility/blowdart_spritesheet.png`
  * SFX tembak: `res://assets/audio/sfx/free_game_sfx_sampler/02_Lasers_Weapons/laser_weapon_blaster_01.wav`
* **Perilaku Kunci:**
  * `DartTurret` memiliki `@export var fire_direction: Vector2 = Vector2.RIGHT`, `fire_interval: float = 2.2`, `projectile_speed: float = 110.0`, dan `initial_delay: float = 0.0`.
  * `DartProjectile` (`Area2D`, `collision_mask = 3` untuk `World` + `Player`, atau `7` jika ingin `EchoClone` bisa menjadi tameng pemblokir dart!).
  * Saat kena `World` (`TileMapLayer` / `FacilityCrate` / `BulkheadGate`), hancurkan proyektil (`queue_free()`); saat kena `MC`, panggil `EchoRecorderComponent.die()`.
  * Masukkan ke grup `&"echo_resettable"` agar proyektil aktif dibersihkan dan timer tembak di-reset saat `Q` ditekan.

---

## 4. Drone Pengawas (`SecurityDrone`) — *Prioritas 3*

Unit terbang yang melayang di atas rintangan rendah (misalnya `Crate`), memindai ruangan dengan `VisionCone` berputar/patroli, lalu memicu alarm global (memanggil Guard atau menutup `BulkheadGate` sementara) saat mendeteksi `MC`.

* **Target File:**
  * Scene: `res://scenes/characters/security_drone.tscn`
  * Script: dapat memakai ulang `GuardAIController` (dengan `KillZone` dimatikan / diganti pemanggil `on_acoustic_pulse`)
* **Aset yang Dipakai:**
  * Sprite: `res://assets/sprites/robot_lab/drone.png` (4 frame hover + shadow)
  * SFX: `res://assets/audio/sfx/free_game_sfx_sampler/10_Foley_Shields_Alarms/combat_fx_alarm_01.wav`
* **Perbedaan dengan `YellowGuard`:**
  * `collision_mask = 0` (terbang tidak tersangkut crate/lubang, namun `VisionCone` tetap terblokir oleh dinding tinggi).
  * Tidak membunuh langsung, melainkan membunyikan alarm yang mengarahkan Guard terdekat ke posisi terakhir `MC`.

---

## 5. Pelat Jebakan Palsu (*Rigged Trap Plate*) — *Tanpa Kode Baru*

Sudah bisa dirakit langsung di editor menggunakan prefab yang ada:
1. Pasang `res://scenes/interactables/pressure_plate.tscn` dan `res://scenes/interactables/laser_trap.tscn`.
2. Pada `LaserTrap`, atur **`Mode = SWITCH_CONTROLLED`**, **`Invert Trigger = false`**, lalu isi **`Trigger Buttons`** dengan plate jebakan tersebut.
3. Pasang `SignalWire` berwarna merah/oranye (`Color(0.95, 0.3, 0.24, 0.9)`) agar pemain yang teliti dapat mengenali bahwa pelat tersebut memicu bahaya.

---

## Checklist Verifikasi (untuk `tests/test_runner.gd`)

Setiap jebakan baru yang dibuat harus diverifikasi dengan skenario uji berikut:
1. **Safety untuk Echo:** `EchoClone` tidak mati saat menyentuh `ToxicZone` atau `DartProjectile`.
2. **Trigger `MC`:** `MC` hidup mati dan memicu `EchoRecorderComponent.die()` saat melewati batas `ToxicZone` atau terkena `DartProjectile`.
3. **Integrasi Reset (`Q`):** `reset_for_echo_loop()` mengembalikan timer dan membersihkan proyektil aktif.
4. **Alarm ke Guard:** `NoiseTrap` memanggil `on_acoustic_pulse` pada Guard dalam `alert_radius`.
