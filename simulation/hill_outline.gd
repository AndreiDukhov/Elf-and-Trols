extends RefCounted

# Coordinates run across the entrance and uphill from it. Positive distance
# is inside the plateau. Both the simulation mask and the mesh sample it.
enum Shape { BLUFF, TEE, ELBOW, STEPPED }

var shape: Shape
var gate_offset: int
var _origin: Vector2
var _across: Vector2
var _inward: Vector2
var _half: Vector2
var _corner: float
var _left_cut: Vector2
var _right_cut: Vector2
var _phase: float


func _init(area: Rect2i, facing: Vector2i, width: int, kind: Shape, bevel: int, rng: RandomNumberGenerator) -> void:
	shape = kind
	var sideways := facing.x != 0
	_across = Vector2.DOWN if sideways else Vector2.RIGHT
	_inward = -Vector2(facing)
	_origin = Vector2(area.position + area.size * facing.max(Vector2i.ZERO))
	var span := area.size.y if sideways else area.size.x
	var depth := area.size.x if sideways else area.size.y
	_half = Vector2(span, depth) * 0.5
	_corner = minf(1.7 + bevel * 0.48, minf(span, depth) * 0.26)
	_phase = rng.randf_range(0.0, TAU)
	var spare := maxi(0, span - width - 2)
	var left := 0
	var right := 0
	var reach := depth * rng.randf_range(0.43, 0.56)
	match shape:
		Shape.TEE:
			left = floori(spare * 0.5)
			right = spare - left
		Shape.ELBOW:
			if rng.randf() < 0.5:
				left = spare
			else:
				right = spare
		Shape.STEPPED:
			left = roundi(spare * 0.60)
			right = spare - left
	_left_cut = Vector2(left, reach)
	_right_cut = Vector2(right, reach)
	if shape == Shape.STEPPED:
		if rng.randf() < 0.5:
			_left_cut.y *= 0.42
		else:
			_right_cut.y *= 0.42
	# Measure clearance from the two actual stem edges, including an elbow's inset.
	var clearance := mini(2, (span - left - right - width) >> 1)
	gate_offset = rng.randi_range(left + clearance, span - right - width - clearance)


func distance_to_rim(point: Vector2) -> float:
	var delta := point - _origin
	var u := delta.dot(_across)
	var v := delta.dot(_inward)
	var q := (Vector2(u, v) - _half).abs() - _half + Vector2.ONE * _corner
	var distance := _corner - q.max(Vector2.ZERO).length() - minf(maxf(q.x, q.y), 0.0)
	if _left_cut.x > 0.0:
		distance = minf(distance, _inlet(u, v, _left_cut))
	if _right_cut.x > 0.0:
		distance = minf(distance, _inlet(2.0 * _half.x - u, v, _right_cut))
	# Keep the six gate cells flush with their ramp. Break up the long rims
	# with the same small weathering offsets on both sides of each grid line.
	var weathering := sin(u * 0.85 + v * 0.39 + _phase) * 0.39 + sin(v * 1.33 - u * 0.37 + _phase) * 0.18
	return distance + weathering * smoothstep(0.0, 2.0, v)


func _inlet(u: float, v: float, cut: Vector2) -> float:
	const RADIUS := 1.1
	var q := Vector2(u, v) - cut + Vector2.ONE * RADIUS
	return q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - RADIUS
