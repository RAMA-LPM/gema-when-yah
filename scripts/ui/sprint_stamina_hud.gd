class_name SprintStaminaHud
extends CanvasLayer
## Screen-space HUD bar showing player sprint stamina and 4-second cooldown state.

const COLOR_READY := Color(0.36, 0.88, 0.92, 1.0)
const COLOR_SPRINTING := Color(0.56, 0.96, 1.0, 1.0)
const COLOR_RECOVERING := Color(0.784, 0.616, 0.329, 1.0)
const COLOR_COOLDOWN := Color(0.88, 0.32, 0.24, 1.0)
const COLOR_BORDER_IDLE := Color(0.784, 0.616, 0.329, 0.6)
const COLOR_BORDER_COOLDOWN := Color(0.88, 0.32, 0.24, 0.85)

@export var input_controller: PlayerInputController
@export var panel: PanelContainer
@export var status_label: Label
@export var fill_bar: ColorRect

var _is_on_cooldown: bool = false
var _is_sprinting: bool = false
var _ratio: float = 1.0
var _panel_style: StyleBoxFlat


func _ready() -> void:
	if panel != null:
		var base_style := panel.get_theme_stylebox(&"panel")
		if base_style is StyleBoxFlat:
			_panel_style = base_style.duplicate() as StyleBoxFlat
			panel.add_theme_stylebox_override(&"panel", _panel_style)
	_resolve_input_controller()
	if input_controller != null:
		if not input_controller.stamina_changed.is_connected(_on_stamina_changed):
			input_controller.stamina_changed.connect(_on_stamina_changed)
		_apply_state(
			input_controller.get_stamina_ratio(),
			input_controller.is_sprinting(),
			input_controller.is_on_cooldown(),
			input_controller.get_cooldown_remaining()
		)
	else:
		_apply_state(1.0, false, false, 0.0)


func _process(_delta: float) -> void:
	if fill_bar == null:
		return
	if _is_on_cooldown:
		var pulse := 0.68 + 0.32 * absf(sin(Time.get_ticks_msec() * 0.01))
		fill_bar.modulate.a = pulse
	else:
		fill_bar.modulate.a = 1.0


func _resolve_input_controller() -> void:
	if input_controller != null or get_parent() == null:
		return
	for child in get_parent().get_children():
		if child is PlayerInputController:
			input_controller = child as PlayerInputController
			return


func _on_stamina_changed(
	stamina_ratio: float,
	sprinting: bool,
	on_cooldown: bool,
	cooldown_remaining: float
) -> void:
	_apply_state(stamina_ratio, sprinting, on_cooldown, cooldown_remaining)


func _apply_state(
	stamina_ratio: float,
	sprinting: bool,
	on_cooldown: bool,
	cooldown_remaining: float
) -> void:
	_ratio = clampf(stamina_ratio, 0.0, 1.0)
	_is_sprinting = sprinting
	_is_on_cooldown = on_cooldown

	if fill_bar != null:
		fill_bar.anchor_right = _ratio
		if _is_on_cooldown:
			fill_bar.color = COLOR_COOLDOWN
		elif _is_sprinting:
			fill_bar.color = COLOR_SPRINTING
		elif _ratio < 0.999:
			fill_bar.color = COLOR_RECOVERING
		else:
			fill_bar.color = COLOR_READY

	if status_label != null:
		if _is_on_cooldown:
			status_label.text = "CD %.1fs" % maxf(0.0, cooldown_remaining)
			status_label.add_theme_color_override(&"font_color", COLOR_COOLDOWN)
		elif _is_sprinting:
			status_label.text = "SPRINT"
			status_label.add_theme_color_override(&"font_color", COLOR_SPRINTING)
		elif _ratio < 0.999:
			status_label.text = "PULIH"
			status_label.add_theme_color_override(&"font_color", COLOR_RECOVERING)
		else:
			status_label.text = "SIAP"
			status_label.add_theme_color_override(&"font_color", COLOR_READY)

	if _panel_style != null:
		_panel_style.border_color = COLOR_BORDER_COOLDOWN if _is_on_cooldown else COLOR_BORDER_IDLE
