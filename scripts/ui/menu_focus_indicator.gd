class_name MenuFocusIndicator
extends Control
## Menggambar titik fokus amber (12x12 px) lengkap dengan pendar cahaya di samping tombol menu aktif.

const DOT_COLOR := Color(0.784, 0.616, 0.329, 0.92) # #C89D54

var _elapsed: float = 0.0 # Penghitung waktu untuk efek denyut glow


# Dipanggil tiap frame untuk memperbarui waktu dan menggambar ulang indikator
func _process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()


# Menggambar lapisan cahaya luar (glow) dan titik inti amber di tengah node
func _draw() -> void:
	var center := size * 0.5
	var pulse := 0.88 + 0.12 * sin(_elapsed * 3.4) # Denyut halus antara 0.76 dan 1.0

	# 5 lapis lingkaran transparan bertumpuk untuk meniru efek blur 20 px di Figma
	for step in range(5):
		var r := lerpf(24.0, 8.0, float(step) / 4.0) * pulse
		var a := lerpf(0.03, 0.18, float(step) / 4.0)
		draw_circle(center, r, Color(DOT_COLOR.r, DOT_COLOR.g, DOT_COLOR.b, a))

	# Titik utama berdiameter 12 px (radius 6 px)
	draw_circle(center, 6.0, DOT_COLOR)
