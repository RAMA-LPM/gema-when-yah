# Panduan Lengkap Membuat Level 1 GEMA (3 Zona + Jebakan Timed Laser + Guard Patrol)

Panduan ini memandu Anda membangun **`res://scenes/levels/level_01.tscn`** dari awal sesuai desain 3-Zona terbaru yang memadukan **Stealth `YellowGuard`**, **Jebakan `LaserTrap` (`L1`, `L2`)**, dan **Pengorbanan Gema (`PressurePlate` + `BulkheadGate`)**.

---

## 0. Konsep, Denah (`15 × 11` Tile), & Alur Puzzle

Ukuran 1 tile adalah `16 × 16` px, jadi peta `15 × 11` berukuran total `240 × 176` px (kolom `0–14`, baris `0–10`). Pusat setiap tile `(kolom, baris)` berada di koordinat piksel `(kolom × 16 + 8, baris × 16 + 8)`.

```text
    0 1 2 3 4 5 6 7 8 9 0 1 2 3 4
 0  # # # # # # # # # # # # # # #
 1  # T . . # . . . . # . . . . #   P  = Spawn & MC (1, 8)
 2  # . . . L1. . C . # . . . . #   T  = TerminalLore (1, 1)
 3  # . . . # . . . . G . . E . #   L1 = LaserAtas / Timed Laser (4, 2)
 4  # . . . # . R . . # . . . . #   L2 = LaserBawah / Timed Laser (10, 6)
 5  # . C . . . . . . # # # # # #   A  = PlateA / PressurePlate (12, 8)
 6  # . . . # # . C . . L2. . . #   G  = GateG / BulkheadGate (9, 3)
 7  # . . . # . . . . # # . . . #   E  = Out / PortalGate (12, 3)
 8  # P . . . . . . . # . . A . #   R  = YellowGuard patrol WP1->WP2->WP3
 9  # . . . . . C . . # . . . . #   C  = FacilityCrate (cover VisionCone)
10  # # # # # # # # # # # # # # #   #  = Dinding TileMapLayer
```

### Alur Gameplay (3 Zona):
1. **Zona Kiri (Aman — kolom `1–3`):** `Spawn` (`P`) dan `TerminalLore` (`T`) aman dari patroli Guard. Pemain bisa langsung melihat `L1` dan `GateG` di seberang koridor.
2. **Zona Tengah (Stealth — kolom `5–8`):** Dijaga `YellowGuard` dengan 3 pilihan rute: **jalan pintas atas (`L1`)**, **jalur stealth tengah (`(4, 5)`)**, dan **jalur bawah (`(4, 8–9)`)**.
3. **Zona Kanan (Pengorbanan & Keluar — kolom `10–13`):**
   - **Kanan Bawah:** Ruang `PlateA` (`(12, 8)`) hanya bisa dimasuki lewat **Timed Laser `L2` (`(10, 6)`)**.
   - **Kanan Atas:** Ruang `Out` (`(12, 3)`) terkunci rapat oleh **`GateG` (`(9, 3)`)**.
4. **Solusi Puzzle:** Menyelinap lewat bawah menghindari `YellowGuard` → tunggu `L2` mati lalu masuk ke **`PlateA`** → tekan **`Q`** → `MC` *respawn* di `Spawn` dan **`EchoClone` (kebal laser!)** berjalan menembus `L2` untuk menahan `PlateA` selama `12.0` detik → `WireA` menyala hijau & **`GateG` terbuka** → `MC` lari lewat koridor kiri ke atas, menerobos **`L1`** saat laser mati, lalu masuk **`GateG` → `Out`**.

---

## 1. Buat Scene `level_01.tscn` dari `contoh.tscn`

1. Buka `res://scenes/levels/contoh.tscn` di Godot Editor.
2. Klik **Scene → Save Scene As...** → simpan sebagai **`res://scenes/levels/level_01.tscn`**.
3. Di panel **Scene** (kiri):
   - Ubah nama root `contoh` menjadi **`Level01`**.
   - Ubah nama child `Layer` menjadi **`TileMapLayer`** (pastikan `Position` = `(0, 0)`).

