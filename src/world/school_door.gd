class_name SchoolDoor
extends Area3D
## Traversal coordinates are relative to the visible threshold plane.
signal approached(player: TownPlayer)
const CAMERA_LAYER := 1 << 2
const PORTAL_DEPTH := -0.14
const SWING_DURATION := 0.52
const GRIP_SWING_DELAY := 0.53
const GRIP_WALK_DELAY := 1.03

enum Style { SINGLE, DOUBLE }

var room_id: StringName
var destination: SchoolDoor
var width: float
var height: float
var arrival_distance: float
var style: Style
var hinges: Array[Node3D] = []
var grip: Marker3D
var swing: Tween
var traveller: TownPlayer

func _init(room: StringName, at: Vector3, yaw: float, opening_width: float, opening_height: float, clearance: float, leaf_style: Style = Style.SINGLE) -> void:
	room_id = room
	position = at
	rotation.y = yaw
	width = opening_width
	height = opening_height
	arrival_distance = clearance
	style = leaf_style
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var box := BoxShape3D.new()
	box.size = Vector3(minf(width, 1.72), height, 0.58)
	var threshold := CollisionShape3D.new()
	threshold.position.y = height * 0.5
	threshold.shape = box
	add_child(threshold)

func _ready() -> void:
	set_physics_process(monitoring)

func _physics_process(_delta: float) -> void:
	for body: Node3D in get_overlapping_bodies():
		if body is TownPlayer:
			approached.emit(body)

func install_leaves() -> void:
	_install_recess()
	if style == Style.SINGLE:
		_install_leaf(minf(width - 0.06, 1.62), 1.0)
	else:
		_install_leaf(width * 0.5 - 0.04, 1.0)
		_install_leaf(width * 0.5 - 0.04, -1.0)

func _install_recess() -> void:
	# A short inset masks the prefab wall as the player walks into the threshold.
	var opening := minf(width - 0.04, 1.66) if style == Style.SINGLE else width - 0.04
	for side: float in [-1.0, 1.0]:
		SchoolRoom.paint_box(self, Vector3(side * opening * 0.5, height * 0.5, -0.18), Vector3(0.075, height, 0.42), Color("3f5961"))
	SchoolRoom.paint_box(self, Vector3(0.0, height * 0.5, -0.40), Vector3(opening, height, 0.045), Color("182b34"))
	SchoolRoom.paint_box(self, Vector3(0.0, 0.017, -0.19), Vector3(opening, 0.034, 0.42), Color("879c9e"))
	SchoolRoom.paint_box(self, Vector3(0.0, height - 0.025, -0.19), Vector3(opening, 0.05, 0.42), Color("435760"))

func _install_leaf(span: float, side: float) -> void:
	var hinge := Node3D.new()
	hinge.position.x = -span * side * (0.5 if style == Style.SINGLE else 1.0)
	add_child(hinge)
	hinges.append(hinge)
	var leaf_center := Vector3(span * 0.5 * side, height * 0.5, 0)
	var leaf_size := Vector3(span, height - 0.06, 0.07)
	SchoolRoom.paint_box(hinge, leaf_center, leaf_size, Color("6f9295"))
	SchoolRoom.paint_box(hinge, Vector3(leaf_center.x, height * 0.72, 0.039), Vector3(span * 0.67, height * 0.32, 0.02), Color("adc9cf"))
	var handle_x := (span - 0.16) * side
	SchoolRoom.paint_box(hinge, Vector3(handle_x, 0.99, 0.056), Vector3(0.052, 0.052, 0.06), Color("aa8662"))
	var knob := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.041
	sphere.height = 0.082
	knob.mesh = sphere
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("e0bd85")
	brass.metallic = 0.42
	brass.roughness = 0.42
	knob.material_override = brass
	knob.position = Vector3(handle_x, 0.99, 0.104)
	hinge.add_child(knob)
	if style == Style.SINGLE:
		grip = Marker3D.new()
		grip.name = "KnobPalmContact"
		grip.position = knob.position + Vector3(0.0, 0.012, 0.038)
		hinge.add_child(grip)
	var camera_body := AnimatableBody3D.new()
	camera_body.collision_layer = CAMERA_LAYER
	camera_body.collision_mask = 0
	camera_body.sync_to_physics = false
	hinge.add_child(camera_body)
	var camera_box := BoxShape3D.new()
	camera_box.size = leaf_size + Vector3(0.00, 0.00, 0.13)
	var camera_shape := CollisionShape3D.new()
	camera_shape.position = leaf_center
	camera_shape.shape = camera_box
	camera_body.add_child(camera_shape)

func swing_open(wait_for_grip: bool = false, arriving: bool = false) -> void:
	if swing != null and swing.is_valid():
		swing.kill()
	swing = create_tween().set_trans(Tween.TRANS_SINE)
	if wait_for_grip:
		swing.tween_interval(GRIP_SWING_DELAY)
	for index in range(hinges.size()):
		var hinge := hinges[index]
		var angle := deg_to_rad(84.0) * (1.0 if index == 0 else -1.0)
		if arriving:
			hinge.rotation.y = angle
		var opening := swing if index == 0 else swing.parallel()
		opening.tween_property(hinge, "rotation:y", angle, 0.0 if arriving else SWING_DURATION)
	swing.tween_interval(1.35)
	for index in range(hinges.size()):
		var closing := swing if index == 0 else swing.parallel()
		closing.tween_property(hinges[index], "rotation:y", 0.0, 0.45)

func can_grip() -> bool:
	return style == Style.SINGLE and absf(hinges[0].rotation.y) < deg_to_rad(8.0)

func grip_stand() -> Vector3:
	var hand_side := minf(width - 0.06, 1.62) * 0.5 - 0.40 if style == Style.SINGLE else 0.0
	return to_global(Vector3(hand_side, 0.0, 0.52))

func crossing_goal() -> Vector3:
	return to_global(Vector3(0.0, 0.0, PORTAL_DEPTH - 0.10))

func depth(at: Vector3) -> float:
	return to_local(at).z

func arrival() -> Vector3:
	return global_position + global_basis.z * arrival_distance + Vector3.UP * 0.07

func approach() -> Vector3:
	return -global_basis.z
