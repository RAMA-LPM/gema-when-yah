# Denah Level 2 — DUA KEHIDUPAN (Multi-Echo Coordination)

Dokumen denah teknis untuk mengimplementasikan **Level 2 (`res://scenes/levels/level_02.tscn`)** agar selaras dengan [gema_game_context_blueprint.md](gema_game_context_blueprint.md) dan komponen prefab di proyek Godot.

---

## 1. Ringkasan Desain Level

* **Nama Level:** Level 2 — *DUA KEHIDUPAN*
* **Konsep Utama:** Koordinasi **2 Gema aktif bersamaan** (`max_echoes = 2`) untuk menahan dua *Pressure Plate* (`A` dan `B`) sekaligus agar gerbang `BulkheadGate` (`G`) terbuka.
* **Musuh:** Tidak ada (fokus pada *multi-echo timing* & pemahaman jalur ganda sebelum masuk ke mekanik *stealth/decoy* di Level 3).
* **Ukuran Grid:** `15 × 11` tile (`16 × 16 px` per tile = `240 × 176 px`)
  * Indeks konseptual: `col = 0..14`, `row = 0..10`
  * Koordinat `TileMapLayer` (terpusat di `(0, 0)`): `gx = col - 7` (`-7..7`), `gy = row - 5` (`-5..5`)
  * Posisi pixel tengah tile: `((col - 7) * 16 + 8, (row - 5) * 16 + 8)`

---

## 2. Denah Grid `15 × 11`

```text
col:  0   1   2   3   4   5   6   7   8   9  10  11  12  13  14
r0 :  #   #   #   #   #   #   #   #   #   #   #   #   #   #   #   (gy = -5)
r1 :  #   T   .   .   L   #   L   .   .   .   #   L   .   L   #   (gy = -4)
r2 :  #   .   .   A   .   #   .   B   .   .   #   .   .   .   #   (gy = -3)
r3 :  #   .   .   .   .   #   .   .   .   .   #   .   .   .   #   (gy = -2)
r4 :  #   C   C   .   .   #   C   C   .   .   #   .   .   .   #   (gy = -1)
r5 :  #   .   .   .   .   #   .   .   .   .   G   .   E   .   #   (gy =  0)
r6 :  #   .   .   .   .   #   .   .   .   .   #   .   .   .   #   (gy = +1)
r7 :  #   .   .   .   .   .   .   .   .   .   #   .   .   .   #   (gy = +2)
r8 :  #   .   P   .   .   .   .   .   .   .   #   .   .   .   #   (gy = +3)
r9 :  #   L   .   .   .   #   L   .   .   C   #   L   .   L   #   (gy = +4)
r10:  #   #   #   #   #   #   #   #   #   #   #   #   #   #   #   (gy = +5)
```

### Legenda Simbol
* `#` : Dinding solid (`TileMapLayer` dengan *physics layer* `World` + *light occlusion*)
* `.` : Lantai walkable (`tileset.png` atlas `(2, 2)`)
* `P` : `Spawn` & posisi awal `MC`
* `T` : `Terminal` (opsional / log lore & petunjuk 2 gema)
* `A` : `PressurePlateA` (ditahan Gema 1)
* `B` : `PressurePlateB` (ditahan Gema 2)
* `G` : `BulkheadGate` (terkunci sampai `A` & `B` aktif bersamaan)
* `E` : `PortalGate` (pintu keluar menuju `level_03.tscn`)
* `C` : `FacilityCrateDouble` (`32×16`) / `FacilityCrate` (`16×16`)
* `L` : Prop dekoratif & penghalang kecil (`LabTable` / `LabBarrel` / `RobotDebris`)

---

## 3. Pembagian Zona & Daftar Koordinat Node Godot

### Zona 1 — Ruang Spawn & Plate A (`col 1..4`, `gx -6..-3`)
| Node / Prefab | Grid `(col, row)` | TileMap `(gx, gy)` | Posisi Pixel `(x, y)` | Catatan Konfigurasi |
| :--- | :---: | :---: | :---: | :--- |
| `Spawn` + `MC` (`P`) | `(2, 8)` | `(-5, 3)` | `(-72, 56)` | Override `EchoRecorderComponent`: `max_echoes = 2`, `echo_hold_duration = 10.0` |
| `Terminal` (`T`) | `(1, 1)` | `(-6, -4)` | `(-88, -56)` | Log: `"[LOG // SIKLUS_02] Kapasitas buffer ECHO ditingkatkan: 2 entitas aktif. Gerbang sektor kanan menuntut beban ganda."` |
| `PressurePlateA` (`A`) | `(3, 2)` | `(-4, -3)` | `(-56, -40)` | `stay_pressed = false`, `reset_on_echo_loop = true` |
| `LabTable` | `(4, 1)` | `(-3, -4)` | `(-40, -56)` | Prop sudut kanan atas Zona 1 + `AccentLight` amber redup |
| `FacilityCrateDouble` | `(1..2, 4)` | `(-6..-5, -1)` | `(-80, -8)` | Membentuk jalur belok menuju `T` dan memandu Gema 1 naik lewat `col 3` |
| `LabBarrel` | `(1, 9)` | `(-6, 4)` | `(-88, 72)` | Dekorasi sudut kiri bawah dekat `Spawn` |

### Dinding Pemisah 1 (`col 5`, `gx -2`)
* Dinding vertikal solid di `row 1..6` dan `row 9`.
* **Celah koridor terbuka (`2` tile):** `(5, 7)` dan `(5, 8)` (`gx = -2, gy = 2..3`), cukup lebar (`32 px`) agar pemain dan Gema 2 lewat mulus tanpa tersangkut.

