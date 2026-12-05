# Panduan Lengkap Membuat Level 1 GEMA (Opsi A: Pressure Plate + Guard Patrol)

Dokumen ini memandu Anda langkah demi langkah membangun **`level_01.tscn`** dari awal sesuai **Opsi A** (*Pressure Plate + Guard Patrol*) menggunakan prefab terbaru proyek (`scenes/interactables/`, `GuardAIController`, `EchoClone.ReplayMode`, `GameCamera2D`, dan `GameManager`).

---

## 0. Konsep, Denah (`15 × 11` Tile), & Alur Puzzle

Ukuran 1 tile adalah `16 × 16` px, sehingga peta `15 × 11` berukuran total `240 × 176` px (kolom `0–14`, baris `0–10`). Pusat setiap tile `(kolom, baris)` berada di koordinat piksel `(kolom × 16 + 8, baris × 16 + 8)`.

```text
    0 1 2 3 4 5 6 7 8 9 0 1 2 3 4
 0  # # # # # # # # # # # # # # #
 1  # T . . . . . . . # . . . . #   P = Spawn & MC (2, 7)
 2  # . . C . . . . . # . . . . #   T = TerminalLore opsional (1, 1)
 3  # . . . . . R . . G . . E . #   A = PlateA / PressurePlate (10, 7)
 4  # . . . # # . . . # . . . . #   G = GateG / BulkheadGate (9, 3)
 5  # . . . . . . C . # # # # # #   E = Out / PortalGate (12, 3)
 6  # . . . . . . . . . . . . . #   R = YellowGuard patrol WP1->WP2->WP3
 7  # . P . . # . . . . A . . . #   C = FacilityCrate (cover VisionCone)
 8  # . . . . # . C . . . . . . #   # = Dinding TileMapLayer
 9  # . . . . . . . . . . . . . #
10  # # # # # # # # # # # # # # #
```

### Alur Gameplay yang Terjadi:
1. Ruang keluar **`E`** di kanan atas tertutup rapat dan hanya bisa dimasuki lewat **`GateG`** di `(9, 3)`.
2. **`PlateA`** berada di `(10, 7)` (cukup jauh dari `GateG`), sehingga jika `MC` menginjak sendiri lalu berjalan ke `GateG`, pintu langsung menutup kembali.
3. **Solusi:** `MC` menyelinap melewati `Crate` dan patroli `YellowGuard` menuju `PlateA` → berdiri di `PlateA` lalu tekan **`Q`** → `MC` *respawn* di `Spawn` (`P`), `YellowGuard` kembali ke posisi awal, dan `EchoClone` berjalan menuju `PlateA` lalu **diam menahannya** selama `10.0` detik (`Hold Final`) → `WireA` menyala hijau dan `GateG` terbuka → `MC` berlari lewat jalur kiri-atas masuk ke `GateG` → masuk ke `Out` (`E`).

---

## 1. Buat Scene `level_01.tscn` dari Template `contoh.tscn`

Scene `level_01.tscn` lama sudah dipindahkan menjadi `level_03.tscn`. Untuk memulai paling cepat sekaligus mendapat `TileSet` `16×16` yang sudah dikonfigurasi:

1. Buka `res://scenes/levels/contoh.tscn` di Godot Editor.
2. Klik **Scene → Save Scene As...** → simpan sebagai **`res://scenes/levels/level_01.tscn`**.
3. Di panel **Scene** (kiri):
   - Ubah nama root `contoh` menjadi **`Level01`**.
   - Ubah nama child `Layer` menjadi **`TileMapLayer`**.
   - Pastikan `Transform → Position` pada `Level01` dan `TileMapLayer` sama-sama `(0, 0)`.

---

## 2. Tambahkan Pencahayaan Ruangan (`CanvasModulate`)

1. Klik `Level01` → tekan `Ctrl + A` → tambahkan node **`CanvasModulate`**.
2. Di **Inspector**, atur **`Color`** menjadi **`Color(0.38, 0.42, 0.52, 1.0)`** agar ruangan redup atmosferik dan lampu `PointLight2D` pada karakter, gerbang, serta *pressure plate* menonjol.

---

## 3. Gambar Peta `15 × 11` di `TileMapLayer`

Klik **`TileMapLayer`** lalu buka tab **TileMap** di bagian bawah editor (`TileSet` dari `contoh.tscn` sudah memakai `tileset.png` dengan *Physics Layer 0* pada tile dinding):

