extends Node3D

var fill: MeshInstance3D
var bar_width: float
var previous_ratio: float = -1.0


func configure(width: float, elevation: float) -> void:
	bar_width = width
	position.y = elevation
	rotation_degrees.x = -55.0
	_quad(Vector2(width + 0.08, 0.107), Color("#192628"), 0.0)
	fill = _quad(Vector2(width, 0.071), Color("#a1d7a3"), 0.009)


func refresh(health: float, maximum: float, selected: bool) -> void:
	visible = selected or health + 0.01 < maximum
	var ratio := clampf(health / maxf(maximum, 0.01), 0.0, 1.0)
	if ratio == previous_ratio:
		return
	previous_ratio = ratio
	fill.scale.x = maxf(0.001, ratio)
	fill.position.x = (ratio - 1.0) * bar_width * 0.5
	var material: StandardMaterial3D = fill.material_override
	material.albedo_color = Color("#db7664").lerp(Color("#9adbab"), ratio)


func _quad(dimensions: Vector2, color: Color, depth: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = dimensions
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	node.mesh = quad
	node.material_override = material
	node.position.z = depth
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node
