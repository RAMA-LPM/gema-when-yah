class_name FacilityBackdrop
extends Node
## Lapisan atmosfer global khusus level gameplay:
## - BgGridLayer (layer -10): grid teknis samar di luar ruangan (tertutup lantai ruangan di layer 0)
## - AtmosphereLayer (layer 10): vignette pinggir layar + partikel debu halus melayang
## Otomatis aktif di scene gameplay dan sembunyi di HomeScreen / EndingScreen / CreditsScreen.

const GRID_SPACING := 36.0
const GRID_LINE_COLOR := Color(0.145, 0.192, 0.255, 0.16)
const GRID_CROSS_COLOR := Color(0.784, 0.616, 0.329, 0.12)

@onready var bg_grid_layer: CanvasLayer = $BgGridLayer
@onready var grid_canvas: Control = $BgGridLayer/GridCanvas
@onready var atmosphere_layer: CanvasLayer = $AtmosphereLayer
@onready var vignette: TextureRect = $AtmosphereLayer/Vignette
@onready var dust_particles: CPUParticles2D = $AtmosphereLayer/DustParticles

var _is_active: bool = false
var _last_scene_path: String = ""
var _last_viewport_size: Vector2 = Vector2.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if grid_canvas != null and not grid_canvas.draw.is_connected(_draw_blueprint_grid):
		grid_canvas.draw.connect(_draw_blueprint_grid)
	set_active(false)
	call_deferred(&"sync_to_current_scene")


func _process(_delta: float) -> void:
	_sync_viewport_layout()
	var current_scene := get_tree().current_scene
	var path := current_scene.scene_file_path if current_scene != null else ""
	if path != _last_scene_path:
		_last_scene_path = path
		sync_to_current_scene()


func is_active() -> bool:
	return _is_active


func set_active(active: bool) -> void:
	_is_active = active
	if bg_grid_layer != null:
		bg_grid_layer.visible = active
	if atmosphere_layer != null:
		atmosphere_layer.visible = active
	if dust_particles != null:
		dust_particles.emitting = active
	if active and grid_canvas != null:
		grid_canvas.queue_redraw()


func sync_to_current_scene() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method(&"_is_in_gameplay_scene"):
		set_active(bool(gm.call(&"_is_in_gameplay_scene")))
		return
	var current_scene := get_tree().current_scene
	if current_scene == null:
		set_active(false)
		return
	var path := current_scene.scene_file_path
	set_active(not path.is_empty() and not path.contains("/scenes/ui/"))


func _sync_viewport_layout() -> void:
	if not is_inside_tree():
		return
	var vp := get_viewport()
	if vp == null:
		return
	var vp_size := vp.get_visible_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0 or vp_size == _last_viewport_size:
		return
	_last_viewport_size = vp_size
	if dust_particles != null:
		dust_particles.position = vp_size * 0.5
		dust_particles.emission_rect_extents = vp_size * 0.55
	if grid_canvas != null:
		grid_canvas.queue_redraw()


func _draw_blueprint_grid() -> void:
	if grid_canvas == null:
		return
	var sz := grid_canvas.size
	if sz.x <= 1.0 or sz.y <= 1.0:
		return

	var cols := int(ceil(sz.x / GRID_SPACING))
	var rows := int(ceil(sz.y / GRID_SPACING))

	for c in range(cols + 1):
		var x := float(c) * GRID_SPACING
		grid_canvas.draw_line(Vector2(x, 0.0), Vector2(x, sz.y), GRID_LINE_COLOR, 1.0)

	for r in range(rows + 1):
		var y := float(r) * GRID_SPACING
		grid_canvas.draw_line(Vector2(0.0, y), Vector2(sz.x, y), GRID_LINE_COLOR, 1.0)

	for c in range(0, cols + 1, 3):
		for r in range(0, rows + 1, 3):
			var p := Vector2(float(c) * GRID_SPACING, float(r) * GRID_SPACING)
			grid_canvas.draw_line(p + Vector2(-3.0, 0.0), p + Vector2(3.0, 0.0), GRID_CROSS_COLOR, 1.0)
			grid_canvas.draw_line(p + Vector2(0.0, -3.0), p + Vector2(0.0, 3.0), GRID_CROSS_COLOR, 1.0)
