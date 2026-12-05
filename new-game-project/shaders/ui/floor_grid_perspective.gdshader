shader_type canvas_item;

uniform vec4 line_color : source_color = vec4(0.149, 0.188, 0.239, 0.45);
uniform vec4 pulse_color : source_color = vec4(0.784, 0.616, 0.329, 1.0);
uniform float horizon_offset = 0.22;
uniform float grid_density_x = 13.0;
uniform float grid_density_z = 2.0;
uniform float scroll_speed = 0.08;
uniform float line_thickness = 1.15;
uniform float intro_alpha : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float depth = max(UV.y, 0.001) + horizon_offset;
	vec2 grid_uv = vec2(
		(UV.x - 0.5) / depth * grid_density_x,
		(1.0 / depth) * grid_density_z + TIME * scroll_speed
	);

	vec2 deriv = fwidth(grid_uv);
	vec2 grid = abs(fract(grid_uv - 0.5) - 0.5) / max(deriv, vec2(0.0001));
	float line_dist = min(grid.x, grid.y);
	float line_mask = 1.0 - smoothstep(0.0, line_thickness, line_dist);

	// Soft edge fade to blend seamlessly into the dark vignette background
	float fade_x = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x);
	float fade_y = smoothstep(0.0, 0.16, UV.y) * smoothstep(1.0, 0.72, UV.y);
	float mask = line_mask * fade_x * fade_y;

	// Subtle traveling echo pulse along the floor
	float wave_pos = fract(TIME * 0.18);
	float pulse = exp(-pow((UV.y - wave_pos) * 5.5, 2.0));

	vec3 col = mix(line_color.rgb, pulse_color.rgb, pulse * 0.28);
	float alpha = mask * (line_color.a + pulse * 0.16) * intro_alpha;
	COLOR = vec4(col, alpha);
}
