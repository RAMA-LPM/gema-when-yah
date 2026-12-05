shader_type canvas_item;
// OfflineForge Godot 4 2D Shader — Diamond Pixel Screen Transition
uniform float progress : hint_range(0.0, 1.0) = 0.5;
uniform float tile_size : hint_range(6.0, 48.0) = 18.0;
uniform vec4 wipe_color : source_color = vec4(0.04, 0.06, 0.12, 1.0);

void fragment() {
    vec2 cell = fract(UV * tile_size) - 0.5;
    float dist = abs(cell.x) + abs(cell.y);
    float sweep = (UV.x + UV.y) * 0.5;
    float mask = step(dist, progress * 2.0 - sweep * 0.9);
    COLOR = vec4(wipe_color.rgb, mask * wipe_color.a);
}