### Zona 2 — Koridor Tengah & Plate B (`col 6..9`, `gx -1..2`)
| Node / Prefab | Grid `(col, row)` | TileMap `(gx, gy)` | Posisi Pixel `(x, y)` | Catatan Konfigurasi |
| :--- | :---: | :---: | :---: | :--- |
| `PressurePlateB` (`B`) | `(7, 2)` | `(0, -3)` | `(8, -40)` | Jarak ~6 tile (`96 px`) dari `G` agar tidak bisa di-cheese 1 Gema |
| `LabTable` | `(6, 1)` | `(-1, -4)` | `(-8, -56)` | Dekorasi sudut kiri atas Zona 2 |
| `FacilityCrateDouble` | `(6..7, 4)` | `(-1..0, -1)` | `(0, -8)` | Membentuk koridor *S-curve* menuju `B` lewat `col 8..9` |
| `FacilityCrate` | `(9, 9)` | `(2, 4)` | `(40, 72)` | Cover sudut kanan bawah Zona 2 |
| `LabBarrel` | `(6, 9)` | `(-1, 4)` | `(-8, 72)` | Prop sudut kiri bawah Zona 2 |

### Dinding Pemisah 2 & Gerbang (`col 10`, `gx +3`)
| Node / Prefab | Grid `(col, row)` | TileMap `(gx, gy)` | Posisi Pixel `(x, y)` | Catatan Konfigurasi |
| :--- | :---: | :---: | :---: | :--- |
| `BulkheadGate` (`G`) | `(10, 5)` | `(3, 0)` | `(56, 8)` | `trigger_buttons = [../PressurePlateA, ../PressurePlateB]`, `require_all = true`, `reset_on_echo_loop = true` |

### Zona 3 — Ruang Keluar (`col 11..13`, `gx +4..+6`)
| Node / Prefab | Grid `(col, row)` | TileMap `(gx, gy)` | Posisi Pixel `(x, y)` | Catatan Konfigurasi |
| :--- | :---: | :---: | :---: | :--- |
| `PortalGate` (`E`) | `(12, 5)` | `(5, 0)` | `(88, 8)` | `start_open = true`, `next_scene_path = "res://scenes/levels/level_03.tscn"` |
| `LabBarrel` (atas) | `(11, 1)` | `(4, -4)` | `(72, -56)` | Dekorasi sudut kiri atas ruang exit |
| `LabBarrel` (kanan atas) | `(13, 1)` | `(6, -4)` | `(104, -56)` | Dekorasi sudut kanan atas ruang exit |
| `LabBarrel` (bawah) | `(11, 9)` | `(4, 4)` | `(72, 72)` | Dekorasi sudut kiri bawah ruang exit |
| `RobotDebris` | `(13, 9)` | `(6, 4)` | `(104, 72)` | Prop lantai sudut kanan bawah |
| `FloorDoodad` (Hazard) | `(11, 5)` | `(4, 0)` | `(72, 8)` | Penanda lantai hazard tepat setelah gerbang `G` |

---

## 4. Rute Kabel Visual (`SignalWire`)

Agar pemain langsung paham hubungan kedua *plate* ke gerbang `G` tanpa teks tutorial:
1. **`SignalWireA` (`source_button = PressurePlateA`)**:
   `(-56, -40) -> (-40, -40) -> (-40, 40) -> (40, 40) -> (40, 10) -> (56, 10)`
   *(Mengalir dari `A` turun lewat koridor Zona 1, melewati celah `(5, 7)` ke Zona 2, lalu masuk ke sisi bawah `G`)*
2. **`SignalWireB` (`source_button = PressurePlateB`)**:
   `(8, -40) -> (40, -40) -> (40, 6) -> (56, 6)`
   *(Mengalir dari `B` ke kanan lalu turun masuk ke sisi atas `G`)*

---

## 5. Alur Solusi & Verifikasi Timing (Kecepatan MC = `90 px/s`)

1. **Siklus 1 (Rekam Gema 1 → `A`):**
   * Pemain bergerak dari `P (-72, 56)` ke utara menuju `A (-56, -40)` (~6,5 tile / `~1,15 dtk`) lalu menekan `Q`.
   * Pemain *respawn* di `P`; **Gema 1** tercipta.
2. **Siklus 2 (Rekam Gema 2 → `B`):**
   * Pemain bergerak ke kanan melewati celah `(5, 7)` menuju Zona 2, naik melewati sisi kanan `FacilityCrateDouble` menuju `B (8, -40)` (~11 tile / `~1,95 dtk`) lalu menekan `Q`.
   * Pemain *respawn* di `P`; kedua Gema memulai *replay* serentak dari `t = 0`:
     * `t ≈ 1,15 dtk`: Gema 1 tiba di `A` → `SignalWireA` menyala hijau.
     * `t ≈ 1,95 dtk`: Gema 2 tiba di `B` → `SignalWireB` menyala hijau → **`BulkheadGate G` terbuka** (`t ≈ 1,95 dtk`).
3. **Siklus 3 (Menuju Exit `E`):**
   * Pemain berjalan dari `P` lewat celah `(5, 7)` langsung ke kanan menuju `G (56, 8)` (~9 tile / `~1,60 dtk`) lalu masuk `E (88, 8)` (~2 tile lagi, total `~1,95–2,2 dtk`).
   * Gerbang `G` terbuka tepat ketika pemain tiba di depan pintu, dengan sisa waktu `HOLD_FINAL` Gema 1 lebih dari **`8–9 detik`** (saat `echo_hold_duration = 10.0`), sehingga adil sekaligus menonjolkan sinkronisasi dua Gema.