---

## 2. Tambahkan Pencahayaan Ruangan (`CanvasModulate`)

1. Klik **`Level01`** → tekan **`Ctrl + A`** → pilih **`CanvasModulate`**.
2. Di **Inspector**, ubah **`Color`** menjadi **`Color(0.38, 0.42, 0.52, 1.0)`**.

---

## 3. Gambar Peta `15 × 11` di `TileMapLayer`

Klik **`TileMapLayer`** lalu buka panel **TileMap** di bagian bawah layar:

1. **Isi Lantai:** Pilih tile **`(2, 2)`** (lantai abu-abu tanpa collision) → isi penuh area dalam dari **`(1, 1)` sampai `(13, 9)`**.
2. **Gambar Dinding (tile dinding ber-collision di `Physics Layer 0`, misal `(0, 1)` atau `(1, 1)`):**
   - **Dinding keliling luar:** baris `0`, baris `10`, kolom `0`, kolom `14`.
   - **Sekat Kiri (kolom `4`):**
     - `(4, 1)`, `(4, 3)`, `(4, 4)` *(biarkan `(4, 2)` lantai untuk `LaserAtas`, dan `(4, 5)` lantai untuk celah stealth tengah!)*
     - `(4, 6)`, `(4, 7)`, dan `(5, 6)` *(biarkan `(4, 8)` & `(4, 9)` lantai untuk jalur bawah!)*
   - **Ruang Keluar `Out` (kanan atas):**
     - Kolom `9`: `(9, 1)`, `(9, 2)`, `(9, 4)` *(biarkan `(9, 3)` lantai untuk **`GateG`**!)*
     - Baris `5`: `(9, 5)`, `(10, 5)`, `(11, 5)`, `(12, 5)`, `(13, 5)`.
   - **Ruang `PlateA` (kanan bawah):**
     - Kolom `9`: `(9, 7)`, `(9, 8)`, `(9, 9)` *(biarkan `(9, 6)` lantai sebagai pintu masuk menuju `LaserBawah` di `(10, 6)`!)*
     - Tambah 1 blok di `(10, 7)` agar satu-satunya akses ke `PlateA` adalah lewat celah `LaserBawah` di `(10, 6)`.

---

## 4. Susun Semua Node & Atur Koordinat Piksel (`Position`)

### A. Pahami Shortcut Tambah Node
Selalu **klik node induknya (*parent*) dulu** di panel **Scene**, lalu:
* **`Ctrl + A` (*Add Child Node*):** untuk node kosong bawaan Godot (`CanvasModulate`, `Line2D`, `AnimatedSprite2D`, `Camera2D`, `Node2D`, `Marker2D`).
* **`Ctrl + Shift + A` (*Instantiate Child Scene*):** untuk memasukkan prefab `.tscn` proyek (`mc.tscn`, `pressure_plate.tscn`, `bulkhead_gate.tscn`, `laser_trap.tscn`, `portal_gate.tscn`, `terminal.tscn`, `yellow_guard.tscn`, `facility_crate.tscn`, `soft_point_light.tscn`).

### B. Hierarki Node di Panel Scene

