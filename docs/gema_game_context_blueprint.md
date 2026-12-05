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
| **`L` / `LS`** | **Jebakan Laser (`laser_trap.tscn`)** | `L` = *Timed Laser* (nyala-mati periodik + kedipan *Warning*); `LS` = *Switch-Controlled Laser* (mati saat tombol/plate/terminal aktif). Mematikan bagi `MC` hidup, **aman ditembus `EchoClone`**. |
| **`N`** | **Sensor Alarm (`noise_trap.tscn`)** | Saat diinjak `MC` atau `EchoClone`, membunyikan alarm & memanggil Guard terdekat via `on_acoustic_pulse`. Berbahaya saat stealth, tetapi **bisa jadi umpan Gema**. |
| **`X`** | **Zona Radioaktif (`toxic_zone.tscn`)** | Tong bocor + area racun yang membunuh `MC` jika terpapar `> exposure_limit` (`1.0s`), namun **aman ditahan `EchoClone`**. |
| **`DT`** | **Turret Dart (`dart_turret.tscn`)** | Menembakkan `DartProjectile` periodik lurus. Mematikan bagi `MC`, pecah di dinding/crate, dan opsional bisa **diblokir oleh `EchoClone`**. |
| **`SD`** | **Drone Pengawas (`security_drone.tscn`)** | Drone melayang (tidak terhalang crate rendah) dengan `VisionCone` berpatroli/berputar yang memicu alarm memanggil Guard terdekat. |

---

## 4. Desain Level & Checklist Elemen Wajib (Level 1–5)

> [!TIP]
> **Aturan Kerja Tim:** Setiap pembuat level **wajib memasukkan daftar prefab di bagian "Elemen Wajib"** dan menjaga **Alur Puzzle Inti** agar kurva kesulitan Level 1 → 5 konsisten. Bentuk tembok, penempatan *props* (`FacilityCrate`, `LabTable`, `FloorDoodad`), lampu aksen, serta variasi jebakan tambahan **bebas diimprovisasi** oleh masing-masing pembuat level.

### Ringkasan Elemen Wajib per Level

| Level | `Max Echoes` | Musuh Wajib | Jebakan / Rintangan Baru | Interactables Wajib |
| :--- | :---: | :--- | :--- | :--- |
| **Level 1** | `1` | 1× `YellowGuard` | `LaserTrap` (*Timed*) | `Spawn`, `PlateA`, `GateG`, `Out`, `Terminal` |
| **Level 2** | `2` | 1× `YellowGuard` | `LaserTrap` (*Switch*), **`ToxicZone`** | `Spawn`, `PlateA`, `PlateB`, `GateG`, `Out`, `Terminal` |
| **Level 3** | `2` | 1× **`OrangeGuard`** | **`NoiseTrap`**, `LaserTrap` (*Timed*) | `Spawn`, `InteractButton` (`S`), `GateG`, `Out`, `Terminal` |
| **Level 4** | `3` | `YellowGuard` + `OrangeGuard` | **`DartTurret`**, **`SecurityDrone`**, `LaserTrap` (*Switch*) | `Spawn`, `PlateA`, `PlateB`, `GateG1`, `GateG2`, `Terminal`, `Out` |
| **Level 5** | `2` | 1× `OrangeGuard` | `SecurityDrone`, `LaserTrap` (*Timed* + *Switch*) | `Spawn`, `PlateA`, `GateG`, `Terminal` Final, `Out` (`escape`), `EchoCore` (`reboot`) |

---

### Level 1 — PENGORBANAN PERTAMA *(Stealth, Timed Laser, & 1 Echo)*
* **Elemen Wajib:** `Spawn` + `MC` (`Max Echoes = 1`, `Hold Final`, `12.0s`), 1× `YellowGuard`, 2× `LaserTrap` (*Timed*), 1× `PressurePlate` (`PlateA`), 1× `BulkheadGate` (`GateG`), 1× `PortalGate` (`Out`), `SignalWire`, `Terminal` (lore), `FacilityCrate` (cover).
* **Alur Puzzle Inti:** Menyelinap melewati `YellowGuard` & `LaserTrap` menuju `PlateA` → tekan **`Q`** → `EchoClone` (kebal laser) menahan `PlateA` sehingga `GateG` terbuka → `MC` menerobos jalan pintas `LaserTrap` → `GateG` → `Out`.
* **Improvisasi Bebas:** Dekorasi lab, posisi crate, dan teks lore `Terminal` (lihat detail lengkap di `docs/panduan_level_01.md`).

