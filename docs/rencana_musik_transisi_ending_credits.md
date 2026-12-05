# Rencana Sistem Musik (Autoload), Transisi Level, Ending, & Credits — GEMA

Dokumen ini merangkum rancangan teknis dan alur pengalaman pemain (*end-to-end campaign flow*) dari **HomeScreen** → **Level 1–5** → **Ending Epilog** → **Scene Credits** → kembali ke **HomeScreen**, menggunakan autoload khusus musik (**`MusicManager`**).

---

## 1. Alur Kampanye Keseluruhan

```text
HomeScreen ("Mulai")
   │  [BGM: bgm_homescreen.mp3]
   │  [Fade out BGM + Terminal Boot / Title Card Sektor 01]
   ▼
Level 1 ──(Portal)──► Title Card Sektor 02 ──► Level 2
                                                 │
Level 5 ◄── Title Card Sektor 05 ◄── Level 4 ◄───┘
   │
   ├── Portal "Out" (ending_id = &"escape") ──────┐
   │                                              ▼
   └── Core "EchoCore" (ending_id = &"reboot") ─► Ending Screen (Epilog + Run Stats)
                                                     │
                                                     ▼
                                                  Credits Screen (Tim + Aset Asli)
                                                     │
                                                     ▼
                                                  HomeScreen
```

> **Catatan Reset (`R`):** Tombol reset level (`reset_level`) hanya aktif di scene gameplay (Level 1–5), **tidak aktif** di `HomeScreen`, `EndingScreen`, dan `CreditsScreen`. Saat pemain menekan `R`, transisi tetap singkat (`0.22s`) tanpa Title Card, dan musik level **tidak di-restart dari awal**.

---

## 2. Autoload Musik (`MusicManager`)

### Konfigurasi Autoload & Audio Bus
* **Path script rencana:** `res://scripts/autoload/music_manager.gd`
* **Daftarkan di `project.godot` → `[autoload]`:** `MusicManager` (di samping `GameManager`).
* **Audio Bus (`default_bus_layout.tres`):**
  * `Master`
  * `BGM` (output ke `Master`, dipakai oleh `MusicManager` agar volume musik mudah diatur/di-mute terpisah dari SFX)

### Mekanisme Dual-Deck Crossfade
`MusicManager` memakai **2 node `AudioStreamPlayer`** (`_deck_a` dan `_deck_b`) dengan `process_mode = Node.PROCESS_MODE_ALWAYS`:
1. **Lagu sama (misal tekan `R` / retry level):** jika `current_stream == target_stream` dan sedang `playing`, **abaikan** — musik terus mengalir tanpa terpotong.
2. **Lagu berbeda (pindah `HomeScreen` → Level 1, atau naik level):**
   * Deck baru memutar track baru mulai dari `VOLUME_MUTE_DB (-45.0 dB)` lalu *tween* ke `target_volume_db`.
   * Deck lama *tween* turun ke `-45.0 dB`, lalu `stop()` setelah *crossfade* selesai (durasi default `1.2s`).
3. **Fade out sunyi (misal masuk ruang hening atau sebelum ending card):** `stop_bgm(fade_duration)`.

### Pemetaan Musik per Scene
Semua aset BGM diletakkan di `res://assets/audio/bgm/` dan **Loop = ON** di tab *Import* Godot:

| Scene / Context | Target File | Keterangan |
| :--- | :--- | :--- |
| `home_screen.tscn` | `res://assets/audio/bgm/bgm_homescreen.mp3` | Sudah tersedia di repo (`everything_is_dead` via Pixabay); bisa diputar terpusat lewat `MusicManager` agar *fade out* mulus saat klik **Mulai**. |
| `level_01.tscn` | `bgm_level_01` *(slot `.ogg`/`.mp3`/`.wav`)* | Room tone / dark sci-fi laboratory ambience yang sunyi. |
| `level_02.tscn` | `bgm_level_02` | Dark synth drone / atmosfer lab radioaktif. |
| `level_03.tscn` | `bgm_level_03` | Stealth tension ambient (lebih menekan). |
| `level_04.tscn` | `bgm_level_04` | Industrial tension (turret & drone). |
| `level5.tscn` | `bgm_level_05` | Deep sci-fi klimaks menuju Ruang Inti ECHO. |
| `ending_screen.tscn` & `credits_screen.tscn` | `bgm_credits` *(opsional pakai track tenang / echo reprise)* | Atmosfer reflektif saat narasi ending & daftar kredit bergulir. |

