shader_type canvas_item;
// OfflineForge Godot 4 2D Shader — Crisp 8-Direction Pixel Outline
uniform vec4 outline_color : source_color = vec4(1.0, 0.92, 0.25, 1.0);
uniform float thickness : hint_range(0.0, 8.0) = 1.0;

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    vec2 ps = TEXTURE_PIXEL_SIZE * thickness;
    float a = 0.0;
    a = max(a, texture(TEXTURE, UV + vec2(ps.x, 0.0)).a);
    a = max(a, texture(TEXTURE, UV + vec2(-ps.x, 0.0)).a);
    a = max(a, texture(TEXTURE, UV + vec2(0.0, ps.y)).a);
    a = max(a, texture(TEXTURE, UV + vec2(0.0, -ps.y)).a);
    a = max(a, texture(TEXTURE, UV + vec2(ps.x, ps.y)).a);
    a = max(a, texture(TEXTURE, UV + vec2(-ps.x, ps.y)).a);
    a = max(a, texture(TEXTURE, UV + vec2(ps.x, -ps.y)).a);
    a = max(a, texture(TEXTURE, UV + vec2(-ps.x, -ps.y)).a);
    COLOR = mix(vec4(outline_color.rgb, a * outline_color.a), tex, tex.a);
}
