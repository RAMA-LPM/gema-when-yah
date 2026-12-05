# Denah Level 2 — DUA KEHIDUPAN (Revisi: Gerbang Berantai & Timing)

Dokumen denah teknis untuk mengimplementasikan **Level 2 (`res://scenes/levels/level_02.tscn`)** agar selaras dengan [gema_game_context_blueprint.md](gema_game_context_blueprint.md), menggunakan **Gerbang Berantai (`G1` + `G2`)**, jalur *U-turn* di Zona 2, dan *timing window* yang menantang tanpa musuh.

---

## 1. Ringkasan Desain & Peningkatan Tantangan

* **Nama Level:** Level 2 — *DUA KEHIDUPAN*
* **Konsep Utama:**
  1. **Gerbang Berantai (`G1` → `G2`):** Zona 2 dan Plate `B` awalnya terkunci oleh **`BulkheadGate G1`** (dikontrol `A`). Pemain harus merekam **Gema 1** untuk menahan `A` agar `G1` terbuka, lalu menyusup melewati `G1` pada Siklus 2 untuk merekam **Gema 2** di `B`.
  2. **Beban Ganda (`A + B`):** **`BulkheadGate G2`** hanya terbuka jika **Gema 1 di `A` dan Gema 2 di `B` aktif bersamaan** (`require_all = true`).
  3. **Tekanan Waktu (`echo_hold_duration = 7.0`):** Setelah semua Gema *restart* serentak di Siklus 3, Gema 1 mulai berkedip peringatan pada `t ≈ 7,2 dtk` dan padam pada `t ≈ 8,4 dtk`, memaksa rute yang bersih dan sinkron.
* **Ukuran Grid:** `15 × 11` tile (`16 × 16 px` per tile = `240 × 176 px`)
  * Indeks konseptual: `col = 0..14`, `row = 0..10`
  * Koordinat `TileMapLayer` (terpusat di `(0, 0)`): `gx = col - 7` (`-7..7`), `gy = row - 5` (`-5..5`)
  * Posisi pixel tengah tile: `((col - 7) * 16 + 8, (row - 5) * 16 + 8)`

---

## 2. Denah Grid `15 × 11` (Revisi)

```text
col:  0   1   2   3   4   5   6   7   8   9  10  11  12  13  14
r0 :  #   #   #   #   #   #   #   #   #   #   #   #   #   #   #   (gy = -5)
r1 :  #   T   .   .   L   #   .   .   .   .   #   L   .   L   #   (gy = -4)
r2 :  #   .   .   A   .   #   .   .   .   .   #   .   .   .   #   (gy = -3)
r3 :  #   .   .   .   .   #   B   #   .   .   #   .   .   .   #   (gy = -2)
r4 :  #   .   .   C   C   #   .   #   .   C   #   .   .   .   #   (gy = -1)
r5 :  #   .   .   .   .   #   #   #   .   .   G2  .   E   .   #   (gy =  0)
r6 :  #   .   .   .   .   #   L   .   .   .   #   .   .   .   #   (gy = +1)
r7 :  #   .   .   .   .   G1  .   .   .   .   #   .   .   .   #   (gy = +2)
r8 :  #   P   .   .   .   #   .   .   .   .   #   .   .   .   #   (gy = +3)
r9 :  #   L   .   .   .   #   L   .   C   C   #   L   .   L   #   (gy = +4)
r10:  #   #   #   #   #   #   #   #   #   #   #   #   #   #   #   (gy = +5)
```

### Legenda Simbol
* `#` : Dinding solid (`TileMapLayer` *physics layer* `World` + *light occlusion*)
* `.` : Lantai walkable (`tileset.png` atlas `(2, 2)`)
* `P` : `Spawn` & posisi awal `MC`
* `T` : `Terminal` (log lore + petunjuk gerbang berantai)
* `A` : `PressurePlateA` (membuka `G1`, dan menjadi syarat pertama `G2`)
* `B` : `PressurePlateB` (syarat kedua `G2`; berada di balik bunker `U-turn`)
* `G1`: `BulkheadGate1` (terbuka jika `A` ditekan)
* `G2`: `BulkheadGate2` (terbuka jika `A` & `B` aktif bersamaan)
* `E` : `PortalGate` (`start_open = true`, menuju `level_03.tscn`)
* `C` : `FacilityCrateDouble` (`32×16`) / `FacilityCrate` (`16×16`)
* `L` : Prop dekoratif (`LabTable` / `LabBarrel` / `RobotDebris`)

