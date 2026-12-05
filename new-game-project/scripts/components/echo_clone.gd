class_name EchoClone
extends CharacterBody2D
## Pale-blue holographic echo that replays a dead player's recorded positions and button interactions.

@export var sprite: AnimatedSprite2D
@export var echo_light: PointLight2D
@export var loop_replay: bool = true

var _recording: Array[Dictionary] = []
var _replay_index: int = 0
var _finished: bool = false


func _ready() -> void:
	add_to_group(&"player")
	add_to_group(&"echo")


func setup(recording_data: Array[Dictionary], frames: SpriteFrames = null, should_loop: bool = true) -> void:
	_recording = recording_data.duplicate()
	loop_replay = should_loop
	_replay_index = 0
	_finished = false

	if sprite != null and frames != null:
		sprite.sprite_frames = frames

	if not _recording.is_empty():
		_apply_sample(_recording[0], false)


func restart_replay() -> void:
	_replay_index = 0
	_finished = false
	if not _recording.is_empty():
		_apply_sample(_recording[0], false)


func _physics_process(_delta: float) -> void:
	if _recording.is_empty() or _finished:
		return

	if _replay_index >= _recording.size():
		if _recording.size() == 1 or not loop_replay:
			_finished = true
			return
		if _recording.size() >= 20:
			EchoEffects.spawn_echo_pulse(self, global_position, Color(0.42, 0.85, 1.0, 0.45), 26.0, 0.35, 0.4)
		_replay_index = 0

	_apply_sample(_recording[_replay_index], true)
	_replay_index += 1


func _apply_sample(sample: Dictionary, allow_interact: bool = true) -> void:
	global_position = sample.get("pos", global_position)

	if sprite != null and sprite.sprite_frames != null:
		var anim_name: StringName = sample.get("anim", &"idle_down")
		if sprite.sprite_frames.has_animation(anim_name):
			sprite.animation = anim_name
		sprite.frame = int(sample.get("frame", 0))
		sprite.pause()

	if allow_interact and bool(sample.get("interact", false)):
		_trigger_overlapping_buttons()


func _trigger_overlapping_buttons() -> void:
	var tree := get_tree()
	if tree == null:
		return
	for node in tree.get_nodes_in_group(&"interact_button"):
		if node is InteractButton:
			(node as InteractButton).interact_by_actor(self)
