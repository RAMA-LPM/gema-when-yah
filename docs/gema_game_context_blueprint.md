# GEMA — Game Context & Technical Blueprint

Dokumen ini berfungsi sebagai *single source of truth* (konteks utama) bagi AI Agent dan developer untuk memahami konsep, mekanik, narasi, arah visual, serta desain level game **GEMA** yang dibangun menggunakan **Godot Engine (GDScript)**.

---

## 1. Project Overview

* **Judul:** GEMA
* **Genre:** Top-Down Atmospheric Horror / Puzzle
* **Engine:** Godot Engine (2D, GDScript)
* **Perspektif:** Top-down 2D berbasis *tile grid* (`15 × 11` tile per ruangan)
* **Core Hook:** *"Kematian meninggalkan jejak. Gunakan gema dari percobaan sebelumnya untuk membuka jalan."*
* **Premis & Lore:** Pemain berperan sebagai seorang operator di dalam fasilitas gelap yang terisolasi. Untuk memecahkan teka-teki ruangan, pemain harus mengorbankan diri agar sistem menciptakan **"Gema" (Echo)**—rekaman pergerakan fisik dari siklus sebelumnya. *Plot twist* utamanya: operator yang dimainkan sejak awal bukanlah manusia baru yang utuh, melainkan hasil rekonstruksi berulang dari data percobaan dan kematian sebelumnya oleh mesin **ECHO**.

---

## 2. Core Gameplay & Mechanics

### Kontrol Dasar
* `WASD` / Arrow Keys : Bergerak (top-down)
* `Q` : **Korban Diri / Akhiri Rekaman** — Menghentikan siklus saat ini, mengubah rekaman gerakan terakhir menjadi entitas **Gema (Echo)**, dan melakukan *respawn* pemain di titik `P`.
* `E` : Interaksi (Terminal `T`, Sakelar `S`, Core `C`)
* `R` : Reset Ruangan (menghapus semua gema & mengulang level dari awal)

### Sistem Gema (Echo System)
1. Saat pemain mulai bergerak dari titik spawn (`P`), sistem merekam posisi/input pemain setiap *frame* atau *tick*.
2. Ketika pemain menekan `Q` (korban diri), pemain kembali muncul di `P`, sementara sebuah entitas **Gema** muncul dan memutar ulang jalur rekaman tersebut secara *loop* atau berhenti di titik akhir (seperti menahan *pressure plate*).
3. Beberapa level membutuhkan lebih dari satu Gema aktif secara bersamaan (Level 2 & Level 4).
4. Gema dapat berinteraksi dengan objek fisik (*pressure plate* `A/B`) dan memicu aggro/perhatian musuh (Robot penjaga `R`).

---

## 3. Legenda Entitas & Aturan Ruangan

Semua level dirancang di atas kanvas konseptual berukuran **`15 × 11` tile** (skala dan posisi dapat disesuaikan saat *blockout* di Godot). Dinding berwarna abu-abu bersifat solid (*impassable*).

| Kode | Nama Entitas | Fungsi / Perilaku |
| :--- | :--- | :--- |
| **`P`** | **Player Spawn** | Titik awal pemain muncul dan titik *respawn* setelah menekan `Q`. |
| **`A` / `B`** | **Pressure Plate** | Tombol lantai yang harus ditahan (oleh pemain atau Gema) untuk membuka gerbang/sistem. |
| **`D`** | **Titik Umpan Gema** | Area/jalur strategis untuk menempatkan Gema agar memancing perhatian robot. |
| **`R` / `RO`** | **Guard Patrol (`YellowGuard` / `OrangeGuard`)** | Musuh dengan `GuardAIController` (*VisionCone*, A\* pathfinding). `YellowGuard` (`R`) standar (`chase = 98`); `OrangeGuard` (`RO`) elit lebih cepat & jarak pandang lebih luas (`chase = 104`, `vision = 96`). |
| **`G`** | **Gerbang Terkunci (`BulkheadGate`)** | Penghalang fisik solid + *light occluder* yang hanya terbuka jika syarat ruangan (`PressurePlate` `A/B` atau Sakelar `S`) terpenuhi. |
| **`S`** | **Sakelar Keamanan (`InteractButton`)** | Tombol interaksi tekan `E` (`stay_pressed = true`) untuk membuka gerbang/sistem. |
| **`T`** | **Terminal / Kontrol (`Terminal`)** | Titik interaksi log fasilitas (tampil di Toast UI `GameManager`), aktivasi sistem ruangan, atau pemicu *ending*. |
| **`E`** | **Pintu Keluar (`PortalGate`)** | Target penyelesaian level untuk lanjut ke ruangan berikutnya (atau *Ending Escape* di Level 5). |
| **`C`** | **Core ECHO (`EchoCore`)** | Inti mesin di Level 5 sebagai pilihan alternatif (*Ending Reboot*). |
| **`L` / `LS`** | **Jebakan Laser (`LaserTrap`)** | `L` = *Timed Laser* (nyala-mati periodik dengan kedipan kuning *Warning*); `LS` = *Switch-Controlled Laser* (mati saat tombol/plate/terminal terkait aktif). Mematikan bagi `MC` hidup (memicu Gema), namun **aman ditembus `EchoClone`**. |