---

## 3. Daftar Koordinat Node Godot

### Zona 1 — Ruang Spawn & Plate A (`col 1..4`, `gx -6..-3`)
| Node / Prefab | Grid `(col, row)` | TileMap `(gx, gy)` | Posisi Pixel `(x, y)` | Catatan Konfigurasi |
| :--- | :---: | :---: | :---: | :--- |
| `Spawn` + `MC` (`P`) | `(1, 8)` | `(-6, 3)` | `(-88, 56)` | Override `EchoRecorderComponent`: `max_echoes = 2`, `echo_hold_duration = 7.0` |
| `Terminal` (`T`) | `(1, 1)` | `(-6, -4)` | `(-88, -56)` | Log: `"[LOG // SIKLUS_02] Gema hanya bertahan singkat. Buka G1 lewat A, susul tepat waktu ke B sebelum gema pertama memudar."` |
| `PressurePlateA` (`A`) | `(3, 2)` | `(-4, -3)` | `(-56, -40)` | `stay_pressed = false`, `reset_on_echo_loop = true` |
| `LabTable` | `(4, 1)` | `(-3, -4)` | `(-40, -56)` | Prop sudut kanan atas Zona 1 |
| `FacilityCrateDouble` | `(3..4, 4)` | `(-4..-3, -1)` | `(-48, -8)` | Membagi koridor Zona 1 sehingga rute `P → A` lewat sisi kiri `(col 1..2)` |
| `LabBarrel` | `(1, 9)` | `(-6, 4)` | `(-88, 72)` | Dekorasi sudut kiri bawah |

### Dinding Pemisah 1 (`col 5`, `gx -2`)
| Node / Prefab | Grid `(col, row)` | TileMap `(gx, gy)` | Posisi Pixel `(x, y)` | Catatan Konfigurasi |
| :--- | :---: | :---: | :---: | :--- |
| `BulkheadGate1` (`G1`) | `(5, 7)` | `(-2, 2)` | `(-24, 40)` | `trigger_buttons = [../PressurePlateA]`, `require_all = true`, `reset_on_echo_loop = true` |

### Zona 2 — Bunker U-Turn & Plate B (`col 6..9`, `gx -1..2`)
| Node / Prefab | Grid `(col, row)` | TileMap `(gx, gy)` | Posisi Pixel `(x, y)` | Catatan Konfigurasi |
| :--- | :---: | :---: | :---: | :--- |
| Dinding Bunker Dalam | `(7, 3..5)` & `(6, 5)` | `(0, -2..0)` & `(-1, 0)` | — | Membentuk tembok `L` di `TileMapLayer` (celah putar 2 tile di `row 1..2`) |
| `PressurePlateB` (`B`) | `(6, 3)` | `(-1, -2)` | `(-8, -24)` | Terlindung di dalam ceruk `L`; jarak ke `G2` `8 tile` (`128 px`, anti-*cheese*) |
| `LabTable` | `(6, 6)` | `(-1, 1)` | `(-8, 24)` | Dekorasi menempel dinding bunker sisi bawah |
| `FacilityCrate` | `(9, 4)` | `(2, -1)` | `(40, -8)` | Cover samping di koridor kanan Zona 2 |
| `FacilityCrateDouble` | `(8..9, 9)` | `(1..2, 4)` | `(32, 72)` | Prop sudut kanan bawah Zona 2 |
| `LabBarrel` | `(6, 9)` | `(-1, 4)` | `(-8, 72)` | Prop sudut kiri bawah Zona 2 |

