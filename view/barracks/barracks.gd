extends RefCounted

const MODELS := [
	preload("res://view/barracks/tier_1/barracks.gltf"),
	preload("res://view/barracks/tier_2/barracks.gltf"),
	preload("res://view/barracks/tier_3/barracks.gltf"),
	preload("res://view/barracks/tier_4/barracks.gltf"),
]
const CLOTH := preload("res://view/barracks/banners.gdshader")
const HEIGHTS := [0.8828, 1.0, 0.8517, 0.9802]
const SCALES := [0.94, 1.02, 1.11, 1.13]
static var _finishes: Dictionary = {}


static func height(level: int, width: float) -> float:
	return HEIGHTS[level - 1] * SCALES[level - 1] * width


static func make(parent: Node3D, size: Vector3, level: int) -> void:
	var scene: PackedScene = MODELS[level - 1]
	var model: Node3D = scene.instantiate()
	model.name = "BarracksT%d" % level
	model.scale = Vector3.ONE * minf(size.x, size.z) * SCALES[level - 1]
	parent.add_child(model)
	var hall: MeshInstance3D = model.get_node("Hall")
	if not _finishes.has(level):
		var finish := ShaderMaterial.new()
		finish.shader = CLOTH
		finish.set_shader_parameter("tier", level)
		for map: String in ["albedo", "normal", "metal_roughness"]:
			finish.set_shader_parameter(map + "_map", load(scene.resource_path.get_base_dir() + "/" + map + ".jpg"))
		_finishes[level] = finish
	hall.material_override = _finishes[level]
	hall.extra_cull_margin = 0.05
	parent.set_meta("barracks_hall", hall)