---

### Level 2 — DUA KEHIDUPAN *(2 Echoes, Switch Laser, & Zona Radioaktif)*
* **Elemen Wajib:** `Spawn` + `MC` (`Max Echoes = 2`, `Hold Final`, `14.0s`), 1× `YellowGuard`, 1× `LaserTrap` (*Switch-Controlled*, `Invert Trigger = true`), 1× `LaserTrap` (*Timed*), **1× `ToxicZone`** (letakkan dekat `PlateB` agar hanya Echo yang aman menahannya lama), 2× `PressurePlate` (`PlateA`, `PlateB`), 1× `BulkheadGate` (`GateG`, `Require All = true` untuk `A + B`), 1× `PortalGate` (`Out`), `SignalWire`.
* **Alur Puzzle Inti:**
  1. Gema 1 menahan `PlateA` → mematikan `SwitchLaser` yang mengunci akses ke `PlateB`.
  2. `MC` masuk ke zona beracun (`ToxicZone`), menginjak `PlateB`, lalu tekan `Q` sebelum paparan habis (atau mati oleh racun tepat di atas `PlateB`) → Gema 2 menahan `PlateB` tanpa mati.
  3. Kedua plate aktif bersamaan → `GateG` terbuka → `MC` menghindari `YellowGuard` & `TimedLaser` menuju `Out`.
* **Improvisasi Bebas:** Tata letak ruangan 3-zona, penempatan `ToxicZone` tambahan, atau `Rigged Trap Plate` opsional.

---

### Level 3 — PENGALIH PERHATIAN *(OrangeGuard & Umpan NoiseTrap)*
* **Elemen Wajib:** `Spawn` + `MC` (`Max Echoes = 2`, `Hold Final`, `12.0s`), **1× `OrangeGuard`** (`chase = 104`, `vision = 96`), **1–2× `NoiseTrap`** (di area umpan `D`), 1× `LaserTrap` (*Timed*), 1× `InteractButton` (`S`, tekan `E`, `Stay Pressed = true`), 1× `BulkheadGate` (`GateG`), 1× `PortalGate` (`Out`), `Terminal`.
* **Alur Puzzle Inti:**
  1. Rekam Gema 1 melewati `LaserTrap` menuju **`NoiseTrap`** di sisi berlawanan dari Sakelar `S` → saat replay, Gema 1 memicu `NoiseTrap` yang memanggil `OrangeGuard` menjauh.
  2. Saat jalur atas kosong, `MC` menyelinap menekan **`E`** di Sakelar `S` → `GateG` terbuka → kabur ke `Out`.
* **Improvisasi Bebas:** Jumlah lorong *stealth*, posisi crate/meja, serta pemasangan `NoiseTrap` kedua sebagai jebakan murni di jalur `MC`.

---

### Level 4 — RUANG TANPA JALAN KELUAR *(Mastery: 3 Echoes, Dual Guards, Turret & Drone)*
* **Elemen Wajib:** `Spawn` + `MC` (`Max Echoes = 3`, `Hold Final`, `16.0s`), 1× `YellowGuard` + 1× `OrangeGuard`, **1–2× `DartTurret`**, **1× `SecurityDrone`**, 1× `LaserTrap` (*Switch-Controlled*), 2× `PressurePlate` (`PlateA`, `PlateB`), 2× `BulkheadGate` (`G1`, `G2`), 1× `Terminal` (`Reset On Echo Loop = false`, mematikan `SwitchLaser` & menjadi syarat `G2`), 1× `PortalGate` (`Out`).
* **Alur Puzzle Inti:**
  1. Gema 1 menahan `PlateA` untuk membuka `G1` ke area tengah.
  2. Gema 2 dipakai memancing Guard (atau memblokir `DartTurret` dengan `Blocked By Echo = true`) agar `MC` bisa menghindari `SecurityDrone` dan mengaktifkan `Terminal T` (`SwitchLaser` mati).
  3. Gema 3 menahan `PlateB` → `G2` terbuka (`Require All` untuk `PlateB + T`) → `MC` lolos ke `Out`.
* **Improvisasi Bebas:** Arah tembak `DartTurret`, rute patroli `SecurityDrone`, dan boleh menambahkan `NoiseTrap` / `ToxicZone` di jalur alternatif.

