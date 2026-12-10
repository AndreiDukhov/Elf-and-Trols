extends RefCounted

const MODELS := {
	0: preload("res://view/town_hall/tier_0/hall.gltf"),
	1: preload("res://view/town_hall/tier_1/hall.gltf"),
	2: preload("res://view/town_hall/tier_2/hall.gltf"),
	3: preload("res://view/town_hall/tier_4/hall.gltf"),
	4: preload("res://view/town_hall/tier_5/hall.gltf"),
}
const HERALDRY := preload("res://view/town_hall/heraldry.gdshader")
const FIRE := preload("res://view/town_hall/fire/brazier.tscn")
const SMOKE := preload("res://view/town_hall/fire/chimney_smoke.tscn")
# Each supplied model occupies one unit across its longest horizontal edge.
const HEIGHTS := [0.6641, 0.6779, 0.8019, 0.8613, 0.9802]
const VISUAL_SCALES := [
	Vector3.ONE,
	Vector3(1.22, 1.26, 1.22),
	Vector3(1.30, 1.34, 1.30),
	Vector3(1.44, 1.48, 1.44),
	Vector3(1.45, 1.48, 1.45),
]
# Emitter origins sit at the coals, in the unscaled model's local space. W scales the small flame preset.
const BRAZIERS := [
	[Vector4(-0.283, 0.146, 0.141, 0.085)],
	[],
	[],
	[Vector4(-0.139, 0.260, 0.245, 0.039), Vector4(0.133, 0.253, 0.268, 0.039)],
	[Vector4(-0.296, 0.524, -0.265, 0.092), Vector4(0.300, 0.505, -0.269, 0.092),
		Vector4(-0.294, 0.452, 0.252, 0.092), Vector4(0.309, 0.506, 0.245, 0.092),
		Vector4(-0.123, 0.239, 0.348, 0.035), Vector4(0.122, 0.224, 0.350, 0.035)],
]
# The origins are just inside each chimney mouth, in the unscaled model.
const COTTAGE_CHIMNEY := Vector3(-0.108, 0.785, -0.145)
const CHIMNEYS := {
	1: Vector3(0.250, 0.665, -0.065),
	2: COTTAGE_CHIMNEY,
	3: Vector3(-0.340, 0.657, -0.125),
}
static var _finishes: Dictionary = {}


static func height(level: int, width: float) -> float:
	return float(HEIGHTS[level]) * model_scale(level, width).y


static func model_scale(level: int, width: float) -> Vector3:
	return VISUAL_SCALES[level] * width


static func make(parent: Node3D, size: Vector3, team: Color, level: int) -> void:
	var scene: PackedScene = MODELS[level]
	var model: Node3D = scene.instantiate()
	model.name = "TownHallT%d" % level
	model.scale = model_scale(level, minf(size.x, size.z))
	parent.add_child(model)
	if not _finishes.has(level):
		var finish := ShaderMaterial.new()
		finish.shader = HERALDRY
		var folder := scene.resource_path.get_base_dir()
		finish.set_shader_parameter("tier", level)
		finish.set_shader_parameter("albedo_map", load(folder + "/albedo.jpg"))
		finish.set_shader_parameter("normal_map", load(folder + "/normal.jpg"))
		finish.set_shader_parameter("metal_roughness_map", load(folder + "/metal_roughness.jpg"))
		_finishes[level] = finish
	for surface: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		surface.material_override = _finishes[level]
		surface.set_instance_shader_parameter("team_color", team)
	for bowl: Vector4 in BRAZIERS[level]:
		var fire: Node3D = FIRE.instantiate()
		fire.position = Vector3(bowl.x, bowl.y, bowl.z)
		fire.scale = Vector3.ONE * bowl.w
		model.add_child(fire, true)
		if bowl.w >= 0.08:
			var glow := OmniLight3D.new()
			glow.light_color = Color("#ff9d47")
			glow.light_energy = 0.6
			glow.light_specular = 0.25
			glow.omni_range = bowl.w * model.scale.x * 2.4
			glow.position.y = 0.25
			fire.add_child(glow)
	if CHIMNEYS.has(level):
		var opening: Vector3 = CHIMNEYS[level]
		var smoke := SMOKE.instantiate() as GPUParticles3D
		smoke.position = opening * model.scale
		parent.add_child(smoke)
	var player := model.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if player != null:
		var wind := player.get_animation(&"FlagWind")
		wind.loop_mode = Animation.LOOP_LINEAR
		player.play(&"FlagWind")
