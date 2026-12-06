class_name GemaSplashScreen
extends AweSplashScreen
## Main-Menu-styled minimalist splash screen for GEMA without extra text clutter.

const DEFAULT_GLITCH_SFX := preload("res://assets/audio/sfx/logo_glitch.mp3")
const SIGNAL_AMBER := Color(0.784, 0.616, 0.329, 1.0)

@export_group("Timing")
@export_range(0.2, 5.0, 0.05) var hold_duration: float = 0.85

@export_group("Visuals")
@export var accent_color: Color = SIGNAL_AMBER

@export_group("Audio")
@export var glitch_sfx: AudioStream = DEFAULT_GLITCH_SFX
@export_range(-40.0, 6.0, 0.5) var glitch_volume_db: float = -10.0

@onready var bg_spotlight_glow: TextureRect = $BackgroundLayer/BgSpotlightGlow
@onready var bg_floor_grid: ColorRect = $AspectNode/BgFloorGrid
@onready var logo_main: TextureRect = $AspectNode/LogoGEMA/LogoMain
@onready var logo_echo_1: TextureRect = $AspectNode/LogoGEMA/LogoEcho1
@onready var logo_echo_2: TextureRect = $AspectNode/LogoGEMA/LogoEcho2
@onready var echo_trace_layer: EchoTraceLayer = $AspectNode/EchoTraceLayer
@onready var glitch_cuts: Array[ColorRect] = [
	$AspectNode/LogoGEMA/GlitchCut1,
	$AspectNode/LogoGEMA/GlitchCut2,
	$AspectNode/LogoGEMA/GlitchCut3,
	$AspectNode/LogoGEMA/GlitchCut4,
]

var _glitch_base_x: Array[float] = []
var _intro_tween: Tween
var _glitch_tween: Tween
var _hold_tween: Tween


func _exit_tree() -> void:
	_kill_tweens()


func _ready() -> void:
	super._ready()
	_cache_glitch_base_x()
	if Engine.is_editor_hint():
		return
	_prepare_intro_state()


## Returns the display name used by SplashContainer tooling.
func get_splash_screen_name() -> String:
	return "GEMA"


## Starts the Main-Menu-styled intro reveal and signals completion when done.
func play() -> void:
	if Engine.is_editor_hint():
		return
	_prepare_intro_state()
	_play_intro_sequence()


func _cache_glitch_base_x() -> void:
	if not _glitch_base_x.is_empty():
		return
	for cut in glitch_cuts:
		if cut != null:
			_glitch_base_x.append(cut.position.x)


func _prepare_intro_state() -> void:
	_kill_tweens()
	_cache_glitch_base_x()
	if bg_spotlight_glow != null:
		bg_spotlight_glow.modulate.a = 0.0
	if bg_floor_grid != null and bg_floor_grid.material is ShaderMaterial:
		var grid_mat := bg_floor_grid.material as ShaderMaterial
		grid_mat.set_shader_parameter(&"pulse_color", accent_color)
		grid_mat.set_shader_parameter(&"intro_alpha", 0.0)
	if logo_main != null:
		logo_main.modulate.a = 0.0
		if logo_main.material is ShaderMaterial:
			(logo_main.material as ShaderMaterial).set_shader_parameter(&"glitch_amount", 0.85)
	if logo_echo_1 != null:
		logo_echo_1.modulate.a = 0.0
		logo_echo_1.position = Vector2(0.0, 26.0)
	if logo_echo_2 != null:
		logo_echo_2.modulate.a = 0.0
		logo_echo_2.position = Vector2(0.0, 68.0)
	for i in range(mini(glitch_cuts.size(), _glitch_base_x.size())):
		if glitch_cuts[i] != null:
			glitch_cuts[i].position.x = _glitch_base_x[i]
	if echo_trace_layer != null:
		echo_trace_layer.trace_progress = 0.0
		echo_trace_layer.node_reveal = 0.0
		echo_trace_layer.assemble_glitch = 1.0


