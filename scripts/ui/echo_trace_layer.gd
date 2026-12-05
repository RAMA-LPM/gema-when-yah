class_name EchoTraceLayer
extends Control
## Menggambar dan menganimasikan elemen Echo Trace secara prosedural lewat kode (_draw):
## - Garis putus-putus berbelok (stepped dashed trace)
## - Titik sinyal cahaya yang sesekali menyusuri garis
## - Kotak amber miring 9.718 derajat yang mengambang & berpendar
## - Tanda '+' di kanan node dan gelombang cincin gema (echo ring)

# Warna sesuai token desain Figma
const TRACE_COLOR := Color(0.431, 0.463, 0.506, 0.42) # #6E7681
const SIGNAL_COLOR := Color(0.784, 0.616, 0.329, 0.85) # #C89D54
const AMBER_COLOR := Color(0.784, 0.616, 0.329, 0.85) # #C89D54
const CROSS_COLOR := Color(0.831, 0.843, 0.867, 0.42) # #D4D7DD

# Titik-titik jalur garis putus-putus (relatif terhadap posisi node EchoTraceLayer)
const PATH_POINTS: Array[Vector2] = [
	Vector2(0.0, 68.5),
	Vector2(161.0, 68.5),
	Vector2(204.0, 18.5),
	Vector2(327.5, 18.5),
]
const NODE_BASE_POS := Vector2(349.2, 18.0)  # Titik pusat kotak amber
const CROSS_BASE_POS := Vector2(373.4, 18.0) # Titik pusat tanda '+'

# Dikontrol oleh Tween dari HomeScreen saat intro; setiap berubah otomatis memicu gambar ulang
var trace_progress: float = 0.0:
	set(value):
		trace_progress = clampf(value, 0.0, 1.0)
		queue_redraw()

var node_reveal: float = 0.0:
	set(value):
		node_reveal = clampf(value, 0.0, 1.0)
		queue_redraw()

var assemble_glitch: float = 0.0:
	set(value):
		assemble_glitch = clampf(value, 0.0, 1.0)
		queue_redraw()

var _elapsed: float = 0.0            # Total waktu berjalan (untuk gelombang sin)
var _signal_t: float = -1.0          # Posisi sinyal sepanjang garis (0.0..1.0; -1 = sedang jeda)
var _signal_cooldown: float = 1.6    # Waktu tunggu sebelum sinyal berikutnya meluncur
var _echo_rings: Array[Dictionary] = [] # Daftar cincin gema yang sedang membesar
var _node_style: StyleBoxFlat        # Style kotak dengan sudut membulat (rx = 3)


# Menyiapkan bentuk kotak rounded untuk menggambar node amber
func _ready() -> void:
	_node_style = StyleBoxFlat.new()
	_node_style.bg_color = AMBER_COLOR
	_node_style.set_corner_radius_all(3)


# Memperbarui waktu animasi, pergerakan sinyal di garis, dan umur cincin gema tiap frame
func _process(delta: float) -> void:
	_elapsed += delta

	# Setelah intro selesai, kirim titik sinyal menyusuri garis secara berkala
	if trace_progress >= 0.99 and node_reveal >= 0.99:
		if _signal_t < 0.0:
			_signal_cooldown -= delta
			if _signal_cooldown <= 0.0:
				_signal_t = 0.0
		else:
			_signal_t += delta * 0.72
			# Saat sinyal tiba di ujung garis, lepaskan 1 cincin gema lalu tunggu lagi
			if _signal_t >= 1.0:
				_signal_t = -1.0
				_signal_cooldown = 2.8
				spawn_echo_ring(1.0)

	# Update umur setiap cincin gema; hapus dari array jika durasinya sudah habis
	for i in range(_echo_rings.size() - 1, -1, -1):
		var ring: Dictionary = _echo_rings[i]
		ring["age"] = float(ring["age"]) + delta
		if float(ring["age"]) >= float(ring["duration"]):
			_echo_rings.remove_at(i)

	queue_redraw()


# Menambahkan 1 gelombang cincin gema baru yang memancar dari node amber
func spawn_echo_ring(strength: float = 1.0) -> void:
	_echo_rings.append({
		"age": 0.0,
		"duration": 1.65,
		"max_radius": 52.0 * strength,
		"strength": strength,
	})


# Memicu dua cincin gema lebih kuat sekaligus (dipanggil saat tombol Mulai ditekan)
func trigger_burst() -> void:
	spawn_echo_ring(1.8)
	spawn_echo_ring(1.2)


