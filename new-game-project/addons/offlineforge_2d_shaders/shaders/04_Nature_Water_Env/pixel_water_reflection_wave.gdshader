shader_type canvas_item;
// OfflineForge Godot 4 2D Shader — Cozy Pixel Water Ripples
uniform vec4 deep_color : source_color = vec4(0.06, 0.28, 0.52, 0.92);
uniform vec4 foam_color : source_color = vec4(0.62, 0.92, 1.0, 1.0);
uniform float wave_speed : hint_range(0.2, 6.0) = 2.0;
uniform float pixel_snap : hint_range(16.0, 128.0) = 48.0;

void fragment() {
    vec2 uv = floor(UV * pixel_snap) / pixel_snap;
    float w1 = sin(uv.x * 26.0 + TIME * wave_speed + uv.y * 8.0);
    float w2 = cos(uv.y * 32.0 - TIME * wave_speed * 1.3);
    float foam = step(0.84, (w1 + w2) * 0.5);
    vec4 tex = texture(TEXTURE, UV + vec2(w1 * 0.006, 0.0));
    vec3 col = mix(mix(tex.rgb, deep_color.rgb, 0.55), foam_color.rgb, foam * 0.75);
    COLOR = vec4(col, tex.a);
}