> **Rencana Pengembangan Jebakan Lanjutan (Level 2–4):** Selain `LaserTrap`, aset proyek juga mendukung *Sensor Alarm / Tripwire* (`noisemaker_small_spritesheet.png` — memanggil Guard saat terinjak, bisa dipakai sebagai umpan Gema) dan *Toxic / Radioactive Zone* (`radioactive_barrel.png` — mematikan bagi `MC` yang diam terlalu lama, aman ditahan `EchoClone`).

---

## 4. Desain Level (Blueprint Level 1–5)

### Level 1 — PENGORBANAN PERTAMA (Stealth, Jebakan Laser, & Pengorbanan Gema)
* **Tujuan:** Menyelinap melewati patroli `YellowGuard` (`R`) dan jebakan *Timed Laser* (`L2`), meninggalkan 1 Gema di atas `PlateA` (`A`) untuk membuka gerbang `G`, lalu menerobos jalan pintas *Timed Laser* (`L1`) menuju pintu keluar `E`.
* **Layout (3 Zona, `15 × 11` tile):**
  * **Zona Kiri (Aman):** `P` (`Spawn`) di kiri bawah, `T` (`Terminal`) di kiri atas.
  * **Zona Tengah (Arena Stealth):** Dijaga patroli Robot/Guard `R` dengan `Crate` cover; terhubung melalui 3 jalur termasuk jalan pintas *Timed Laser* `L1` di atas.
  * **Zona Kanan:** Kanan atas berisi ruang keluar `E` yang terkunci oleh `BulkheadGate` `G`; kanan bawah berisi ruang `PlateA` (`A`) yang mulut lorongnya dijaga *Timed Laser* `L2`.
* **Alur Solusi:** `P` → menyelinap lewat jalur bawah melewati `R` → tunggu `L2` mati lalu injak `A` → tekan `Q` (korban diri) → *respawn* di `P` → `EchoClone` (kebal laser) menembus `L2` dan menahan `A` (`Hold Final`) sehingga `G` terbuka → pemain menerobos jalan pintas `L1` (saat laser mati) → melewati `G` → masuk ke `E`.

### Level 2 — DUA KEHIDUPAN (Multi-Echo & Switch-Controlled Laser)
* **Mekanik Baru:** **2 Gema aktif bersamaan (`max_echoes = 2`)** + **`LaserTrap` mode `SWITCH_CONTROLLED` (`LS`)**.
* **Tujuan:** Menempatkan Gema 1 di `PlateA` untuk mematikan `SwitchLaser` (`LS`), lalu menempatkan Gema 2 di `PlateB` agar `GateG` (`require_all = true` untuk `A + B`) terbuka.
* **Setting Kunci:** `MC/EchoRecorderComponent` → `Max Echoes = 2`, `Echo Replay Mode = Hold Final`, `Echo Hold Duration = 14.0`; `LS` → `Mode = SWITCH_CONTROLLED`, `Trigger Buttons = [PlateA]`, `Invert Trigger = true`; `GateG` → `Trigger Buttons = [PlateA, PlateB]`, `Require All = true`.
* **Denah (`15 × 11` tile):**
```text
    0 1 2 3 4 5 6 7 8 9 0 1 2 3 4
 0  # # # # # # # # # # # # # # #
 1  # T . A # . . . . # . . . . #   P  = Spawn & MC (1, 8)
 2  # . . . # . C . . # . . . . #   A  = PlateA (3, 1) -> matikan LS & syarat 1 G
 3  # . . . L1. . . . G . . E . #   B  = PlateB (7, 8) -> syarat 2 G
 4  # . C . # . R . . # . . . . #   LS = SwitchLaser (5, 7) -> mati saat A aktif
 5  # . . . # . . . . # # # # # #   L1 = TimedLaser (4, 3) -> jalan pintas atas
 6  # . . . # # # # # # . . . . #   G  = GateG (9, 3) -> butuh A + B
 7  # . . . . LS. . . # . . . . #   E  = Out (12, 3)
 8  # P . . # # . B . # . . . . #   R  = YellowGuard patrol (6, 2) <-> (6, 5)
 9  # . . . # . . . . # . . . . #   C  = FacilityCrate
10  # # # # # # # # # # # # # # #
```
* **Alur Solusi:** Rekam **Gema 1** berjalan ke `A` (`Q`) → Gema 1 menahan `A` sehingga `LS` mati → `MC` lewat `(4, 7) → LS (5, 7)` menuju `B` lalu tekan `Q` (merekam **Gema 2**) → kini Gema 1 di `A` dan Gema 2 di `B` aktif bersamaan sehingga `G` terbuka → `MC` menerobos `L1` (saat laser mati), menghindari `R`, lalu masuk `G → E`.

