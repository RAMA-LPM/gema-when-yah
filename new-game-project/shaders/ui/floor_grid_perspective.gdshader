shader_type canvas_item;

// Parameter yang bisa diubah langsung dari Inspector (ShaderMaterial -> Shader Parameters)
uniform vec4 line_color : source_color = vec4(0.149, 0.188, 0.239, 0.45); // Warna garis grid (#26303D)
uniform vec4 pulse_color : source_color = vec4(0.784, 0.616, 0.329, 1.0); // Warna sapuan cahaya amber (#C89D54)
uniform float horizon_offset = 0.22; // Jarak titik hilang di atas tepi grid (mengatur kemiringan perspektif)
uniform float grid_density_x = 13.0; // Kerapatan garis vertikal
uniform float grid_density_z = 2.0;  // Kerapatan garis horizontal (kedalaman)
uniform float scroll_speed = 0.08;   // Kecepatan lantai bergerak maju
uniform float line_thickness = 1.15; // Ketebalan garis dalam piksel
uniform float intro_alpha : hint_range(0.0, 1.0) = 1.0; // Dikontrol script saat fade-in intro

// Fungsi fragment() berjalan di GPU untuk setiap piksel pada area BgFloorGrid
void fragment() {
	// 1. Proyeksi UV datar menjadi koordinat perspektif 3D palsu
	float depth = max(UV.y, 0.001) + horizon_offset;
	vec2 grid_uv = vec2(
		(UV.x - 0.5) / depth * grid_density_x,
		(1.0 / depth) * grid_density_z + TIME * scroll_speed
	);

	// 2. Hitung jarak piksel ke garis grid terdekat & haluskan tepinya dengan fwidth (anti-aliasing)
	vec2 deriv = fwidth(grid_uv);
	vec2 grid = abs(fract(grid_uv - 0.5) - 0.5) / max(deriv, vec2(0.0001));
	float line_dist = min(grid.x, grid.y);
	float line_mask = 1.0 - smoothstep(0.0, line_thickness, line_dist);

	// 3. Pudarkan keempat tepi (kiri, kanan, atas, bawah) agar menyatu halus dengan background gelap
	float fade_x = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x);
	float fade_y = smoothstep(0.0, 0.16, UV.y) * smoothstep(1.0, 0.72, UV.y);
	float mask = line_mask * fade_x * fade_y;

	// 4. Gelombang cahaya amber tipis yang menyapu lantai dari belakang ke depan secara berulang
	float wave_pos = fract(TIME * 0.18);
	float pulse = exp(-pow((UV.y - wave_pos) * 5.5, 2.0));

	// 5. Gabungkan warna dasar garis, sapuan cahaya, mask tepi, dan alpha intro
	vec3 col = mix(line_color.rgb, pulse_color.rgb, pulse * 0.28);
	float alpha = mask * (line_color.a + pulse * 0.16) * intro_alpha;
	COLOR = vec4(col, alpha);
}
