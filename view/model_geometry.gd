extends RefCounted

static var _boxes: Dictionary = {}
static var _profiles: Dictionary = {}

# Faces, bevel strips and corner triangles share positions but retain their own normals.
static func bevel_box(size: Vector3) -> ArrayMesh:
	if _boxes.has(size):
		return _boxes[size]
	var half := size * 0.5
	var bevel := minf(0.035, minf(half.x, minf(half.y, half.z)) * 0.19)
	var core := half - Vector3.ONE * bevel
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis: int in range(3):
		var b := (axis + 1) % 3
		var c := (axis + 2) % 3
		for side: int in [-1, 1]:
			var face := PackedVector3Array()
			for sign_pair: Vector2i in [Vector2i(-1,-1),Vector2i(1,-1),Vector2i(1,1),Vector2i(-1,1)]:
				var p := Vector3.ZERO
				p[axis] = half[axis] * side
				p[b] = core[b] * sign_pair.x
				p[c] = core[c] * sign_pair.y
				face.append(p)
			_polygon(st, face)
			for other: int in [-1, 1]:
				var strip := PackedVector3Array()
				for corner: Vector2i in [Vector2i(-1,0),Vector2i(1,0),Vector2i(1,1),Vector2i(-1,1)]:
					var p := Vector3.ZERO
					p[axis] = side * (half[axis] if corner.y == 0 else core[axis])
					p[b] = other * (core[b] if corner.y == 0 else half[b])
					p[c] = core[c] * corner.x
					strip.append(p)
				_polygon(st, strip)
	for x: int in [-1,1]:
		for y: int in [-1,1]:
			for z: int in [-1,1]:
				var signs := Vector3(x,y,z)
				_polygon(st, PackedVector3Array([(core + Vector3.RIGHT * bevel) * signs,
					(core + Vector3.UP * bevel) * signs, (core + Vector3.BACK * bevel) * signs]))
	st.generate_tangents()
	st.index()
	var mesh := st.commit()
	_boxes[size] = mesh
	return mesh


static func _polygon(st: SurfaceTool, points: PackedVector3Array) -> void:
	var normal := (points[1]-points[0]).cross(points[2]-points[0]).normalized()
	if normal.dot(points[0]) < 0:
		normal = -normal
	else:
		points.reverse()
	for i: int in range(1, points.size()-1):
		for p: Vector3 in [points[0], points[i], points[i+1]]:
			var uv := Vector2(p.x, -p.y)
			if absf(normal.y) > 0.7:
				uv = Vector2(p.z, p.x)
			elif absf(normal.x) > 0.7:
				uv = Vector2(p.z, -p.y)
			st.set_normal(normal)
			st.set_uv(uv)
			st.add_vertex(p)


# Rings run crown to sole. Each row describes height, horizontal radius,
# depth radius and forward/back offset in normalized model space.
static func profile(key: String, rings: Array, face: bool = false, folds: float = 0.0) -> ArrayMesh:
	if _profiles.has(key):
		return _profiles[key]
	const SIDES := 40
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for row: int in range(rings.size()):
		var ring: Vector4 = rings[row]
		for side: int in range(SIDES+1):
			var u := float(side)/SIDES
			var angle := (u - 0.5) * TAU
			var v := 0.5 - ring.x
			var radius := 1.0 + folds * (cos(angle*8.0 + v*1.1) + 0.45*sin(angle*13.0-v)) * sin(v*PI*0.85)
			var p := Vector3(sin(angle)*ring.y*radius, ring.x, -cos(angle)*ring.z*radius + ring.w)
			if face:
				var forehead := absf(u-0.5)
				var bridge := exp(-pow(forehead/0.039,2)) * exp(-pow((v-0.45)/0.17,2))
				var tip := exp(-pow(forehead/0.045,2)) * exp(-pow((v-0.53)/0.075,2))
				var cheek := exp(-pow((forehead-0.115)/0.057,2)) * exp(-pow((v-0.52)/0.12,2))
				var socket := exp(-pow((forehead-0.09)/0.04,2)) * exp(-pow((v-0.32)/0.052,2))
				p.z -= 0.105*bridge + 0.135*tip + 0.062*cheek - 0.056*socket
			vertices.append(p)
			uvs.append(Vector2(u,v))
	for row: int in range(rings.size()):
		for side: int in range(SIDES+1):
			var k := row*(SIDES+1)+side
			var across := vertices[row*(SIDES+1)+posmod(side+1,SIDES)] - vertices[row*(SIDES+1)+posmod(side-1,SIDES)]
			var down := vertices[mini(row+1,rings.size()-1)*(SIDES+1)+side] - vertices[maxi(row-1,0)*(SIDES+1)+side]
			normals.append(across.cross(down).normalized())
			if row < rings.size()-1 and side < SIDES:
				indices.append_array(PackedInt32Array([k,k+SIDES+1,k+1,k+1,k+SIDES+1,k+SIDES+2]))
	# Independent cap normals keep the sleeve and boot rims crisp, even from above.
	for row: int in [0,rings.size()-1]:
		var upward := row == 0
		var start := vertices.size()
		var ring: Vector4 = rings[row]
		var normal := Vector3.UP if upward else Vector3.DOWN
		vertices.append(Vector3(0,ring.x,ring.w))
		normals.append(normal)
		uvs.append(Vector2(0.5,0.5))
		for side in range(SIDES+1):
			var p := vertices[row*(SIDES+1)+side]
			vertices.append(p)
			normals.append(normal)
			uvs.append(Vector2(0.5+p.x,0.5+p.z))
			if side < SIDES:
				var a := start+side+1
				indices.append_array(PackedInt32Array([start,a,a+1] if upward else [start,a+1,a]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.generate_tangents()
	var mesh := st.commit()
	_profiles[key] = mesh
	return mesh