---

### Level 3 — PENGALIH PERHATIAN (Stealth, OrangeGuard, & Decoy)
* **Mekanik Baru:** **`OrangeGuard` (`RO`)** yang lebih cepat (`chase = 104`) & bermata lebih tajam (`vision = 96`) + **Taktik Umpan Gema (`D`)** + **Sakelar Tekan `E` (`S`)**.
* **Tujuan:** Mengalihkan perhatian `OrangeGuard` ke titik umpan `D` lewat koridor laser bawah agar `MC` bisa mengaktifkan Sakelar `S` dengan aman lalu kabur ke `G → E`.
* **Setting Kunci:** `MC/EchoRecorderComponent` → `Max Echoes = 2`, `Echo Replay Mode = Hold Final`, `Echo Hold Duration = 12.0`; `S` (`interact_button.tscn`) → `Require Interact Key = true`, `Stay Pressed = true`; `OrangeGuard/GuardAIController` → `Reset Position On Echo = true`.
* **Denah (`15 × 11` tile):**
```text
    0 1 2 3 4 5 6 7 8 9 0 1 2 3 4
 0  # # # # # # # # # # # # # # #
 1  # T . . # . . . . # . . . . #   P  = Spawn & MC (1, 8)
 2  # . . . # . . C . G . . E . #   T  = TerminalLore (1, 1)
 3  # . . . . . . . . # . . . . #   S  = InteractButton tekan E (12, 6) -> buka G
 4  # . C . # . . . . # # # # # #   G  = GateG (9, 2) -> kunci ruang E
 5  # . . . # . RO. . . . . . . #   E  = Out (12, 2)
 6  # . . . # . . C . . . . S . #   RO = OrangeGuard patrol (6, 3) <-> (10, 5)
 7  # . . . # # # . . # # . . . #   L1 = TimedLaser (4, 8) -> jalur umpan bawah
 8  # P . . L1. . . . . . . D . #   D  = Titik Umpan Gema (12, 8)
 9  # . . . # . . . . . . . . . #   C  = FacilityCrate
10  # # # # # # # # # # # # # # #
```
* **Alur Solusi:** Rekam **Gema 1** melewati `L1 (4, 8)` menuju titik umpan `D (12, 8)` (`Q`) → setelah *respawn*, Gema 1 menembus `L1` ke `D` dan memancing `RO` turun mengejarnya ke pojok kanan bawah → `MC` menyelinap lewat celah atas `(4, 3)` menuju `S (12, 6)`, tekan `E` untuk membuka `G` → berlari ke `G (9, 2) → E (12, 2)`. *(Alternatif: jika `MC` sempat menekan `S` sebelum terkejar `RO`, Gema 2 otomatis mengulang aksi tekan `S` sementara `MC` sudah menunggu di depan `G`.)*

---

