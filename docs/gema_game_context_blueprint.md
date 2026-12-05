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
| **`R`** | **Robot Penjaga / Patrol** | Musuh yang berpatroli di area tertentu dan akan mengejar pemain atau Gema yang masuk jarak deteksi. |
| **`G`** | **Gerbang Terkunci (Bulkhead)** | Penghalang yang hanya terbuka jika syarat ruangan (Plate `A/B` atau Sakelar `S`) terpenuhi. |
| **`S`** | **Sakelar Keamanan** | Tuas/tombol interaksi untuk membuka gerbang keamanan. |
| **`T`** | **Terminal / Kontrol** | Titik interaksi log fasilitas, aktivasi sistem ruangan, atau pemicu *ending*. |
| **`E`** | **Pintu Keluar (Exit)** | Target penyelesaian level untuk lanjut ke ruangan berikutnya (atau *Ending Escape* di Level 5). |
| **`C`** | **Core ECHO** | Inti mesin di Level 5 sebagai pilihan alternatif (*Ending Reboot*). |
| **`L`** | **Jebakan Laser (`LaserTrap`)** | Sinar laser periodik (*Timed* dengan kedipan peringatan) atau terhubung tombol (*Switch-Controlled*). Mematikan bagi pemain hidup (memicu Gema), namun **aman ditembus oleh Gema (`EchoClone`)**. |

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

### Level 2 — DUA KEHIDUPAN (Multi-Echo Coordination)
* **Tujuan:** Menggunakan 2 Gema secara bersamaan untuk menahan Plate `A` dan Plate `B`.
* **Layout:** Ruangan terbagi tiga zona oleh dua dinding vertikal. `P` di kiri bawah, `A` (dan `T`) di kiri atas, `B` di koridor tengah, `G` di dinding kanan, dan `E` di sisi paling kanan.
* **Alur Solusi:** Rekam Gema 1 ke `A` (`Q`) → rekam Gema 2 ke `B` (`Q`) → kedua Gema aktif menahan `A` & `B` secara bersamaan → `G` terbuka → pemain berjalan menuju `E`.

### Level 3 — PENGALIH PERHATIAN (Stealth & Decoy)
* **Tujuan:** Menggunakan Gema untuk memancing Robot `R` menjauh dari Sakelar `S`.
* **Layout:** `P` di kiri bawah, `T` di kiri atas. Dinding vertikal memisahkan sisi kiri dan kanan dengan celah (*duct*) di bagian bawah menuju `D`. Di sisi kanan terdapat Robot `R` yang berpatroli dekat Sakelar `S`, dengan `G` dan `E` di kanan atas.
* **Alur Solusi:** Rekam Gema menyusuri jalur bawah menuju titik umpan `D` (`Q`) → Robot `R` mengejar Gema ke arah `D` → jalur menuju `S` aman → pemain mengaktifkan `S` untuk membuka `G` → masuk ke `E`.

### Level 4 — RUANG TANPA JALAN KELUAR (Mastery Puzzle)
* **Tujuan:** Mengombinasikan 3 Gema (Plate `A`, Plate `B`, dan umpan `D`) untuk mengoperasikan Terminal `T` lalu keluar.
* **Layout:** Ruangan simetris dengan dua dinding vertikal yang masing-masing memiliki gerbang `G`. `P` di kiri bawah, `A` di kiri atas, `D` di tengah bawah, Robot `R` berpatroli di tengah, `T` di tengah atas, serta `B` dan `E` di sisi kanan.
* **Alur Solusi:** Aktifkan Gema 1 di `A` + Gema 2 di `B` + Gema 3 sebagai umpan di `D` (menarik Robot `R`) → gerbang atas/tengah aktif → pemain mengakses Terminal `T` → menuju pintu keluar `E`.

### Level 5 — RUANG KONTROL / FINAL (Climax & Branching Ending)
* **Tujuan:** Membuat satu Gema terakhir, mengaktifkan Terminal `T`, lalu memilih salah satu dari dua *ending*.
* **Layout:** Mirip struktur Level 1 namun dengan percabangan di sisi kanan. `P` di kiri bawah, `A` di kiri tengah, dinding vertikal dengan gerbang `G` di tengah. Di balik `G` terdapat Terminal `T` yang bercabang ke dua titik akhir: `E` (kanan atas) dan `C` (kanan bawah).
* **Alur Solusi:** Buat Gema untuk menahan `A` (`Q`) → `G` terbuka → pemain masuk dan berinteraksi dengan Terminal `T` → memilih cabang:
  * **Ending A (Escape):** Menuju pintu keluar `E`.
  * **Ending B (Reboot):** Menuju Core ECHO `C`.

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