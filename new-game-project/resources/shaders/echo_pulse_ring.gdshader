shader_type canvas_item;
// Expanding dual-ring echo pulse shader for death and button-press feedback.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 ring_color : source_color = vec4(0.45, 0.88, 1.0, 0.9);
uniform float ring_thickness : hint_range(0.01, 0.25) = 0.075;
uniform float echo_lag : hint_range(0.0, 0.4) = 0.18;

void fragment() {
	float dist = length(UV - vec2(0.5)) * 2.0;
	if (dist > 1.0) {
		discard;
	}

	float primary_radius = progress * 0.92;
	float secondary_radius = max(0.0, (progress - echo_lag) / max(0.001, 1.0 - echo_lag)) * 0.88;

	float primary_ring = smoothstep(ring_thickness, 0.0, abs(dist - primary_radius));
	float secondary_ring = 0.0;
	if (progress > echo_lag) {
		secondary_ring = smoothstep(ring_thickness * 0.8, 0.0, abs(dist - secondary_radius)) * 0.5;
	}

	// Soft interior aura near the expanding wavefront
	float inner_glow = smoothstep(primary_radius, max(0.0, primary_radius - 0.22), dist)
		* step(dist, primary_radius) * 0.14;

	float fade = pow(1.0 - progress, 1.35);
	float alpha = clamp((primary_ring + secondary_ring + inner_glow) * fade, 0.0, 1.0) * ring_color.a;
	COLOR = vec4(ring_color.rgb, alpha);
}
