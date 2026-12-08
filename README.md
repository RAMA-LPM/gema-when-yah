# GEMA

> *"Kematian meninggalkan jejak. Gunakan gema dari percobaan sebelumnya untuk membuka jalan."*

**GEMA** adalah game *Top-Down 2D Atmospheric Puzzle-Stealth* yang dibangun menggunakan **Godot Engine 4.6 (GDScript)**. Pemain berperan sebagai operator di fasilitas riset gelap yang harus mengorbankan dirinya untuk menciptakan **"Gema" (Echo)**—rekaman pergerakan fisik dari siklus sebelumnya guna menekan pelat tekanan, memancing penjaga, dan menerobos rintangan mematikan.

---

## Fitur Utama

- **Sistem Gema (Echo System):** Korbankan diri untuk meninggalkan bayangan *replay* pergerakanmu (`HOLD_FINAL`) guna menahan *Pressure Plate* atau mengalihkan perhatian penjaga secara bersamaan (hingga 1–3 Echo tergantung level).
- **AI Penjaga & Navigasi A\* Grid:** Musuh (`YellowGuard`, `OrangeGuard`, dan `SecurityDrone`) dilengkapi *VisionCone* berbasis raycast, sensor jarak dekat, alarm akustik, dan navigasi *A\* Grid 2D* dinamis yang merespons pintu terbuka/terkunci.
- **Puzzle & Rintangan Beragam:** `BulkheadGate`, `PressurePlate`, `SignalWire`, `LaserTrap` (*Timed* & *Switch-Controlled*), `ToxicZone` (kebal bagi Echo), `NoiseTrap`, `DartTurret`, dan `Terminal` log fasilitas.
- **5 Level Progresif + Branching Ending:** Kurva teka-teki dari pengenalan 1 Echo hingga ruang inti kontrol di Level 5 dengan dua pilihan akhir cerita (*Escape* vs *Reboot*).

---

## Kontrol

| Tombol | Aksi |
| :--- | :--- |
| `W` `A` `S` `D` / `Arrow Keys` | Bergerak (atas, kiri, bawah, kanan) |
| `Shift` | Sprint |
| `Q` | Korban Diri / Akhiri rekaman & munculkan **Echo** |
| `E` / `Space` | Interaksi (`Terminal`, `Sakelar`, `EchoCore`) |
| `R` | Reset level saat ini |

---

## Teknologi & Prasyarat

- **Engine:** Godot Engine **4.6** (*Forward Plus*, GDScript)
- **Plugin / Shader:** `offlineforge_2d_shaders` + custom shaders (`shaders/`)

---

## Cara Menjalankan

1. Clone repositori ini:
   ```bash
   git clone https://github.com/RAMA-LPM/gema-when-yah.git
   cd gema-when-yah
   ```
2. Buka **Godot 4.6**, klik **Import**, lalu pilih file `project.godot`.
3. Tekan **`F5`** untuk menjalankan dari scene utama (`res://scenes/ui/home_screen.tscn`).

### Menjalankan Automated Test

Untuk menjalankan suite pengujian mekanik di `tests/test_runner.gd` secara *headless*:

```bash
godot --headless --path . --script res://tests/test_runner.gd
```

---

## Struktur Proyek

```text
.
├── addons/         # Plugin shader pihak ketiga (offlineforge_2d_shaders)
├── assets/         # Spritesheet fasilitas, karakter, UI, BGM, dan SFX
├── docs/           # Blueprint desain game, denah level, dan panduan sistem
├── resources/      # SpriteFrames dan resource lain
├── scenes/         # Scene Godot (.tscn): levels, characters, interactables, props, ui
├── scripts/        # Skrip GDScript: autoload, components, interactables, effects, ui
├── shaders/        # Shader efek visual custom
├── tests/          # Automated test runner (test_runner.gd)
└── project.godot   # Konfigurasi proyek, input map, autoload, & physics layers
```

---

## Tim Pengembang

- `Amirul Nur Cahyo`
- `Anugerah Prima Putra Dwi Alam H`
- `Azizul Manal Gaumalanga`
- `Fathir Alif`
- `Rama Alfira`

---

### Kredit & Aset Pihak Ketiga

| Kategori | Nama Aset | Kreator / Sumber | Lisensi |
| :--- | :--- | :--- | :--- |
| **Sprites & Tileset** | Sci-Fi Facility & Robot Lab Sprites | Murphy's Dad — [murphysdad.itch.io](https://murphysdad.itch.io) | CC0 |
| **SFX Pack** | 50 Free Game SFX Sampler (Retro & Sci-Fi) | OfflineForge — [offlineforge.itch.io](https://offlineforge.itch.io) | Royalty-Free |
| **2D Shaders** | OfflineForge 2D Shaders (`addons/offlineforge_2d_shaders`) | OfflineForge Studio — [offlineforge.itch.io](https://offlineforge.itch.io) | CC0 1.0 Universal |
| **HomeScreen BGM** | HomeScreen Background Music | `everything_is_dead` via [Pixabay](https://pixabay.com) | Pixabay Content License |
| **SFX Tambahan** | Logo Glitch SFX & Additional Ambience | [Pixabay](https://pixabay.com) & [Freesound Community](https://freesound.org) | Pixabay / CC |
