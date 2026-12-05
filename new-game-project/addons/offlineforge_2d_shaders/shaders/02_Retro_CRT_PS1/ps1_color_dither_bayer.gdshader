shader_type canvas_item;
// OfflineForge Godot 4 2D Shader — PS1 4x4 Bayer Dither & Color Quantize
uniform float color_steps : hint_range(2.0, 32.0) = 6.0;
uniform float dither_strength : hint_range(0.0, 1.0) = 0.45;
uniform float pixel_size : hint_range(1.0, 12.0) = 2.0;

float bayer4(vec2 p) {
    int x = int(mod(p.x, 4.0));
    int y = int(mod(p.y, 4.0));
    int idx = y * 4 + x;
    float m[16] = float[16](0.0,8.0,2.0,10.0, 12.0,4.0,14.0,6.0, 3.0,11.0,1.0,9.0, 15.0,7.0,13.0,5.0);
    return (m[idx] / 16.0) - 0.5;
}

void fragment() {
    vec2 px = floor(FRAGCOORD.xy / pixel_size);
    vec4 tex = texture(TEXTURE, UV);
    float b = bayer4(px) * dither_strength / color_steps;
    vec3 q = floor((tex.rgb + b) * color_steps + 0.5) / color_steps;
    COLOR = vec4(clamp(q, 0.0, 1.0), tex.a);
}
