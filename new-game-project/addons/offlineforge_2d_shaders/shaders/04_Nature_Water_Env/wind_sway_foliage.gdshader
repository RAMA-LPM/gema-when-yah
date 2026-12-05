shader_type canvas_item;
// OfflineForge Godot 4 2D Shader — Bottom-Anchored Wind Sway
uniform float speed : hint_range(0.2, 8.0) = 2.4;
uniform float strength : hint_range(0.0, 30.0) = 8.0;
uniform float detail : hint_range(0.0, 5.0) = 1.5;

void vertex() {
    float weight = clamp(1.0 - UV.y, 0.0, 1.0);
    float sway = sin(TIME * speed + VERTEX.x * 0.05 * detail) * strength * weight * weight;
    VERTEX.x += sway;
}
