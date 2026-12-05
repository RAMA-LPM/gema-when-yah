class_name PlayerInputController
extends Node
## Reads configurable InputMap directional actions and forwards them to Mover4DirComponent.

@export var mover: Mover4DirComponent

@export_group("Input Actions")
@export var action_left: StringName = &"move_left"
@export var action_right: StringName = &"move_right"
@export var action_up: StringName = &"move_up"
@export var action_down: StringName = &"move_down"


func _ready() -> void:
	if mover == null:
		push_warning("PlayerInputController: 'mover' is not assigned in Inspector.")


func _physics_process(_delta: float) -> void:
	if mover == null:
		return
	var input_dir := Input.get_vector(action_left, action_right, action_up, action_down)
	mover.set_move_direction(input_dir)