1. **Isi Lantai:** Pilih tile **`(2, 2)`** (tile lantai abu-abu dengan paku sudut, tanpa collision) → gambar seluruh bagian dalam ruangan dari **`(1, 1)` sampai `(13, 9)`**.
2. **Gambar Dinding (`Physics Layer 0`):** Pilih tile dinding (misalnya `(0, 1)` atau `(1, 1)` yang memiliki kotak collision biru) → gambar di koordinat berikut:
   - **Dinding keliling luar:** baris `0`, baris `10`, kolom `0`, kolom `14`.
   - **Sekat ruang keluar `Out` (kanan atas):**
     - Kolom `9` dari baris `1` sampai `4` — **KECUALI `(9, 3)` biarkan tetap lantai `(2, 2)` untuk tempat `GateG`!**
     - Baris `5` dari kolom `9` sampai `13`.
   - **Sekat tengah (tempat bersembunyi dari `VisionCone`):**
     - `(4, 4)` dan `(5, 4)`
     - `(5, 7)` dan `(5, 8)`

---

## 4. Susun Semua Node di Panel Scene & Atur Posisinya

### A. Pahami Shortcut Tambah Node di Godot
Sebelum menambahkan node, **klik dulu node induknya (*parent*)** di panel **Scene** (kiri), lalu gunakan salah satu dari 2 shortcut ini:
* **`Ctrl + A` (*Add Child Node*):** Dipakai untuk membuat **node bawaan Godot yang masih kosong** (`Node2D`, `Marker2D`, `Line2D`, `AnimatedSprite2D`, `Camera2D`, `CanvasModulate`).
* **`Ctrl + Shift + A` (*Instantiate Child Scene*):** Dipakai untuk memasukkan **prefab `.tscn` yang sudah jadi** milik proyek (`mc.tscn`, `pressure_plate.tscn`, `bulkhead_gate.tscn`, `portal_gate.tscn`, `yellow_guard.tscn`, `facility_crate.tscn`, `soft_point_light.tscn`, `terminal.tscn`). *(Atau bisa juga drag file `.tscn` dari panel **FileSystem** langsung ke panel **Scene**.)*

### B. Hierarki Node yang Dibuat di Bawah `Level01`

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
├── TerminalLore                        [Ctrl+Shift+A -> terminal.tscn] (opsional)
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
    └── Crate3                          [klik Props -> Ctrl+Shift+A -> facility_crate.tscn]
```

### C. Tabel Cara Tambah & Koordinat Piksel (`Transform → Position`)
Klik tiap node yang sudah dibuat lalu ketik nilai `Position` berikut di **Inspector** agar tepat berada di tengah masing-masing tile:

| Node | Klik Induk | Shortcut | Yang Dipilih | Tile `(kol, brs)` | Position `(X, Y)` |
| :--- | :--- | :---: | :--- | :---: | :---: |
| **`CanvasModulate`** | `Level01` | `Ctrl + A` | `CanvasModulate` | — | `(0, 0)` |
| **`WireA`** | `Level01` | `Ctrl + A` | `Line2D` | — | `(0, 0)` |
| **`Spawn`** | `Level01` | `Ctrl + A` | `AnimatedSprite2D` | `(2, 7)` | `(40, 120)` |
| **`PortalLight`** | `Spawn` | `Ctrl + Shift + A` | `res://scenes/effects/soft_point_light.tscn` | — | `(0, 0)` |
| **`PlateA`** | `Level01` | `Ctrl + Shift + A` | `res://scenes/interactables/pressure_plate.tscn` | `(10, 7)` | `(168, 120)` |
| **`GateG`** | `Level01` | `Ctrl + Shift + A` | `res://scenes/interactables/bulkhead_gate.tscn` | `(9, 3)` | `(152, 56)` |
| **`Out`** | `Level01` | `Ctrl + Shift + A` | `res://scenes/interactables/portal_gate.tscn` | `(12, 3)` | `(200, 56)` |
| **`TerminalLore`** *(opsional)* | `Level01` | `Ctrl + Shift + A` | `res://scenes/interactables/terminal.tscn` | `(1, 1)` | `(24, 24)` |
| **`MC`** | `Level01` | `Ctrl + Shift + A` | `res://scenes/characters/mc.tscn` | `(2, 7)` | `(40, 120)` |
| **`Camera2D`** | `MC` | `Ctrl + A` | `Camera2D` | — | `(0, 0)` |
| **`PatrolPoints`** | `Level01` | `Ctrl + A` | `Node2D` | — | `(0, 0)` |
| **`WP1`** | `PatrolPoints` | `Ctrl + A` | `Marker2D` | `(6, 2)` | `(104, 40)` |
| **`WP2`** | `PatrolPoints` | `Ctrl + A` | `Marker2D` | `(6, 7)` | `(104, 120)` |
| **`WP3`** | `PatrolPoints` | `Ctrl + A` | `Marker2D` | `(8, 7)` | `(136, 120)` |
| **`YellowGuard`** | `Level01` | `Ctrl + Shift + A` | `res://scenes/characters/yellow_guard.tscn` | `(6, 3)` | `(104, 56)` |
| **`Props`** | `Level01` | `Ctrl + A` | `Node2D` | — | `(0, 0)` |
| **`Crate1`** | `Props` | `Ctrl + Shift + A` | `res://scenes/props/facility_crate.tscn` | `(3, 2)` | `(56, 40)` |
| **`Crate2`** | `Props` | `Ctrl + Shift + A` | `res://scenes/props/facility_crate.tscn` | `(7, 5)` | `(120, 88)` |
| **`Crate3`** | `Props` | `Ctrl + Shift + A` | `res://scenes/props/facility_crate.tscn` | `(7, 8)` | `(120, 136)` |

