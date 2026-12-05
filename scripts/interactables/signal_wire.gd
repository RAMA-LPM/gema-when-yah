class_name SignalWire
extends Line2D
## Visual floor conduit connecting an InteractButton/PressurePlate to a gate or portal.

@export var source_button: InteractButton
@export var off_color: Color = Color(0.431, 0.463, 0.506, 0.45)
@export var on_color: Color = Color(0.28, 0.92, 0.55, 0.92)


func _ready() -> void:
	z_index = -2
	width = 1.5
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
