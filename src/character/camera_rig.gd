class_name ThirdPersonRig
extends Node3D
const NAMEPLATE_LAYER: int = 1 << 19
## Local presentation only; never replicated.
var yaw: float = 0.0
var pitch: float = -0.3
var distance: float = 5.5
var pivot: Node3D
var arm: SpringArm3D
var camera: Camera3D
var input_enabled: bool = true
var target_height: float = 1.5
var outdoor_zoom := 5.5
var touch_look := false

func _ready() -> void:
	position.y = 1.5
	pivot = Node3D.new()
	add_child(pivot)
	arm = SpringArm3D.new()
	arm.spring_length = distance
	arm.collision_mask = 1
	arm.margin = 0.2
	pivot.add_child(arm)
	camera = Camera3D.new()
	camera.fov = 65.0
	arm.add_child(camera)
	camera.current = true
	restore_pointer()

func restore_pointer() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if touch_look else Input.MOUSE_MODE_CAPTURED

func rotate_view(relative: Vector2, sensitivity: float = 0.003) -> void:
	if input_enabled:
		yaw -= relative.x * sensitivity
		pitch = clampf(pitch - relative.y * sensitivity, -1.15, 0.35)

func zoom_view(amount: float) -> void:
	if input_enabled:
		distance = clampf(distance + amount, 2.0, 10.0)

func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	var mouse_look := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	mouse_look = mouse_look or (touch_look and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	if event is InputEventMouseMotion and mouse_look:
		rotate_view(event.relative)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_view(-0.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_view(0.5)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			restore_pointer()

func _process(delta: float) -> void:
	position.y = lerpf(position.y, target_height, 1.0 - exp(-10.0 * delta))
	pivot.rotation.y = lerp_angle(pivot.rotation.y, yaw, 1.0 - exp(-15.0 * delta))
	pivot.rotation.x = lerpf(pivot.rotation.x, pitch, 1.0 - exp(-15.0 * delta))
	arm.spring_length = lerpf(arm.spring_length, distance, 1.0 - exp(-12.0 * delta))

func movement_direction(touch_stick: Vector2 = Vector2.ZERO) -> Vector2:
	if not touch_look and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return Vector2.ZERO
	var input := touch_stick if not touch_stick.is_zero_approx() else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := Vector3(input.x, 0, input.y).rotated(Vector3.UP, yaw)
	return Vector2(direction.x, direction.z)

func frame_room(new_yaw: float, indoors: bool) -> void:
	if indoors and camera.far > SchoolCampus.INDOOR_VIEW_DISTANCE:
		outdoor_zoom = distance
	yaw = new_yaw
	pitch = -0.16 if indoors else -0.30
	distance = 3.3 if indoors else outdoor_zoom
	pivot.rotation = Vector3(pitch, yaw, 0.0)
	arm.spring_length = distance
	camera.far = SchoolCampus.INDOOR_VIEW_DISTANCE if indoors else 4000.0
	reset_physics_interpolation()

func set_nameplates_visible(visible: bool) -> void:
	if visible:
		camera.cull_mask |= NAMEPLATE_LAYER
	else:
		camera.cull_mask &= ~NAMEPLATE_LAYER
