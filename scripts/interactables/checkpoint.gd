class_name Checkpoint
extends Area2D
## Memperbarui titik respawn (EchoRecorderComponent) saat disentuh MC hidup.
## Cocok untuk level berukuran besar seperti Level 5 agar pemain tidak mengulang dari awal ruangan.

signal activated(checkpoint_position: Vector2)

const DEFAULT_SAVE_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/08_UI_Chimes_Confirm/ui_chime_save_01.wav")

@export var actor_group: StringName = &"player"
@export var one_shot: bool = true
@export var reset_recording_on_activate: bool = true
@export var clear_echoes_on_activate: bool = true
@export var toast_message: String = "[CHECKPOINT] Titik rekonstruksi diperbarui."

@export_group("Visuals & Audio")
@export var sprite: AnimatedSprite2D
@export var checkpoint_light: PointLight2D
@export var inactive_modulate: Color = Color(0.55, 0.58, 0.65, 0.55)
@export var active_modulate: Color = Color(0.45, 0.95, 1.0, 1.0)
@export var save_sfx: AudioStream = DEFAULT_SAVE_SFX

var _activated: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_apply_visuals()


func is_activated() -> bool:
	return _activated


func _on_body_entered(body: Node2D) -> void:
	if _activated and one_shot:
		return
	if not is_instance_valid(body) or body.is_queued_for_deletion():
		return
	if not body.is_in_group(actor_group) or body.is_in_group(&"echo"):
		return

	var recorder := _find_echo_recorder(body)
	if recorder == null or recorder.is_dead():
		return

	_activated = true
	recorder.set_spawn_position(global_position, reset_recording_on_activate, clear_echoes_on_activate)
	_apply_visuals()

	if is_inside_tree():
		EchoEffects.spawn_echo_pulse(self, global_position, Color(0.35, 0.95, 1.0, 0.92), 46.0, 0.55, 1.45)
		if save_sfx != null:
			EchoEffects.play_echo_sfx(self, global_position, save_sfx, -5.0, 1.0)
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and not toast_message.is_empty():
			gm.call(&"request_toast", toast_message, 2.5)

	activated.emit(global_position)


func _apply_visuals() -> void:
	if sprite != null:
		sprite.modulate = active_modulate if _activated else inactive_modulate
		if _activated:
			sprite.play(&"default")
		else:
			sprite.pause()
	if checkpoint_light != null:
		checkpoint_light.color = Color(0.28, 0.92, 1.0, 1.0) if _activated else Color(0.784, 0.616, 0.329, 1.0)
		checkpoint_light.energy = 1.15 if _activated else 0.45


func _find_echo_recorder(body: Node) -> EchoRecorderComponent:
	for child in body.get_children():
		if child is EchoRecorderComponent:
			return child as EchoRecorderComponent
	return null
