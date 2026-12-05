class_name MenuFocusIndicator
extends Control
## Draws the glowing amber focus dot next to the active menu item.

const DOT_COLOR := Color(0.784, 0.616, 0.329, 0.92) # #C89D54

var _elapsed: float = 0.0


func _process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var pulse := 0.88 + 0.12 * sin(_elapsed * 3.4)

	# Soft outer amber glow matching Figma's 20px blur around the 12px dot
	for step in range(5):
		var r := lerpf(24.0, 8.0, float(step) / 4.0) * pulse
		var a := lerpf(0.03, 0.18, float(step) / 4.0)
		draw_circle(center, r, Color(DOT_COLOR.r, DOT_COLOR.g, DOT_COLOR.b, a))

	# Crisp 12x12 inner dot (radius 6)
	draw_circle(center, 6.0, DOT_COLOR)