### Dinding Pemisah 2 (`col 10`, `gx +3`) & Zona 3 (`col 11..13`, `gx +4..+6`)
| Node / Prefab | Grid `(col, row)` | TileMap `(gx, gy)` | Posisi Pixel `(x, y)` | Catatan Konfigurasi |
| :--- | :---: | :---: | :---: | :--- |
| `BulkheadGate2` (`G2`) | `(10, 5)` | `(3, 0)` | `(56, 8)` | `trigger_buttons = [../PressurePlateA, ../PressurePlateB]`, `require_all = true` |
| `PortalGate` (`E`) | `(12, 5)` | `(5, 0)` | `(88, 8)` | `start_open = true`, `next_scene_path = "res://scenes/levels/level_03.tscn"` |
| `LabBarrel` (3x) | `(11, 1)`, `(13, 1)`, `(11, 9)` | `(4, -4)`, `(6, -4)`, `(4, 4)` | `(72, -56)`, `(104, -56)`, `(72, 72)` | Prop sudut Zona 3 |
| `RobotDebris` | `(13, 9)` | `(6, 4)` | `(104, 72)` | Prop lantai sudut kanan bawah |
| `FloorDoodad` (Hazard) | `(11, 5)` | `(4, 0)` | `(72, 8)` | Penanda lantai hazard tepat di balik `G2` |

---

## 4. Rute Kabel Visual (`SignalWire`)

1. **`SignalWireA_To_G1` (`source_button = PressurePlateA`)**:
   `(-56, -40) -> (-28, -40) -> (-28, 36) -> (-24, 36)` *(masuk ke `G1`)*
2. **`SignalWireA_To_G2` (`source_button = PressurePlateA`)**:
   `(-28, 36) -> (-28, 46) -> (44, 46) -> (44, 12) -> (56, 12)` *(melintas di bawah `G1` menuju sisi bawah `G2`)*
3. **`SignalWireB_To_G2` (`source_button = PressurePlateB`)**:
   `(-8, -24) -> (-8, -52) -> (44, -52) -> (44, 4) -> (56, 4)` *(memutari bunker atas menuju sisi atas `G2`)*

---

## 5. Alur Solusi & Verifikasi Timing (`MC = 90 px/s ≈ 5,625 tile/dtk`)

1. **Siklus 1 — Rekam Gema 1 ke `A`:**
   * `P (1, 8)` → naik lewat `col 1..2` → `A (3, 2)` (`~8 tile` ≈ **`1,42 dtk`**), tekan `Q`.
   * Gema 1 tercipta; mulai membuka `G1` di `t ≈ 1,42 dtk` dan bertahan hingga `t ≈ 8,42 dtk` (`echo_hold_duration = 7.0`).
2. **Siklus 2 — Sinkronisasi lewat `G1` menuju `B`:**
   * Pemain dari `P (1, 8)` berjalan ke `G1 (5, 7)` (`~4 tile` ≈ `0,71 dtk`), menunggu `G1` terbuka (`t ≈ 1,42 dtk`), lalu masuk Zona 2 memutar ke atas menuju `B (6, 3)` (`~12 tile` dari `G1` ≈ `2,13 dtk`).
   * Pemain tiba di `B` sekitar **`t ≈ 3,6–4,2 dtk`** lalu menekan `Q`.
3. **Siklus 3 — Sprint Bersama Menuju `E`:**
   * Kedua Gema *restart* serentak di `t = 0`:
     * `t ≈ 1,42 dtk`: Gema 1 menginjak `A` → **`G1` terbuka**.
     * Pemain & Gema 2 melewati `G1`; pemain langsung menuju depan `G2 (9, 5)` (`t ≈ 2,2 dtk`), sementara Gema 2 memutar bunker menuju `B`.
     * `t ≈ 3,6–4,2 dtk`: Gema 2 menginjak `B` → **`G2` terbuka**.
     * `t ≈ 4,2–4,8 dtk`: Pemain melewati `G2` dan masuk ke **`E (12, 5)`**, dengan sisa margin sekitar **`3,6 detik`** sebelum Gema 1 menghilang di `t ≈ 8,42 dtk`.
