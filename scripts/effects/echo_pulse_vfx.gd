class_name EchoPulseVfx
extends Node2D
## Expanding visual echo pulse ring with synchronized PointLight2D flash.

@export var ring_rect: ColorRect
@export var pulse_light: PointLight2D

var _material: ShaderMaterial


func play(
	pulse_color: Color = Color(0.45, 0.88, 1.0, 0.92),
	max_radius: float = 56.0,
	duration: float = 0.6,
	light_energy: float = 1.4
) -> void:
	if ring_rect != null:
		if ring_rect.material is ShaderMaterial:
			_material = (ring_rect.material as ShaderMaterial).duplicate() as ShaderMaterial
			ring_rect.material = _material
			_material.set_shader_parameter(&"ring_color", pulse_color)
			_material.set_shader_parameter(&"progress", 0.0)
		ring_rect.position = Vector2(-max_radius, -max_radius)
		ring_rect.size = Vector2(max_radius * 2.0, max_radius * 2.0)

	if pulse_light != null:
		pulse_light.color = Color(pulse_color.r, pulse_color.g, pulse_color.b, 1.0)
		pulse_light.energy = light_energy
		pulse_light.texture_scale = maxf(0.35, max_radius / 48.0)

	var tween := create_tween()
	tween.set_parallel(true)
	if _material != null:
		tween.tween_method(_set_progress, 0.0, 1.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if pulse_light != null:
		tween.tween_property(pulse_light, "energy", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(pulse_light, "texture_scale", pulse_light.texture_scale * 1.45, duration)
	tween.chain().tween_callback(queue_free)


func _set_progress(value: float) -> void:
	if _material != null:
		_material.set_shader_parameter(&"progress", value)
