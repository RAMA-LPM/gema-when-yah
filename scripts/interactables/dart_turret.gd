class_name DartTurret
extends StaticBody2D
## Turret dinding yang menembakkan DartProjectile secara periodik ke arah fire_direction.

signal fired(projectile: DartProjectile)

const DEFAULT_PROJECTILE_SCENE := preload("res://scenes/interactables/dart_projectile.tscn")
const DEFAULT_FIRE_SFX := preload("res://assets/audio/sfx/free_game_sfx_sampler/02_Lasers_Weapons/laser_weapon_blaster_01.wav")

@export var fire_direction: Vector2 = Vector2.RIGHT
@export_range(0.3, 15.0, 0.1) var fire_interval: float = 2.2
@export_range(0.0, 15.0, 0.1) var initial_delay: float = 0.0
@export_range(30.0, 320.0, 5.0) var projectile_speed: float = 110.0
@export var blocked_by_echo: bool = true
@export var reset_on_echo_loop: bool = true

@export_group("Visuals & Audio")
@export var turret_sprite: Sprite2D
@export var projectile_scene: PackedScene = DEFAULT_PROJECTILE_SCENE
@export var play_sfx: bool = true
@export var fire_sfx: AudioStream = DEFAULT_FIRE_SFX

var _fire_timer: float = 0.0


func _ready() -> void:
	if reset_on_echo_loop:
		add_to_group(&"echo_resettable")
	_sync_rotation()
	_fire_timer = initial_delay if initial_delay > 0.0 else fire_interval


func _process(delta: float) -> void:
	_fire_timer -= delta
	if _fire_timer <= 0.0:
		_fire_timer = fire_interval
		fire_now()


func reset_for_echo_loop() -> void:
	if not reset_on_echo_loop:
		return
	_fire_timer = initial_delay if initial_delay > 0.0 else fire_interval


func fire_now() -> DartProjectile:
	var scene_to_spawn := projectile_scene if projectile_scene != null else DEFAULT_PROJECTILE_SCENE
	if scene_to_spawn == null or not is_inside_tree():
		return null

	var dart := scene_to_spawn.instantiate() as DartProjectile
	if dart == null:
		return null

	var dir := fire_direction.normalized() if fire_direction != Vector2.ZERO else Vector2.RIGHT
	var parent_node := get_tree().current_scene if get_tree().current_scene != null else get_parent()
	if parent_node == null:
		dart.queue_free()
		return null

	dart.global_position = global_position + dir * 10.0
	dart.setup(dir, projectile_speed, blocked_by_echo)
	parent_node.add_child(dart)

	if play_sfx and fire_sfx != null:
		EchoEffects.play_world_sfx(self, global_position, fire_sfx, -14.0, randf_range(0.95, 1.08))

	fired.emit(dart)
	return dart


func _sync_rotation() -> void:
	if turret_sprite == null:
		return
	var dir := fire_direction.normalized() if fire_direction != Vector2.ZERO else Vector2.RIGHT
	turret_sprite.rotation = dir.angle()