```text
Level01 (Node2D)
├── CanvasModulate                      [Ctrl+A -> CanvasModulate]
├── TileMapLayer                        (sudah ada dari contoh.tscn)
├── WireA (Line2D)                      [Ctrl+A -> Line2D]
├── Spawn (AnimatedSprite2D)            [Ctrl+A -> AnimatedSprite2D]
│   └── PortalLight                     [klik Spawn -> Ctrl+Shift+A -> soft_point_light.tscn]
├── PlateA                              [Ctrl+Shift+A -> pressure_plate.tscn]
├── GateG                               [Ctrl+Shift+A -> bulkhead_gate.tscn]
├── Out                                 [Ctrl+Shift+A -> portal_gate.tscn]
├── TerminalLore                        [Ctrl+Shift+A -> terminal.tscn]
├── Traps (Node2D)                      [Ctrl+A -> Node2D]
│   ├── LaserAtas                       [klik Traps -> Ctrl+Shift+A -> laser_trap.tscn]
│   └── LaserBawah                      [klik Traps -> Ctrl+Shift+A -> laser_trap.tscn]
├── MC                                  [Ctrl+Shift+A -> mc.tscn]
│   └── Camera2D                        [klik MC -> Ctrl+A -> Camera2D]
├── PatrolPoints (Node2D)               [Ctrl+A -> Node2D]
│   ├── WP1 (Marker2D)                  [klik PatrolPoints -> Ctrl+A -> Marker2D]
│   ├── WP2 (Marker2D)                  [klik PatrolPoints -> Ctrl+A -> Marker2D]
│   └── WP3 (Marker2D)                  [klik PatrolPoints -> Ctrl+A -> Marker2D]
├── YellowGuard                         [Ctrl+Shift+A -> yellow_guard.tscn]
└── Props (Node2D)                      [Ctrl+A -> Node2D]
    ├── Crate1                          [klik Props -> Ctrl+Shift+A -> facility_crate.tscn]
    ├── Crate2                          [klik Props -> Ctrl+Shift+A -> facility_crate.tscn]
    ├── Crate3                          [klik Props -> Ctrl+Shift+A -> facility_crate.tscn]
    └── Crate4                          [klik Props -> Ctrl+Shift+A -> facility_crate.tscn]
```

### C. Tabel Cara Tambah & Koordinat Piksel (`Transform → Position`)

| Node | Klik Induk | Shortcut | Yang Dipilih | Tile `(kol, brs)` | Position `(X, Y)` |
| :--- | :--- | :---: | :--- | :---: | :---: |
| **`CanvasModulate`** | `Level01` | `Ctrl + A` | `CanvasModulate` | — | `(0, 0)` |
| **`WireA`** | `Level01` | `Ctrl + A` | `Line2D` | — | `(0, 0)` |
| **`Spawn`** | `Level01` | `Ctrl + A` | `AnimatedSprite2D` | `(1, 8)` | `(24, 136)` |
| **`PortalLight`** | `Spawn` | `Ctrl + Shift + A` | `res://scenes/effects/soft_point_light.tscn` | — | `(0, 0)` |
| **`PlateA`** | `Level01` | `Ctrl + Shift + A` | `res://scenes/interactables/pressure_plate.tscn` | `(12, 8)` | `(200, 136)` |
| **`GateG`** | `Level01` | `Ctrl + Shift + A` | `res://scenes/interactables/bulkhead_gate.tscn` | `(9, 3)` | `(152, 56)` |
| **`Out`** | `Level01` | `Ctrl + Shift + A` | `res://scenes/interactables/portal_gate.tscn` | `(12, 3)` | `(200, 56)` |
| **`TerminalLore`** | `Level01` | `Ctrl + Shift + A` | `res://scenes/interactables/terminal.tscn` | `(1, 1)` | `(24, 24)` |
| **`Traps`** | `Level01` | `Ctrl + A` | `Node2D` | — | `(0, 0)` |
| **`LaserAtas`** | `Traps` | `Ctrl + Shift + A` | `res://scenes/interactables/laser_trap.tscn` | `(4, 2)` | `(72, 40)` |
| **`LaserBawah`** | `Traps` | `Ctrl + Shift + A` | `res://scenes/interactables/laser_trap.tscn` | `(10, 6)` | `(168, 104)` |
| **`MC`** | `Level01` | `Ctrl + Shift + A` | `res://scenes/characters/mc.tscn` | `(1, 8)` | `(24, 136)` |
| **`Camera2D`** | `MC` | `Ctrl + A` | `Camera2D` | — | `(0, 0)` |
| **`PatrolPoints`** | `Level01` | `Ctrl + A` | `Node2D` | — | `(0, 0)` |
| **`WP1`** | `PatrolPoints` | `Ctrl + A` | `Marker2D` | `(6, 2)` | `(104, 40)` |
| **`WP2`** | `PatrolPoints` | `Ctrl + A` | `Marker2D` | `(6, 8)` | `(104, 136)` |
| **`WP3`** | `PatrolPoints` | `Ctrl + A` | `Marker2D` | `(8, 8)` | `(136, 136)` |
| **`YellowGuard`** | `Level01` | `Ctrl + Shift + A` | `res://scenes/characters/yellow_guard.tscn` | `(6, 4)` | `(104, 72)` |
| **`Props`** | `Level01` | `Ctrl + A` | `Node2D` | — | `(0, 0)` |
| **`Crate1`** | `Props` | `Ctrl + Shift + A` | `res://scenes/props/facility_crate.tscn` | `(2, 5)` | `(40, 88)` |
| **`Crate2`** | `Props` | `Ctrl + Shift + A` | `res://scenes/props/facility_crate.tscn` | `(7, 2)` | `(120, 40)` |
| **`Crate3`** | `Props` | `Ctrl + Shift + A` | `res://scenes/props/facility_crate.tscn` | `(7, 6)` | `(120, 104)` |
| **`Crate4`** | `Props` | `Ctrl + Shift + A` | `res://scenes/props/facility_crate.tscn` | `(6, 9)` | `(104, 152)` |

