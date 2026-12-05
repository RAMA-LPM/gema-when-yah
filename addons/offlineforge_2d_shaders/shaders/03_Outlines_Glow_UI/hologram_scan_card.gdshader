shader_type canvas_item;
// OfflineForge Godot 4 2D Shader — Sci-Fi Hologram
uniform vec4 holo_color : source_color = vec4(0.18, 0.85, 1.0, 1.0);
uniform float scan_speed : hint_range(0.5, 12.0) = 4.0;
uniform float opacity : hint_range(0.1, 1.0) = 0.82;

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    float scan = sin(UV.y * 90.0 - TIME * scan_speed * 6.0) * 0.5 + 0.5;
    float bar = smoothstep(0.92, 1.0, sin(UV.y * 5.0 - TIME * scan_speed));
    float luma = dot(tex.rgb, vec3(0.3, 0.59, 0.11));
    vec3 col = holo_color.rgb * (0.45 + luma * 0.9 + bar * 0.6);
    COLOR = vec4(col, tex.a * opacity * (0.75 + 0.25 * scan));
}
