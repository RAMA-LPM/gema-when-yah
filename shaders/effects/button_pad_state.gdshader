shader_type canvas_item;

uniform float is_active : hint_range(0.0, 1.0) = 0.0;
uniform vec4 idle_pad_color : source_color = vec4(0.95, 0.36, 0.20, 1.0);
uniform vec4 active_pad_color : source_color = vec4(0.24, 0.94, 0.52, 1.0);
uniform float pulse_speed = 3.2;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float red_excess = tex.r - max(tex.g, tex.b);
	if (tex.a > 0.05 && red_excess > 0.25) {
		float shade = clamp(tex.r / 0.937, 0.5, 1.05);
		float pulse = 0.84 + 0.16 * sin(TIME * pulse_speed);
		vec3 target = mix(idle_pad_color.rgb * pulse, active_pad_color.rgb, is_active);
		COLOR = vec4(target * shade, tex.a);
	} else {
		COLOR = tex;
	}
}
