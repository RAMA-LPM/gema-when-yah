shader_type canvas_item;
// OfflineForge Godot 4 2D Shader — Circular Iris Scene Wipe
uniform float progress : hint_range(0.0, 1.0) = 0.45;
uniform vec2 focus_point = vec2(0.5, 0.5);
uniform vec4 mask_color : source_color = vec4(0.03, 0.04, 0.08, 1.0);

void fragment() {
    float dist = length(UV - focus_point);
    float radius = (1.0 - progress) * 0.85;
    COLOR = vec4(mask_color.rgb, step(radius, dist) * mask_color.a);
}
