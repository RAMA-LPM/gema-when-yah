shader_type canvas_item;

uniform float hologram_value : hint_range(0, 1) = 0.75;
uniform float hologram_noise_x : hint_range(0, 20) = 10;
uniform float hologram_speed : hint_range(0, 4) = 1.0;
uniform vec4 tint_color : source_color = vec4(0.2, 0.92, 0.15, 1);

uniform float fade : hint_range(0.0, 1.0) = 1.0;


float holo_on(float a, float b, float c, float time)
{
	return step(c, sin(time + a * cos(time * b)));
}


float generate_noise(vec2 uv)
{
	return fract(sin(dot(uv.xy, vec2(12.9898, 78.233))) * 43758.5453);
}


float horizontal_row_mark(vec2 uv, float time)
{
	return (9. + fract(uv.y * 20. + time)) * 0.1;
}


vec4 tint_holo_color(vec4 txt, vec4 color)
{
	vec3 tint = vec3(dot(txt.rgb, vec3(.22, .7, .07)));
	tint.rgb *= color.rgb;
	txt.rgb = mix(txt.rgb,tint.rgb,color.a);
	return txt;
}


void fragment()
{
	vec4 txt = texture(TEXTURE, UV);
	float _time = TIME * hologram_speed;
	vec2 _uv = UV;

	float atm_shift_x = 1. / (1. + 30. * (_uv.y - fract(_time / 4.0)) * (_uv.y - fract(_time / 4.0)));
	float horizontal_shift = atm_shift_x * sin(_uv.y * hologram_noise_x * 100.0 + _time) / (50. * max(hologram_value, 0.001)) * holo_on(4., 4., .3, TIME) * (1. + cos(_time * 70.));
	_uv.x += horizontal_shift;

	float vertical_shift = .02 * holo_on(2., 3., .9, TIME) * (sin(_time) * sin(_time * 20.) + (0.5 + 0.1 * sin(_time * 20.) * cos(_time)));
	_uv.y = fract(_uv.y + vertical_shift);

	vec4 holo_txt = texture(TEXTURE, _uv);
	holo_txt.rb = texture(TEXTURE, _uv - vec2(.05, 0.) * holo_on(2., 1.5, .9, TIME)).rb;

	holo_txt *= horizontal_row_mark(_uv, _time);
	holo_txt.a = (holo_txt.a + generate_noise(_uv) * 0.5) * txt.a * 0.8;

	vec4 hologram = mix(txt, holo_txt, hologram_value);
	vec4 output_color = tint_holo_color(hologram, tint_color);

	output_color.a *= fade;
	COLOR = output_color;
}