---

### Level 5 — RUANG KONTROL / FINAL *(Climax, Plot Twist, & Branching Ending)*
* **Elemen Wajib:** `Spawn` + `MC` (`Max Echoes = 2`, `Hold Final`, `16.0s`), 1× `OrangeGuard`, 1× `SecurityDrone`, 2× `LaserTrap` (*Timed*, koridor masuk) + 2× `LaserTrap` (*Switch-Controlled*, mengunci cabang ending), 1× `PressurePlate` (`PlateA`), 1× `BulkheadGate` (`GateG` menuju Ruang Inti), 1× `Terminal` Final (mengungkap *plot twist* & mematikan 2 *SwitchLaser* cabang ending), 1× `PortalGate` (`ending_id = &"escape"`), 1× `EchoCore` (`echo_core.tscn`, `ending_id = &"reboot"`).
* **Alur Puzzle Inti:**
  1. Gema 1 menahan `PlateA` untuk membuka `GateG` ke Ruang Inti (dan Gema 2 opsional untuk mengalihkan `OrangeGuard` / `SecurityDrone`).
  2. `MC` menerobos koridor *Timed Laser* masuk ke `GateG` → berinteraksi dengan **Terminal Final `T`** → kedua *SwitchLaser* mati → pemain memilih:
     * **Ending A (Escape):** Masuk ke `PortalGate` (`Out`).
     * **Ending B (Reboot):** Masuk ke `EchoCore` (`C`).
* **Improvisasi Bebas:** Atmosfer ruang final (pencahayaan dramatis, dekorasi `robot_debris`, `lab_table`, dan kalimat *plot twist* di `Log Lines` Terminal Final).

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
│   ├── characters/     # mc.tscn, echo_clone.tscn, yellow_guard.tscn, orange_guard.tscn,
│   │                   # security_drone.tscn
│   ├── interactables/  # pressure_plate.tscn, interact_button.tscn, bulkhead_gate.tscn,
│   │                   # laser_trap.tscn, noise_trap.tscn, toxic_zone.tscn,
│   │                   # dart_turret.tscn, dart_projectile.tscn,
│   │                   # portal_gate.tscn, terminal.tscn, echo_core.tscn
│   ├── props/          # facility_crate.tscn, lab_table.tscn, lab_barrel.tscn, floor_doodad.tscn
│   └── levels/         # level_01.tscn s/d level_05.tscn, contoh.tscn
└── scripts/
    ├── autoload/       # game_manager.gd (reset R, fade transisi, Toast UI, statistik run)
    ├── components/     # echo_recorder_component.gd, echo_clone.gd, guard_ai_controller.gd,
    │                   # security_drone.gd, astar_grid_navigator.gd, kill_zone_component.gd,
    │                   # game_camera_2d.gd
    └── interactables/  # interact_button.gd, bulkhead_gate.gd, laser_trap.gd, noise_trap.gd,
                        # toxic_zone.gd, dart_turret.gd, dart_projectile.gd,
                        # portal_gate.gd, signal_wire.gd, terminal_interactable.gd
```

### Catatan Implementasi Kunci
* **Modularitas Puzzle:** Gunakan *Godot Signals* (`toggled`, `pressed`, `opened`, `closed`) pada `InteractButton` / `PressurePlate` yang dihubungkan lewat Inspector ke `BulkheadGate`, `PortalGate`, `LaserTrap`, dan `SignalWire` tanpa perlu menulis ulang skrip per level.
* **Sistem Rekaman & Decay:** `EchoRecorderComponent` menyimpan array posisi, animasi, dan input interaksi tiap `_physics_process`, lalu mengirimnya ke `EchoClone` (mode `HOLD_FINAL` dengan `echo_hold_duration` atau `LOOP_CYCLE`) saat `Q` ditekan atau `MC` terbunuh oleh Guard/Laser.
* **5 Collision Layers Resmi (`project.godot`):** Layer 1 `World`, Layer 2 `Player`, Layer 3 `Echo`, Layer 4 `Enemy`, Layer 5 `Interactable` — memastikan `EchoClone` tidak menghalangi `MC` dan kebal terhadap `KillZoneComponent` (Guard & `LaserTrap`), namun tetap dapat mengaktifkan `PressurePlate` dan memancing `GuardAIController`.