### Level 4 — RUANG TANPA JALAN KELUAR (Mastery Puzzle: 3 Echoes + Dual Guards)
* **Mekanik Baru:** **3 Gema simultan (`max_echoes = 3`)** + **2 Guard sekaligus (`YellowGuard` + `OrangeGuard`)** + **2 Gerbang (`G1`, `G2`)** + **`Terminal` aktivasi (`T`)**.
* **Tujuan:** Menggabungkan seluruh mekanik (menahan `PlateA`, memancing Guard di `D`, meretas `Terminal T` untuk mematikan `SwitchLaser LS`, dan menahan `PlateB`) untuk membuka pintu keluar `G2 → E`.
* **Setting Kunci:** `MC/EchoRecorderComponent` → `Max Echoes = 3`, `Echo Replay Mode = Hold Final`, `Echo Hold Duration = 16.0`; `Terminal T` → `Reset On Echo Loop = false` (sekali diretas, `LS` tetap mati di siklus berikutnya); `G1` → `[PlateA]`; `G2` → `[PlateB, T]` (`Require All = true`).
* **Denah (`15 × 11` tile):**
```text
    0 1 2 3 4 5 6 7 8 9 0 1 2 3 4
 0  # # # # # # # # # # # # # # #
 1  # A . . # . T . . # . . . . #   P  = Spawn & MC (1, 8)
 2  # . . . # . . . . G2. . E . #   A  = PlateA (1, 1) -> buka G1
 3  # . C . G1. . C . # . . . . #   B  = PlateB (12, 8) -> syarat 1 G2
 4  # . . . # . R . . # # # # # #   T  = Terminal (6, 1) -> matikan LS & syarat 2 G2
 5  # . . . # . . . . . LS. . . #   G1 = BulkheadGate (4, 3) -> akses zona tengah
 6  # . . . # . . C . # # . RO. #   G2 = BulkheadGate (9, 2) -> kunci ruang E
 7  # . . . # # #L1 # # . . . . #   L1 = TimedLaser (7, 7) -> jalur umpan D
 8  # P . . . . . D . # . . B . #   LS = SwitchLaser (10, 5) -> mati saat T aktif
 9  # . . . # . . . . # . . . . #   R  = YellowGuard (6, 4), RO = OrangeGuard (12, 6)
10  # # # # # # # # # # # # # # #   D  = Titik Umpan (7, 8)
```
* **Alur Solusi:**
  1. Rekam **Gema 1** menahan `A (1, 1)` → `G1` terbuka.
  2. Rekam **Gema 2** menyusuri jalur bawah ke `D (7, 8)` untuk menarik perhatian `R` ke arah selatan.
  3. Masuk lewat `G1`, aktifkan `Terminal T (6, 1)` (`LS` mati permanen + syarat 1 `G2`), lalu menyelinap melewati `LS (10, 5)` dan `RO` menuju `B (12, 8)` → tekan `Q` untuk membuat **Gema 3**.
  4. Kini Gema 1 membuka `G1`, Gema 2 mengalihkan `R`, dan Gema 3 menembus `LS` untuk menahan `B` → `G2` terbuka → `MC` berlari lewat `G1 → G2 → E`.

---

### Level 5 — RUANG KONTROL / FINAL (Climax, Plot Twist, & Branching Ending)
* **Tujuan:** Melewati koridor *Timed Laser* ganda (`L1`, `L2`) dan `OrangeGuard` terakhir untuk masuk ke Ruang Inti ECHO, membaca kebenaran di `Terminal T`, lalu memilih salah satu dari dua *ending*.
* **Setting Kunci:** `MC/EchoRecorderComponent` → `Max Echoes = 2`, `Echo Replay Mode = Hold Final`, `Echo Hold Duration = 16.0`; `G` → `[PlateA]`; `LS1` & `LS2` (`Orientation = HORIZONTAL`, `Mode = SWITCH_CONTROLLED`, `Trigger Buttons = [T]`, `Invert Trigger = true`); `E` (`PortalGate`, `ending_id = &"escape"`); `C` (`echo_core.tscn`, `ending_id = &"reboot"`).
* **Denah (`15 × 11` tile):**
```text
    0 1 2 3 4 5 6 7 8 9 0 1 2 3 4
 0  # # # # # # # # # # # # # # #
 1  # . . . # . . . . # . . . . #   P   = Spawn & MC (1, 8)
 2  # . A . # . C . . # . . E . #   A   = PlateA (2, 2) -> buka G
 3  # . . . L1. . . . # #LS1# # #   L1  = TimedLaser (4, 3)
 4  # . C . # . RO. . # . . . . #   L2  = TimedLaser (4, 7)
 5  # . . . # . . . . G . T . . #   G   = BulkheadGate (9, 5) -> masuk Ruang Inti
 6  # . . . # . C . . # . . . . #   T   = Terminal Final (11, 5) -> matikan LS1 & LS2
 7  # . . . L2. . . . # #LS2# # #   LS1 = SwitchLaser Horizontal (11, 3) -> akses E
 8  # P . . # . . . . # . . C . #   LS2 = SwitchLaser Horizontal (11, 7) -> akses C
 9  # . . . # . . . . # . . . . #   E   = Out / Ending A Escape (12, 2)
10  # # # # # # # # # # # # # # #   C   = EchoCore / Ending B Reboot (12, 8)
```
* **Alur Solusi:** Rekam **Gema 1** menahan `A (2, 2)` (`Q`) sehingga `G (9, 5)` terbuka → *(opsional)* gunakan **Gema 2** menerobos `L2 (4, 7)` untuk memancing `RO` ke bawah → `MC` menerobos `L1 (4, 3)` saat laser mati dan masuk ke Ruang Inti lewat `G (9, 5)` → berinteraksi dengan **Terminal Final `T (11, 5)`** (mengungkap *plot twist* & mematikan `LS1` dan `LS2`) → memilih cabang akhir:
  * **Ending A (Escape):** Naik melewati `(11, 3)` menuju pintu keluar `E`.
  * **Ending B (Reboot):** Turun melewati `(11, 7)` menuju Core ECHO `C`.

