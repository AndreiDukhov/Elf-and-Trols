extends RefCounted

enum Finish { PLAIN, TIMBER, IRON, LINEN, LEATHER, MAIL, FUR, HAIR }
const ALBEDO := [null, preload("res://view/art/timber.jpg"), preload("res://view/art/iron.jpg"),
	preload("res://view/art/linen.jpg"), preload("res://view/art/leather.jpg"), preload("res://view/art/mail.jpg"),
	preload("res://view/art/fur.jpg"), preload("res://view/art/hair.jpg")]
const NORMALS := [null, preload("res://view/art/timber_normal.png"), preload("res://view/art/iron_normal.png"),
	preload("res://view/art/linen_normal.png"), preload("res://view/art/leather_normal.png"), preload("res://view/art/mail_normal.png"),
	preload("res://view/art/fur_normal.png"), preload("res://view/art/hair_normal.png")]
const ROUGHNESS := [0.8, 0.81, 0.48, 0.92, 0.65, 0.45, 0.94, 0.62]
# Reference swatch colors keep the chosen dyes, skin and team palette legible.
const SWATCH := [Color.WHITE, Color("#806f5d"), Color("#757274"), Color("#a49b88"), Color("#825138"),
	Color("#929295"), Color("#897d6d"), Color("#5e4937")]

static func paint(part: MeshInstance3D, finish: Finish) -> MeshInstance3D:
	var mat := part.material_override as StandardMaterial3D
	var tint := mat.albedo_color
	var reference: Color = SWATCH[finish]
	mat.albedo_texture = ALBEDO[finish]
	mat.normal_enabled = true
	mat.normal_texture = NORMALS[finish]
	mat.normal_scale = 0.52 if finish != Finish.MAIL else 0.84
	mat.albedo_color = Color(minf(1, tint.r / reference.r), minf(1, tint.g / reference.g), minf(1, tint.b / reference.b))
	mat.roughness = ROUGHNESS[finish]
	mat.metallic = 0.65 if finish in [Finish.IRON, Finish.MAIL] else 0.0
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return part
