shader_type canvas_item;
// OfflineForge Godot 4 2D Shader — Fire Edge Dissolve (Zero Noise Texture Needed)
uniform float progress : hint_range(0.0, 1.0) = 0.35;
uniform float edge_width : hint_range(0.01, 0.25) = 0.08;
uniform float pixel_scale : hint_range(4.0, 128.0) = 32.0;
uniform vec4 burn_color : source_color = vec4(1.0, 0.45, 0.05, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.95, 0.55, 1.0);

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}
float vnoise(vec2 p) {
    vec2 i = floor(p); vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    float n = vnoise(floor(UV * pixel_scale) * 0.35) * 0.65 + vnoise(UV * 10.0) * 0.35;
    if (n < progress) discard;
    float edge = smoothstep(progress + edge_width, progress, n);
    vec3 fire = mix(burn_color.rgb, core_color.rgb, edge * edge);
    COLOR = vec4(mix(tex.rgb, fire, edge), tex.a);
}
