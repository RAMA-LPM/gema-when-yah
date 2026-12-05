shader_type canvas_item;

// Nilai 0.0 = normal, > 0.0 = aktif glitch (dikontrol oleh script saat burst)
uniform float glitch_amount : hint_range(0.0, 1.0) = 0.0;
uniform float slice_count = 14.0;
uniform float max_shift = 0.032;
uniform float chroma_shift = 0.012;

varying vec4 v_modulate;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void vertex() {
	// Simpan warna & alpha modulate dari node TextureRect
	v_modulate = COLOR;
}

void fragment() {
	if (glitch_amount <= 0.001) {
		COLOR = texture(TEXTURE, UV) * v_modulate;
	} else {
		float time_step = floor(TIME * 24.0);
		float slice_id = floor(UV.y * slice_count);
		float rnd = hash11(slice_id + time_step * 7.13);

		// Hanya sebagian irisan horizontal yang bergeser tiap frame glitch
		float active = step(0.45, rnd);
		float dir = (hash11(slice_id * 3.7 + time_step) - 0.5) * 2.0;
		float shift = active * dir * max_shift * glitch_amount;

		vec2 uv_main = vec2(UV.x + shift, UV.y);
		vec2 uv_warm = vec2(UV.x + shift + chroma_shift * glitch_amount, UV.y);
		vec2 uv_cool = vec2(UV.x + shift - chroma_shift * glitch_amount, UV.y);

		vec4 tex_main = (uv_main.x >= 0.0 && uv_main.x <= 1.0) ? texture(TEXTURE, uv_main) : vec4(0.0);
		vec4 tex_warm = (uv_warm.x >= 0.0 && uv_warm.x <= 1.0) ? texture(TEXTURE, uv_warm) : vec4(0.0);
		vec4 tex_cool = (uv_cool.x >= 0.0 && uv_cool.x <= 1.0) ? texture(TEXTURE, uv_cool) : vec4(0.0);

		// Gabungkan warna huruf utama dengan ghost cyan-biru dan amber (#C89D54)
		vec3 col = tex_main.rgb * v_modulate.rgb;
		col += vec3(0.784, 0.616, 0.329) * tex_warm.a * (1.0 - tex_main.a) * 0.65 * glitch_amount;
		col += vec3(0.45, 0.72, 0.90) * tex_cool.a * (1.0 - tex_main.a) * 0.55 * glitch_amount;

		float alpha = max(tex_main.a, max(tex_warm.a, tex_cool.a) * 0.65 * glitch_amount) * v_modulate.a;
		COLOR = vec4(col, alpha);
	}
}