> [!TIP]
> Setelah `Ctrl + Shift + A`, nama node bawaan prefab (misalnya `PressurePlate`, `BulkheadGate`, `PortalGate`, `FacilityCrate`, `SoftPointLight`) tinggal klik dua kali atau tekan `F2` di panel Scene untuk diganti menjadi `PlateA`, `GateG`, `Out`, `Crate1..3`, dan `PortalLight` supaya mudah dikenali.

---

## 5. Konfigurasi `Spawn` (Titik Respawn)

`EchoRecorderComponent` mencari node bernama persis **`Spawn`** untuk titik *respawn* saat pemain menekan **`Q`** atau terkena guard.

1. Klik **`Spawn`** (`AnimatedSprite2D`) → di Inspector **`Sprite Frames`** → **New SpriteFrames**.
2. Buka panel **SpriteFrames** di bawah layar → klik ikon **Add frames from Sprite Sheet**:
   - Pilih `res://assets/sprites/sci_fi_facility/portal_spritesheet.png`
   - `Horizontal = 6`, `Vertical = 1` → pilih semua 6 frame → **Add 6 Frame(s)**.
   - Aktifkan **Autoplay on Load** (ikon `A` pada animasi `default`).
3. Klik **`Spawn/PortalLight`** (`soft_point_light.tscn`) → atur:
   - **`Color`**: `Color(0.25, 0.9, 1.0, 1.0)`
   - **`Energy`**: `1.2`
   - **`Texture Scale`**: `0.85`

---

## 6. Konfigurasi `MC`, Kamera (`GameCamera2D`), & Sistem Echo

1. Klik **`MC/Camera2D`**:
   - **`Zoom`**: `Vector2(4.685, 4.685)`
   - **`Script`**: pasang **`res://scripts/components/game_camera_2d.gd`** (agar *screen shake* saat `BulkheadGate` terbuka/tertutup atau saat mati aktif).
2. Klik **`MC/EchoRecorderComponent`** lalu atur di Inspector:
   - **`Max Echoes`**: `1`
   - **`Echo Replay Mode`**: **`Hold Final`** *(agar `EchoClone` berhenti diam di atas `PlateA`)*
   - **`Echo Hold Duration`**: **`10.0`** *(memberi waktu `10` detik bagi `MC` berlari dari `Spawn` ke `Out` sebelum Echo memudar)*
   - **`Reset World On Death`**: `true`
   - **`Respawn Invincibility Duration`**: `2.0`
   - **`Death Sfx`**: `res://assets/audio/sfx/free_game_sfx_sampler/09_SciFi_Portals_Magic/scifi_magic_teleport_01.wav`

---

## 7. Konfigurasi `PlateA`, `WireA`, `GateG`, dan `Out`

1. **`PlateA` (`pressure_plate.tscn`):**
   - Pengaturan bawaan prefab sudah sesuai (`Require Interact Key = false`, `Stay Pressed = false`, `Reset On Echo Loop = true`, `Collision Mask = 6` untuk Player + Echo).
   - Isi **`Press Sfx`** dengan `res://assets/audio/sfx/free_game_sfx_sampler/08_UI_Chimes_Confirm/ui_chime_confirm_01.wav`.
2. **`WireA` (`Line2D`):**
   - Pasang **`Script`**: `res://scripts/interactables/signal_wire.gd`.
   - Di Inspector **`Source Button`**: klik **Assign...** → pilih **`PlateA`**.
   - Di Inspector **`Points`**: tambah 3 titik untuk menghubungkan `PlateA` ke `GateG` di lantai:
     1. `Vector2(168, 120)`
     2. `Vector2(152, 120)`
     3. `Vector2(152, 56)`
3. **`GateG` (`bulkhead_gate.tscn`):**
   - Di Inspector **`Trigger Buttons`**: klik **Add Element** → **Assign...** → pilih **`PlateA`**.
   - Pastikan `Require All = true`, `Start Open = false`, `Reset On Echo Loop = true`.
