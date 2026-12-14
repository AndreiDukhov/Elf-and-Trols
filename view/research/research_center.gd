extends Node3D

const MODELS := [
	preload("res://view/research/tier_1/center.gltf"),
	preload("res://view/research/tier_2/center.gltf"),
	preload("res://view/research/tier_3/center.gltf"),
]
const FINISH := preload("res://view/research/center.gdshader")
const PAGE := preload("res://view/research/page.gdshader")
const WISPS := preload("res://view/research/wisps.gdshader")
const SMOKE := preload("res://view/town_hall/fire/chimney_smoke.tscn")
const HEIGHTS := [0.8611, 0.9334, 0.8667]
const SCALES := [0.96, 1.0, 1.09]
# Positions in each imported mesh, before placement rotation and footprint scaling.
const CHIMNEYS := {1: Vector3(0.109,0.855,-0.227), 3: Vector3(0.231,0.737,-0.338)}
const BOOKS := [Vector3(-0.078,0.234,0.345), Vector3(-0.106,0.198,0.347), Vector3(-0.256,0.151,0.253)]
const GEMS := {2: Vector3(0.106,0.84,-0.161), 3: Vector3(0.071,0.764,-0.053)}

static var _finishes: Dictionary = {}
static var _page_mesh: PlaneMesh
static var _wisps_mesh: ArrayMesh
var _hall: MeshInstance3D
var _page: MeshInstance3D
var _lights: Array[MeshInstance3D] = []


static func height(level: int, width: float) -> float:
	return HEIGHTS[level - 1] * SCALES[level - 1] * width


func assemble(level: int, width: float) -> void:
	var scene: PackedScene = MODELS[level - 1]
	var model: Node3D = scene.instantiate()
	model.name = "AcademyT%d" % level
	add_child(model)
	scale = Vector3.ONE * width * SCALES[level - 1]
	_hall = model.get_node("Hall")
	if not _finishes.has(level):
		var finish := ShaderMaterial.new()
		finish.shader = FINISH
		finish.set_shader_parameter("tier", level)
		for map: String in ["albedo", "normal", "metal_roughness"]:
			finish.set_shader_parameter(map + "_map", load(scene.resource_path.get_base_dir() + "/" + map + ".jpg"))
		_finishes[level] = finish
	_hall.material_override = _finishes[level]
	_hall.extra_cull_margin = 0.08
	if CHIMNEYS.has(level):
		var smoke := SMOKE.instantiate() as GPUParticles3D
		smoke.position = CHIMNEYS[level]
		smoke.scale = Vector3.ONE * (0.74 if level == 1 else 0.52)
		add_child(smoke)
	var spine: Vector3 = BOOKS[level - 1]
	_add_page(spine, level)
	_add_glow(spine + Vector3(0,0.046,0.024), Color("#ffb73b77"), 0.080 if level == 1 else 0.056)
	if GEMS.has(level):
		_add_glow(GEMS[level], Color("#44bfff"), 0.121)


func _add_page(spine: Vector3, level: int) -> void:
	if not _page_mesh:
		_page_mesh = PlaneMesh.new()
		_page_mesh.size = Vector2.ONE
		_page_mesh.subdivide_width = 12
		var paper := ShaderMaterial.new()
		paper.shader = PAGE
		_page_mesh.material = paper
	_page = MeshInstance3D.new()
	_page.name = "TurningPage"
	_page.mesh = _page_mesh
	_page.position = spine
	_page.rotation.x = 0.54
	_page.scale = Vector3.ONE * [0.108, 0.092, 0.055][level - 1]
	_page.custom_aabb = AABB(Vector3(-1,0,-0.5), Vector3(2,1.1,1))
	_page.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_page.hide()
	add_child(_page)


func _add_glow(origin: Vector3, color: Color, radius: float) -> void:
	if not _wisps_mesh:
		# One billboard batch for the soft halo and all its rising sparks.
		var batch := SurfaceTool.new()
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 16:
			for uv: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
				batch.set_uv(uv)
				batch.set_uv2(Vector2(i, 0))
				batch.add_vertex(Vector3(uv.x*2-1, uv.y*2-1, 0))
		var glow := ShaderMaterial.new()
		glow.shader = WISPS
		batch.set_material(glow)
		_wisps_mesh = batch.commit()
	var light := MeshInstance3D.new()
	light.mesh = _wisps_mesh
	light.position = origin
	light.scale = Vector3.ONE * radius
	light.custom_aabb = AABB(Vector3.ONE * -1.6, Vector3(3.2,3.6,3.2))
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light.set_instance_shader_parameter("tint", color)
	light.hide()
	add_child(light)
	_lights.append(light)


# Only live, visible buildings are sampled. Fog snapshots never start the effects.
func sample(seconds: float, job: Dictionary) -> void:
	var working := not job.is_empty()
	var power := 0.0
	if working:
		var progress := 1.0 - float(job["remaining"]) / maxf(1.0, float(job["duration"]))
		power = 0.5 + 0.5 * smoothstep(0.0, 1.0, progress)
	var motion := Vector2(seconds, power)
	_hall.set_instance_shader_parameter("animation", motion)
	for light: MeshInstance3D in _lights:
		light.show()
		light.set_instance_shader_parameter("animation", motion)
	var elapsed := fposmod(seconds, 1.65 if working else 6.6)
	_page.visible = elapsed < 0.92
	if _page.visible:
		_page.set_instance_shader_parameter("turn", smoothstep(0.0, 0.92, elapsed))