---

## 5. Konfigurasi `Spawn` (Titik Respawn)

1. Klik **`Spawn`** → di Inspector **`Sprite Frames`** → **New SpriteFrames** → buka panel SpriteFrames → klik **Add frames from Sprite Sheet**:
   - Pilih `res://assets/sprites/sci_fi_facility/portal_spritesheet.png` (`Horizontal = 6`, `Vertical = 1`) → pilih semua 6 frame → **Add 6 Frame(s)**.
   - Aktifkan **Autoplay on Load** (ikon `A`).
2. Klik **`Spawn/PortalLight`**:
   - **`Color`**: `Color(0.25, 0.9, 1.0, 1.0)`, **`Energy`**: `1.2`, **`Texture Scale`**: `0.85`.

---

## 6. Konfigurasi `MC`, Kamera (`GameCamera2D`), & Sistem Echo

1. Klik **`MC/Camera2D`**:
   - **`Zoom`**: `Vector2(4.685, 4.685)` *(pastikan X dan Y sama agar gambar tidak gepeng)*
   - **`Script`**: `res://scripts/components/game_camera_2d.gd`
2. Klik **`MC/EchoRecorderComponent`**:
   - **`Max Echoes`**: `1`
   - **`Echo Replay Mode`**: **`Hold Final`**
   - **`Echo Hold Duration`**: **`12.0`** *(cukup waktu bagi `MC` untuk timing `LaserAtas` lalu masuk `GateG` → `Out`)*
   - **`Reset World On Death`**: `true`
   - **`Death Sfx`**: `res://assets/audio/sfx/free_game_sfx_sampler/09_SciFi_Portals_Magic/scifi_magic_teleport_01.wav`

---

## 7. Konfigurasi Jebakan Laser (`LaserAtas` & `LaserBawah`)