> **Fleksibilitas:** Jika ada level yang belum punya file musik sendiri, `MusicManager` dapat memakai **fallback ambient** atau melanjutkan musik sebelumnya sampai file khusus level tersebut ditambahkan.

---

## 3. Desain Transisi Scene

Transisi ditangani terpusat di [game_manager.gd](file:///D:/Season5/Gamedev/gema-when-yah/scripts/autoload/game_manager.gd) (dan dipicu dari [home_screen.gd](file:///D:/Season5/Gamedev/gema-when-yah/scripts/ui/home_screen.gd) serta [portal_gate.gd](file:///D:/Season5/Gamedev/gema-when-yah/scripts/interactables/portal_gate.gd)):

### A. Tombol "Mulai" (`HomeScreen` → Level 1)
1. Pemain menekan **Mulai** → `HomeScreen` memutar `ui_confirm_sfx` + `echo_trace_layer.trigger_burst()`.
2. `MusicManager.fade_out(0.8)` menurunkan musik HomeScreen secara halus.
3. Layar gelap (`#090B0E`) menampilkan **Terminal Boot Card** singkat (`~1.8–2.2 detik`, bisa di-skip setelah `0.5s` dengan tekan `Enter`/`Space` atau klik):
   * Baris atas (monospace redup): `// INISIALISASI SIKLUS BARU...`
   * Judul Sektor (putih terang): `SEKTOR 01 — PENGORBANAN PERTAMA`
4. `GameManager.reset_run_stats()` dipanggil agar hitungan Echo & kematian dimulai dari `0`, lalu *fade in* ke Level 1 sambil `MusicManager` masuk ke BGM Level 1.

### B. Transisi Antar-Level (Portal Level 1 → 2 → 3 → 4 → 5)
1. Saat MC masuk ke `PortalGate` yang terbuka → suara warp (`scifi_magic_portal_01.wav`) + shockwave gema + *camera trauma*.
2. Di balik layar gelap (`#090B0E`), tampil **Title Card** singkat (`~1.5 detik`):
   * Subjudul kecil (aksen amber `#C89D54`): `SIKLUS TERSIMPAN // MEMASUKI SEKTOR 0X`
   * Judul level (dari daftar nama level di blueprint)
3. `MusicManager` melakukan *crossfade* ke musik level tujuan sebelum *fade in* ke gameplay.

### C. Reset Level (`R`)
* Tetap memakai `_run_fade_transition()` cepat tanpa Title Card (`0.22s` keluar, `0.25s` masuk) agar tempo percobaan puzzle tidak terganggu.

---

## 4. Scene Ending (`ending_screen.tscn`)

Saat pemain menyelesaikan Level 5, [portal_gate.gd](file:///D:/Season5/Gamedev/gema-when-yah/scripts/interactables/portal_gate.gd) menyimpan `ending_id` (`&"escape"` atau `&"reboot"`) ke `GameManager` sebelum berpindah ke `res://scenes/ui/ending_screen.tscn`.

### Dua Variasi Epilog
1. **Ending A — `&"escape"` (Portal Keluar `Out`):**
   * **Aksen warna:** Amber / Merah peringatan (`#C89D54` / `#E05245`).
   * **Narasi:** Operator berhasil menembus gerbang keluar fasilitas, tetapi di kejauhan sinyal mesin **ECHO** masih berdenyut—siklus lain siap dimulai kapan saja.
2. **Ending B — `&"reboot"` (Inti `EchoCore`):**
   * **Aksen warna:** Cyan / Emerald (`#47E6E6` / `#47F28C`).
   * **Narasi:** Operator menghentikan inti mesin **ECHO**. Rekonstruksi memori terhenti dan seluruh gema di dalam fasilitas perlahan padam dalam keheningan.

### Elemen UI pada `ending_screen.tscn`
* **Header Status:** `[AKHIR SIKLUS // ENDING A: PELARIAN]` atau `[ENDING B: REBOOT INTI ECHO]`.
* **Teks Epilog:** Muncul bertahap (*typewriter* / *fade-in* per paragraf).
* **Ringkasan Statistik Run** (diambil dari `GameManager`):
  * `Total Gema Diciptakan:` `GameManager.total_echoes_created`
  * `Total Kematian:` `GameManager.total_deaths`
* **Tombol / Prompt Lanjut:** `[Tekan Enter / Spasi untuk menuju Credits]` (atau otomatis lanjut setelah `~8 detik`).

---

## 5. Scene Credits (`credits_screen.tscn`)

Scene penutup dengan nuansa visual senada [home_screen.tscn](file:///D:/Season5/Gamedev/gema-when-yah/scenes/ui/home_screen.tscn) (latar gelap `#090B0E`, animasi cincin gema pelan, dan *vignette*).

### Fitur Interaksi
* **Auto-scroll vertikal** dari bawah ke atas secara halus.
* **Kontrol pemain:**
  * Tahan `Space` / `S` / `Panah Bawah` → percepat scroll (`3×`).
  * Tekan `Esc` atau klik tombol **Kembali ke Menu** (pojok kanan bawah) → langsung kembali ke `HomeScreen`.
* Setelah seluruh daftar kredit selesai bergulir → tampil pesan penutup *"Terima kasih telah bermain GEMA."* selama ~2.5 detik, lalu *fade* kembali ke `HomeScreen`.

### Struktur Isi Credits (Siap Diisi Nama Tim)

#### A. Tim Pembuat Game (`GEMA`)
* **Amirul Nur Cahyo** — Game Director, HomeScreen UI, Traps & Systems, Level 1 & 5
* **Anugerah Prima Alam Dwi Putra H (Gorlock3)** — Lead Gameplay Programmer, Echo & Sprint VFX/HUD, Level 4
* **Azizul Manal Gaumalangan (azizul987)** — Guard AI, Puzzle Physics & Lighting, Level 3
* **Rama Alfira** — Project Setup, Narrative Design, Level 2
* **Fathir Alif** — Level 5 Creator, Environment & Facility Decor

#### B. Kredit Aset Asli (Audio, Sprite, & Engine)
* **Game Engine:** Godot Engine 4.6
* **Sprite & Visual Assets (`sci_fi_facility` & `robot_lab`):** **Murphy's Dad** (`https://murphysdad.itch.io/`) — CC0 License
* **SFX Pack (`free_game_sfx_sampler`):** *50 Free Game SFX Sampler* oleh **OfflineForge** (`https://offlineforge.itch.io/`) — Royalty-Free
* **BGM HomeScreen (`bgm_homescreen.mp3`):** Music by **everything_is_dead** from **Pixabay**
* **Logo Glitch SFX & Additional Ambience:** Pixabay & Freesound Community

---

## 6. Checklist Implementasi Teknis (Saat Siap Dieksekusi)

1. Cek `assets/sprites/sci_fi_facility/README.txt` (dan sumber paket `robot_lab`) agar nama kreator sprite asli tertulis akurat di `credits_screen.tscn`.
2. Tambah bus **`BGM`** di `default_bus_layout.tres`.
3. Buat **`scripts/autoload/music_manager.gd`** (dual-deck crossfade + mapping scene) dan daftarkan di **`project.godot`**.
4. Perbarui **`scripts/autoload/game_manager.gd`** untuk:
   * Menyimpan `last_ending_id`
   * Memperluas `_is_in_gameplay_scene()` agar mengecualikan `ending_screen.tscn` dan `credits_screen.tscn` dari shortcut `R`
   * Menambahkan dukungan **Title Card** antar-level & transisi **Mulai → Level 1**.
5. Perbarui **`scripts/interactables/portal_gate.gd`** agar mengirim `ending_id` ke `GameManager` saat pemain memasuki portal ending, dan hubungkan `Out` & `EchoCore` di **`scenes/levels/level5.tscn`** ke `res://scenes/ui/ending_screen.tscn`.
6. Buat **`scenes/ui/ending_screen.tscn`** + **`scripts/ui/ending_screen.gd`**.
7. Buat **`scenes/ui/credits_screen.tscn`** + **`scripts/ui/credits_screen.gd`**.
8. Pindahkan pemutaran BGM `home_screen.tscn` ke `MusicManager` (atau pastikan tidak dobel dengan `BGMPlayer` lokal) dan tambahkan unit test di **`tests/test_runner.gd`**.