---

## 5. Art Direction & UI/UX

### Palet Warna Utama
* **Void Black (Background):** `#090B0E`
* **Faded Bone (Teks Utama / Logo):** `#D4D7DD`
* **Echo Ash (Teks Sekunder / Jejak Gema):** `#6E7681`
* **Signal Amber (Aksen Interaktif / Indikator / Node):** `#C89D54`

### Homescreen (Main Menu)
* **Visual:** Latar hitam pekat dengan *floor grid* perspektif redup, cahaya *spotlight* halus di tengah-bawah, *radial vignette* gelap di pinggir, serta jalur putus-putus (*echo trace*) menuju titik *Signal Amber* dan penanda `+`.
* **Logo:** Teks `GEMA` dengan lapisan bayangan memudar ke bawah (efek gema).
* **Menu Navigasi:** Minimalis di bagian tengah-bawah:
  * `Mulai` (memuat Level 1)
  * `Keluar` (menutup aplikasi)
  * Dilengkapi `menu_focus_indicator` (titik/garis tipis warna *Signal Amber*) yang berpindah sesuai fokus mouse/keyboard.

---

## 6. Panduan Arsitektur Godot (Untuk AI Agent)

### Struktur Folder yang Disarankan
```text
res://
├── assets/
│   ├── ui/homescreen/  # logo_gema.svg
│   ├── sprites/        # sci_fi_facility/, robot_lab/
│   └── audio/sfx/      # free_game_sfx_sampler/ (UI, laser, portal, alarm, footstep)
├── scenes/
│   ├── ui/             # home_screen.tscn
│   ├── characters/     # mc.tscn, echo_clone.tscn, yellow_guard.tscn, orange_guard.tscn
│   ├── interactables/  # pressure_plate.tscn, interact_button.tscn, bulkhead_gate.tscn,
│   │                   # laser_trap.tscn, portal_gate.tscn, terminal.tscn, echo_core.tscn
│   ├── props/          # facility_crate.tscn, lab_table.tscn, lab_barrel.tscn, floor_doodad.tscn
│   └── levels/         # level_01.tscn s/d level_05.tscn, contoh.tscn
└── scripts/
    ├── autoload/       # game_manager.gd (reset R, fade transisi, Toast UI, statistik run)
    ├── components/     # echo_recorder_component.gd, echo_clone.gd, guard_ai_controller.gd,
    │                   # astar_grid_navigator.gd, kill_zone_component.gd, game_camera_2d.gd
    └── interactables/  # interact_button.gd, bulkhead_gate.gd, laser_trap.gd,
                        # portal_gate.gd, signal_wire.gd, terminal_interactable.gd
```

### Catatan Implementasi Kunci
* **Modularitas Puzzle:** Gunakan *Godot Signals* (`toggled`, `pressed`, `opened`, `closed`) pada `InteractButton` / `PressurePlate` yang dihubungkan lewat Inspector ke `BulkheadGate`, `PortalGate`, `LaserTrap`, dan `SignalWire` tanpa perlu menulis ulang skrip per level.
* **Sistem Rekaman & Decay:** `EchoRecorderComponent` menyimpan array posisi, animasi, dan input interaksi tiap `_physics_process`, lalu mengirimnya ke `EchoClone` (mode `HOLD_FINAL` dengan `echo_hold_duration` atau `LOOP_CYCLE`) saat `Q` ditekan atau `MC` terbunuh oleh Guard/Laser.
* **5 Collision Layers Resmi (`project.godot`):** Layer 1 `World`, Layer 2 `Player`, Layer 3 `Echo`, Layer 4 `Enemy`, Layer 5 `Interactable` — memastikan `EchoClone` tidak menghalangi `MC` dan kebal terhadap `KillZoneComponent` (Guard & `LaserTrap`), namun tetap dapat mengaktifkan `PressurePlate` dan memancing `GuardAIController`.