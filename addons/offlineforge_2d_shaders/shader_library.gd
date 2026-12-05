@tool
extends Node
class_name OFShaders
## OfflineForge 2D Shader Library Helper for Godot 4.x
## Usage:
##   var mat := OFShaders.apply(my_sprite, "01_Combat_HitFX/hit_flash_white")
##   mat.set_shader_parameter("flash_amount", 1.0)

const BASE_PATH := "res://addons/offlineforge_2d_shaders/shaders/"

static func load_shader(shader_path: String) -> Shader:
	var full := shader_path
	if not full.begins_with("res://"):
		full = BASE_PATH + shader_path
	if not full.ends_with(".gdshader"):
		full += ".gdshader"
	return load(full) as Shader

static func apply(node: CanvasItem, shader_path: String, params: Dictionary = {}) -> ShaderMaterial:
	var sh := load_shader(shader_path)
	if sh == null:
		push_warning("OFShaders: Could not load shader: " + shader_path)
		return null
	var mat := ShaderMaterial.new()
	mat.shader = sh
	for k in params.keys():
		mat.set_shader_parameter(k, params[k])
	node.material = mat
	return mat
