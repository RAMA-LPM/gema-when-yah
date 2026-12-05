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

---

## 4. Desain Level (Blueprint Level 1–5)

### Level 1 — PENGORBANAN PERTAMA (Tutorial Mekanik Dasar)
* **Tujuan:** Meninggalkan 1 Gema di atas Plate `A` untuk membuka gerbang `G`.
* **Layout:** Ruangan terbagi dua oleh dinding vertikal dengan satu gerbang `G` di tengah. `P` di kiri bawah, `A` di kiri tengah, `T` (opsional/lore) di kiri atas, dan `E` di kanan tengah.
* **Alur Solusi:** `P` → jalan ke `A` → tekan `Q` (korban diri) → *respawn* di `P` → Gema menahan `A` sehingga `G` terbuka → pemain melewati `G` → masuk ke `E`.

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
│   ├── ui/             # bg_homescreen.png, logo_gema.png, menu_focus_indicator.png
│   ├── sprites/        # tileset, player, echo, robot, interactive objects
│   └── audio/          # ambience, sfx_step, sfx_sacrifice, sfx_gate, sfx_ui
├── scenes/
│   ├── ui/             # Homescreen.tscn, HUD.tscn, EndingScreen.tscn
│   ├── entities/       # Player.tscn, Echo.tscn, PatrolRobot.tscn
│   ├── interactables/  # PressurePlate.tscn, Gate.tscn, Switch.tscn, Terminal.tscn, ExitDoor.tscn
│   └── levels/         # Level1.tscn s/d Level5.tscn
└── scripts/
    ├── autoload/       # GameManager.gd (state siklus, transisi level, data ending)
    └── components/     # RecorderComponent.gd, EchoPlaybackComponent.gd
```

### Catatan Implementasi Kunci
* **Modularitas Puzzle:** Gunakan *Godot Signals* (`plate_pressed`, `plate_released`, `switch_activated`) yang dihubungkan ke node `Gate` agar kombinasi 1 plate (Level 1) atau 2 plate sekaligus (Level 2) bisa diatur langsung dari Inspector tanpa menulis ulang skrip per level.
* **Sistem Rekaman:** Simpan array posisi (`Vector2`) atau *struct* state per `_physics_process` di `Player`, lalu kirim array tersebut ke instance `Echo.tscn` saat tombol `Q` ditekan.
* **Collision Layers:** Pisahkan *layer* untuk `World/Walls`, `Player`, `Echo`, `Enemy`, dan `Interactables` agar Gema tidak menghalangi pergerakan fisik pemain, tetapi tetap terdeteksi oleh `PressurePlate` dan radius deteksi `PatrolRobot`.