func _play_intro_sequence() -> void:
	_intro_tween = create_tween().set_parallel(true)

	if bg_spotlight_glow != null:
		_intro_tween.tween_property(bg_spotlight_glow, "modulate:a", 1.0, 0.85).set_ease(Tween.EASE_OUT)
	if bg_floor_grid != null and bg_floor_grid.material is ShaderMaterial:
		var grid_mat := bg_floor_grid.material as ShaderMaterial
		_intro_tween.tween_property(grid_mat, "shader_parameter/intro_alpha", 1.0, 0.85).set_ease(Tween.EASE_OUT)

	if logo_main != null:
		_intro_tween.tween_property(logo_main, "modulate:a", 1.0, 0.5).set_delay(0.1).set_ease(Tween.EASE_OUT)
	if logo_echo_1 != null:
		_intro_tween.tween_property(logo_echo_1, "modulate:a", 0.35, 0.55).set_delay(0.24).set_ease(Tween.EASE_OUT)
		_intro_tween.tween_property(logo_echo_1, "position:y", 44.0, 0.6).set_delay(0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if logo_echo_2 != null:
		_intro_tween.tween_property(logo_echo_2, "modulate:a", 0.14, 0.6).set_delay(0.36).set_ease(Tween.EASE_OUT)
		_intro_tween.tween_property(logo_echo_2, "position:y", 96.0, 0.65).set_delay(0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	if echo_trace_layer != null:
		_intro_tween.tween_property(echo_trace_layer, "trace_progress", 1.0, 0.85).set_delay(0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_intro_tween.tween_property(echo_trace_layer, "assemble_glitch", 0.0, 0.72).set_delay(0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_intro_tween.tween_property(echo_trace_layer, "node_reveal", 1.0, 0.4).set_delay(0.78).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_play_glitch_settle_pulse()
	_intro_tween.finished.connect(_on_intro_reveal_finished, CONNECT_ONE_SHOT)


func _play_glitch_settle_pulse() -> void:
	if glitch_sfx != null:
		EchoEffects.play_ui_sfx(self, glitch_sfx, glitch_volume_db, randf_range(0.95, 1.05))
	if logo_main == null or not (logo_main.material is ShaderMaterial):
		return

	var logo_mat := logo_main.material as ShaderMaterial
	var cut_idx: int = randi() % glitch_cuts.size() if not glitch_cuts.is_empty() else -1
	var cut: ColorRect = glitch_cuts[cut_idx] if cut_idx >= 0 and cut_idx < _glitch_base_x.size() else null
	var base_x: float = _glitch_base_x[cut_idx] if cut != null else 0.0
	var shift_x: float = randf_range(-6.0, 6.0)

	_glitch_tween = create_tween()
	_glitch_tween.tween_property(logo_mat, "shader_parameter/glitch_amount", 0.35, 0.14).set_delay(0.1)
	if cut != null:
		_glitch_tween.parallel().tween_property(cut, "position:x", base_x + shift_x, 0.08).set_delay(0.1)
	_glitch_tween.tween_property(logo_mat, "shader_parameter/glitch_amount", 0.0, 0.18)
	if cut != null:
		_glitch_tween.parallel().tween_property(cut, "position:x", base_x, 0.14)


func _on_intro_reveal_finished() -> void:
	if not is_inside_tree():
		return
	if echo_trace_layer != null:
		echo_trace_layer.spawn_echo_ring(1.0)
	_hold_tween = create_tween()
	_hold_tween.tween_interval(maxf(hold_duration, 0.15))
	_hold_tween.tween_callback(finished_animation)


func _kill_tweens() -> void:
	for tw in [_intro_tween, _glitch_tween, _hold_tween]:
		if tw != null and tw.is_valid():
			tw.kill()
	_intro_tween = null
	_glitch_tween = null
	_hold_tween = null
