class_name SignalWire
extends Line2D
## Visual floor conduit connecting an InteractButton/PressurePlate to a gate or portal.

@export var source_button: InteractButton
@export var off_color: Color = Color(0.784, 0.54, 0.22, 0.62)
@export var on_color: Color = Color(0.28, 0.95, 0.55, 0.96)


func _ready() -> void:
	z_index = -3
	width = 2.0
	antialiased = false
	if is_instance_valid(source_button):
		if not source_button.toggled.is_connected(_on_source_toggled):
			source_button.toggled.connect(_on_source_toggled)
		_sync_color(source_button.is_pressed(), false)
	else:
		default_color = off_color


func _on_source_toggled(is_pressed: bool) -> void:
	_sync_color(is_pressed, true)


func _sync_color(active: bool, animate: bool) -> void:
	var target := on_color if active else off_color
	if not animate or not is_inside_tree():
		default_color = target
		return
	var tw := create_tween()
	tw.tween_property(self, "default_color", target, 0.16).set_ease(Tween.EASE_OUT)