4. **`Out` (`portal_gate.tscn`):**
   - Di Inspector **`Start Open`**: centang **`true`** *(karena akses ke `Out` sudah dikunci oleh `GateG`)*.
   - Di Inspector **`Next Scene`**: arahkan ke `res://scenes/levels/level_03.tscn` *(nanti ganti ke `level_02.tscn` setelah Level 2 siap)*.

---

## 8. Konfigurasi Patroli `YellowGuard`

1. Klik **`YellowGuard/GuardAIController`** di Inspector:
   - **`Patrol Waypoints`**: klik **Add Element** 3 kali → isi urut dengan **`WP1`**, **`WP2`**, **`WP3`**.
   - **`Reset Position On Echo`**: centang **`true`** *(wajib agar posisi guard selalu kembali ke `(6, 3)` saat `MC` menekan `Q`, sehingga timing puzzle tetap adil dan konsisten)*.
   - **`Tile Map Layers`**: klik **Add Element** → **Assign...** → pilih **`TileMapLayer`**.
2. *(Opsional)* Jika ingin menyesuaikan kecepatan atau jarak pandang di `GuardAIController`:
   - `Patrol Speed` = `46.0`, `Chase Speed` = `98.0`, `Vision Range` = `88.0`.

---

## 9. Dekorasi Opsional (`TerminalLore` & `Props`)

* **`TerminalLore` (`terminal.tscn` di `(24, 24)`):**
  - Di Inspector **`Log Lines`**, ubah teks menjadi petunjuk singkat sesuai Level 1, misalnya:
    `"[TERMINAL // GEMA_01] Injak pelat tekanan dan korbankan siklus [Q] agar gema menahan gerbang tetap terbuka."`
* **`Props`:**
  - `Crate1..3` (`facility_crate.tscn`) sudah memiliki `CollisionShape2D` dan `LightOccluder2D`, sehingga otomatis memblokir `VisionCone` `YellowGuard` sekaligus memberi tempat bersembunyi.
  - Anda juga bisa menambahkan `floor_doodad.tscn` atau `soft_point_light.tscn` warna amber (`#C89D54`) di dekat `PlateA` (`(168, 120)`) untuk memperjelas target visual.

---

## 10. Hubungkan Homescreen ke Level 1

Setelah `level_01.tscn` selesai dan siap dimainkan dari awal game:
1. Buka `res://scenes/ui/home_screen.tscn`.
2. Klik root **`HomeScreen`**.
3. Di Inspector, ubah **`Game Scene Path`** menjadi **`res://scenes/levels/level_01.tscn`**.

---

## 11. Uji Main (`F6`) & Troubleshooting

Tekan **`F6`** di `level_01.tscn` dan jalankan skenario lengkap ini:
1. Dari `Spawn` `(2, 7)`, amati patroli `YellowGuard` (`WP1 -> WP2 -> WP3`).
2. Saat guard bergerak ke atas (`WP1`), menyelinap lewat celah bawah `(7, 9)` di bawah `Crate3` menuju **`PlateA`** `(10, 7)`.
3. Berdiri di atas `PlateA` → `WireA` menyala hijau dan `GateG` terbuka → tekan **`Q`**.
4. `MC` kembali ke `Spawn`, `YellowGuard` reset ke `(6, 3)`, dan `EchoClone` berjalan ke `PlateA` lalu diam menahannya (`10` detik).
5. Begitu `GateG` terbuka kembali, lari lewat sisi kiri-atas (berlindung di balik `Crate1` jika guard menoleh ke kiri), masuk melalui **`GateG`** `(9, 3)`, dan sentuh **`Out`** `(12, 3)`.
6. Coba juga tekan **`R`** untuk memastikan reset ruangan lewat `GameManager` berjalan bersih.

### Masalah Umum & Solusi Cepat:
| Masalah | Penyebab & Solusi |
| :--- | :--- |
| **`Q` tidak respawn di `Spawn`** | Nama node tidak persis **`Spawn`** (huruf besar-kecil berpengaruh). |
| **Gema hilang sebelum `MC` sampai ke `Out`** | Naikkan **`Echo Hold Duration`** di `MC/EchoRecorderComponent` (misal dari `10.0` menjadi `14.0`). |
| **`GateG` langsung menutup saat `MC` baru jalan** | `Echo Replay Mode` masih `Loop Cycle` (harus **`Hold Final`**) atau `MC` menekan `Q` sebelum benar-benar menginjak `PlateA`. |
| **`YellowGuard` nyangkut / menembus crate** | Cek **`Tile Map Layers`** di `GuardAIController` sudah diisi `TileMapLayer`, dan `Crate1..3` berada di collision layer `1` (`World`). |
| **Masuk `Out` tidak pindah scene** | **`Next Scene`** di `Out` masih kosong, atau **`Start Open`** belum dicentang `true`. |