# Fungsi khusus Godot untuk menggambar bentuk 2D; dipanggil ulang setiap queue_redraw()
func _draw() -> void:
	var total_len := _get_total_path_length()
	if total_len <= 0.0:
		return

	# 1. Gambar garis putus-putus sesuai progres intro (0% -> 100%)
	if trace_progress > 0.001:
		_draw_partial_dashed_path(total_len * trace_progress)

	# 2. Gambar titik cahaya sinyal jika sedang berjalan di atas garis
	if _signal_t >= 0.0 and _signal_t <= 1.0:
		var sig_pos := _sample_path_at(_signal_t * total_len)
		draw_circle(sig_pos, 5.0, Color(SIGNAL_COLOR.r, SIGNAL_COLOR.g, SIGNAL_COLOR.b, 0.25))
		draw_circle(sig_pos, 2.2, SIGNAL_COLOR)

	# 3. Gambar kotak amber, cahaya pendar, cincin gema, dan tanda '+'
	if node_reveal > 0.001:
		var bob_y := sin(_elapsed * 2.1) * 2.5           # Gerak mengambang naik-turun +-2.5 px
		var pulse := 0.85 + 0.15 * sin(_elapsed * 3.0)   # Denyut cahaya halus
		var node_jitter := _sample_assemble_offset(91)
		var node_pos := NODE_BASE_POS + Vector2(0.0, bob_y) + node_jitter

		# Gambar semua cincin gema yang masih aktif
		for ring in _echo_rings:
			var t := clampf(float(ring["age"]) / float(ring["duration"]), 0.0, 1.0)
			var ease_t := 1.0 - pow(1.0 - t, 3.0) # Ease-out cubic: cepat di awal lalu melambat
			var radius := lerpf(8.0, float(ring["max_radius"]), ease_t)
			var ring_alpha := (1.0 - t) * 0.45 * float(ring["strength"])
			draw_arc(node_pos, radius, 0.0, TAU, 40, Color(AMBER_COLOR.r, AMBER_COLOR.g, AMBER_COLOR.b, ring_alpha), 1.4, true)

		# Gambar 4 lapis lingkaran transparan di belakang kotak untuk efek glow lembut
		for step in range(4):
			var glow_r := lerpf(26.0, 9.0, float(step) / 3.0) * pulse * node_reveal
			var glow_a := lerpf(0.05, 0.16, float(step) / 3.0) * node_reveal
			draw_circle(node_pos, glow_r, Color(AMBER_COLOR.r, AMBER_COLOR.g, AMBER_COLOR.b, glow_a))

		# Putar kanvas gambar 9.718 derajat untuk kotak amber (14x16 px), lalu reset rotasinya
		var node_scale := Vector2.ONE * lerpf(0.35, 1.0, node_reveal)
		draw_set_transform(node_pos, deg_to_rad(9.718), node_scale)
		_node_style.bg_color = Color(AMBER_COLOR.r, AMBER_COLOR.g, AMBER_COLOR.b, 0.78 * pulse * node_reveal)
		draw_style_box(_node_style, Rect2(Vector2(-7.0, -8.0), Vector2(14.0, 16.0)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Gambar tanda '+' kecil di sebelah kanan kotak dengan kedipan halus
		var cross_alpha := (0.32 + 0.12 * sin(_elapsed * 2.4 + 1.0)) * node_reveal
		var cross_col := Color(CROSS_COLOR.r, CROSS_COLOR.g, CROSS_COLOR.b, cross_alpha)
		var cross_pos := CROSS_BASE_POS + Vector2(0.0, bob_y * 0.4) + _sample_assemble_offset(137) * 0.75
		draw_line(cross_pos + Vector2(0.9, -6.9), cross_pos + Vector2(-0.9, 6.9), cross_col, 1.2, true)
		draw_line(cross_pos + Vector2(-7.0, 0.0), cross_pos + Vector2(7.0, 0.0), cross_col, 1.2, true)


# Menghitung total panjang seluruh segmen garis di PATH_POINTS
func _get_total_path_length() -> float:
	var length := 0.0
	for i in range(PATH_POINTS.size() - 1):
		length += PATH_POINTS[i].distance_to(PATH_POINTS[i + 1])
	return length


# Menggambar garis putus-putus hanya sampai jarak max_dist (agar bisa dianimasikan memanjang / menyatu dari acak)
func _draw_partial_dashed_path(max_dist: float) -> void:
	var remaining := max_dist
	for i in range(PATH_POINTS.size() - 1):
		if remaining <= 0.0:
			break
		var a := PATH_POINTS[i]
		var b := PATH_POINTS[i + 1]
		var seg_len := a.distance_to(b)
		var draw_len := minf(remaining, seg_len)
		var seg_end := a.lerp(b, draw_len / maxf(seg_len, 0.001))
		if assemble_glitch <= 0.001:
			draw_dashed_line(a, seg_end, TRACE_COLOR, 2.0, 6.0, true, true)
		else:
			var slices := maxi(2, int(ceilf(draw_len / 18.0)))
			for s in range(slices):
				var t0 := float(s) / float(slices)
				var t1 := float(s + 1) / float(slices)
				var off := _sample_assemble_offset(i * 31 + s)
				var col: Color = TRACE_COLOR
				if assemble_glitch > 0.2 and ((i + s + int(floorf(_elapsed * 18.0))) % 7 == 0):
					col = Color(AMBER_COLOR.r, AMBER_COLOR.g, AMBER_COLOR.b, 0.45 * assemble_glitch)
				draw_dashed_line(a.lerp(seg_end, t0) + off, a.lerp(seg_end, t1) + off, col, 2.0, 6.0, true, true)
		remaining -= seg_len


func _sample_assemble_offset(seed_idx: int) -> Vector2:
	if assemble_glitch <= 0.001:
		return Vector2.ZERO
	var step_t: float = floorf(_elapsed * 24.0)
	var h1 := sin(float(seed_idx) * 19.73 + step_t * 7.13)
	var h2 := cos(float(seed_idx) * 11.47 + step_t * 5.89)
	return Vector2(h1 * 18.0, h2 * 14.0) * assemble_glitch


# Mencari posisi koordinat (Vector2) pada jarak tertentu di sepanjang jalur garis
func _sample_path_at(target_dist: float) -> Vector2:
	var remaining := target_dist
	for i in range(PATH_POINTS.size() - 1):
		var a := PATH_POINTS[i]
		var b := PATH_POINTS[i + 1]
		var seg_len := a.distance_to(b)
		if remaining <= seg_len or i == PATH_POINTS.size() - 2:
			return a.lerp(b, clampf(remaining / maxf(seg_len, 0.001), 0.0, 1.0))
		remaining -= seg_len
	return PATH_POINTS[-1]
