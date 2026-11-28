extends Camera3D

const TILT: float = PI * 55.0 / 180.0
const MIN_HEIGHT: float = 7.0
const EDGE: float = 16.0

var map_size: float
var focus := Vector2.ZERO
var height: float = 17.0
var maximum_height: float = 30.0
var edge_scroll: bool = true
var dragging: bool = false


func configure(bounds: float, initial_focus: Vector2) -> void:
	map_size = bounds
	height = clampf(bounds * 0.32, 17.0, 24.0)
	maximum_height = bounds * 0.64
	far = bounds * 2.5
	focus = initial_focus
	fov = 50.0
	rotation.x = -TILT
	_update_transform()


func _process(delta: float) -> void:
	var direction := Vector2.ZERO
	if get_window().has_focus():
		direction.x = float(Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))
		direction.x -= float(Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
		direction.y = float(Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))
		direction.y -= float((Input.is_physical_key_pressed(KEY_W) and Input.is_key_pressed(KEY_SHIFT)) or Input.is_key_pressed(KEY_UP))
		var bounds := get_viewport().get_visible_rect()
		var cursor := get_viewport().get_mouse_position()
		if edge_scroll and not dragging and bounds.has_point(cursor) and get_viewport().gui_get_hovered_control() == null:
			direction.x += float(cursor.x > bounds.end.x - EDGE) - float(cursor.x < bounds.position.x + EDGE)
			direction.y += float(cursor.y > bounds.end.y - EDGE) - float(cursor.y < bounds.position.y + EDGE)
	else:
		dragging = false
	focus += direction.limit_length() * height * delta
	_update_transform()


func set_focus(target: Vector2) -> void:
	focus = target
	_update_transform()


func ground_at(screen: Vector2) -> Variant:
	var plane := Plane(Vector3.UP, 0.0)
	return plane.intersects_ray(project_ray_origin(screen), project_ray_normal(screen))


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE and not event.pressed:
		dragging = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_MIDDLE and event.pressed:
			dragging = true
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			height = maxf(MIN_HEIGHT, height - maxf(2.0, height * 0.115))
			_update_transform()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			height = minf(maximum_height, height + maxf(2.0, height * 0.13))
			_update_transform()
	elif event is InputEventMouseMotion and dragging:
		var previous: Variant = ground_at(event.position - event.relative)
		var current_point: Variant = ground_at(event.position)
		if previous is Vector3 and current_point is Vector3:
			var shift: Vector3 = previous - current_point
			focus += Vector2(shift.x, shift.z)
			_update_transform()


func _update_transform() -> void:
	var offset := height / tan(TILT)
	focus.x = clampf(focus.x, 0.0, map_size)
	focus.y = clampf(focus.y, 0.0, map_size - offset)
	position = Vector3(focus.x, height, focus.y + offset)