Prefab [laser_trap.tscn](file:///D:/Season5/Gamedev/gema-when-yah/scenes/interactables/laser_trap.tscn) sudah memiliki animasi sinar, kedipan peringatan kuning (`0.45s`), lampu glow, SFX laser, dan `KillZoneComponent` (membunuh `MC` hidup, **kebal untuk `EchoClone`**).

1. Klik **`Traps/LaserAtas`** (`(72, 40)`):
   - **`Mode`**: `Timed`
   - **`Orientation`**: `Vertical` *(memotong koridor horizontal antara dinding atas & bawah)*
   - **`Start Active`**: `true`
   - **`On Duration`**: `2.0`, **`Off Duration`**: `2.0`, **`Warning Duration`**: `0.45`, **`Initial Phase Offset`**: `0.0`
   - **`Reset On Echo Loop`**: `true`
2. Klik **`Traps/LaserBawah`** (`(168, 104)`):
   - **`Mode`**: `Timed`
   - **`Orientation`**: `Vertical`
   - **`Start Active`**: `false` *(mulai mati agar timing-nya berbeda dengan `LaserAtas`)*
   - **`On Duration`**: `2.0`, **`Off Duration`**: `2.2`, **`Warning Duration`**: `0.45`, **`Initial Phase Offset`**: `0.8`
   - **`Reset On Echo Loop`**: `true`

---

## 8. Konfigurasi `PlateA`, `WireA`, `GateG`, `Out`, & `TerminalLore`

1. **`PlateA` (`pressure_plate.tscn`):**
   - Isi **`Press Sfx`**: `res://assets/audio/sfx/free_game_sfx_sampler/08_UI_Chimes_Confirm/ui_chime_confirm_01.wav`.
2. **`WireA` (`Line2D`):**
   - Pasang **`Script`**: `res://scripts/interactables/signal_wire.gd`.
   - **`Source Button`**: Assign **`PlateA`**.
   - **`Points`**: `(200, 136)` → `(200, 104)` → `(152, 104)` → `(152, 56)`.
3. **`GateG` (`bulkhead_gate.tscn`):**
   - **`Trigger Buttons`**: Add Element → Assign **`PlateA`**.
   - Pastikan `Require All = true`, `Start Open = false`, `Reset On Echo Loop = true`.
4. **`Out` (`portal_gate.tscn`):**
   - **`Start Open`**: **`true`** *(pintu keluar sudah menyala + berdenyut + punya efek SFX warp saat dimasuki, karena aksesnya dikunci oleh `GateG`)*.
   - **`Next Scene`**: arahkan ke `res://scenes/levels/level_03.tscn` *(nanti ganti ke `level_02.tscn` setelah Level 2 dibuat)*.
5. **`TerminalLore` (`terminal.tscn`):**
   - **`Log Lines`**:
     `"[TERMINAL // GEMA_01] Laser keamanan memusnahkan subjek hidup, tapi tidak dapat menyentuh Gema. Gunakan [Q] di pelat tekanan untuk membuka sekat keluar."`
   - *(Saat didekati dan ditekan **`E`**, teks otomatis tampil di Toast UI `GameManager`.)*

---

## 9. Konfigurasi Patroli `YellowGuard`

1. Klik **`YellowGuard/GuardAIController`**:
   - **`Patrol Waypoints`**: Add 3 Elements → Assign **`WP1`**, **`WP2`**, **`WP3`**.
   - **`Reset Position On Echo`**: **`true`** *(wajib agar posisi Guard & timing Laser selalu sinkron setiap menekan `Q`)*.
   - **`Tile Map Layers`**: Add Element → Assign **`TileMapLayer`**.

---

## 10. Hubungkan Homescreen ke Level 1

1. Buka `res://scenes/ui/home_screen.tscn` → klik root **`HomeScreen`**.
2. Di Inspector, ubah **`Game Scene Path`** menjadi **`res://scenes/levels/level_01.tscn`**.

---

## 11. Uji Main (`F6`) & Checklist Verifikasi

Tekan **`F6`** di `level_01.tscn` lalu cek semua poin ini:
- [ ] Mendekati **`TerminalLore`** lalu tekan **`E`** memunculkan Toast pesan di bawah layar, dan `MC` tidak menembus meja terminal.
- [ ] Menyentuh **`LaserAtas`** atau **`LaserBawah`** saat menyala merah membunuh `MC` dan langsung memicu Gema + respawn di `Spawn`.
- [ ] Saat laser berkedip kuning (*Warning*), `MC` masih aman melewatinya sebelum sinar kembali aktif.
- [ ] Berdiri di atas **`PlateA`** menyalakan `WireA` hijau dan membuka **`GateG`** (bisa dilewati dengan lancar).
- [ ] Menekan **`Q`** di atas `PlateA` memunculkan `EchoClone` yang **menembus `LaserBawah` tanpa mati**, menahan `PlateA`, dan membuka `GateG`.
- [ ] `MC` menerobos **`LaserAtas`** saat mati, melewati **`GateG`**, dan masuk ke **`Out`** (terdengar SFX portal + shockwave + transisi fade ke `Next Scene`).
- [ ] Menekan **`R`** me-reset seluruh ruangan lewat `GameManager`.
