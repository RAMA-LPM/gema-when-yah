shader_type canvas_item;
// OfflineForge Godot 4 2D Shader — CRT Scanlines & Barrel Curvature
uniform float curvature : hint_range(0.0, 0.25) = 0.08;
uniform float scanline_density : hint_range(60.0, 480.0) = 200.0;
uniform float scanline_strength : hint_range(0.0, 0.6) = 0.22;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.35;

void fragment() {
    vec2 cc = UV - 0.5;
    float dist = dot(cc, cc);
    vec2 uv = UV + cc * dist * curvature * 4.0;
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
        COLOR = vec4(0.0, 0.0, 0.0, 1.0);
    } else {
        vec4 tex = texture(TEXTURE, uv);
        float scan = sin(uv.y * scanline_density * 3.14159) * 0.5 + 0.5;
        tex.rgb *= 1.0 - scan * scanline_strength;
        tex.rgb *= 1.0 - dist * vignette_strength * 2.2;
        COLOR = tex;
    }
}
