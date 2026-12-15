extends SceneTree
## Offline scene authoring; saved modules are normal editable Godot scenes.
const MODULES: String = "res://scenes/world/modules/"
var paints: Dictionary[String, StandardMaterial3D] = {}
var boxes: Dictionary[Vector3, BoxMesh] = {}
var foliage_paints: Dictionary[String, ShaderMaterial] = {}

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# The dummy renderer does not retain MultiMesh buffers when saving resources.
	if DisplayServer.get_name() == "headless":
		printerr("Build the courtyard without --headless so MultiMesh buffers are saved.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(MODULES)
	var builders: Dictionary[String, String] = {"_facade": "facade_bay", "_school": "school_building", "_tree": "cherry_tree", "_bench": "bench", "_planter": "planter", "_gate": "entrance_gate", "_bulletin": "bulletin_board"}
	for method: String in builders:
		if not _save(call(method) as Node3D, MODULES + builders[method] + ".tscn"):
			quit(1)
			return
	if not _save(_courtyard(), "res://scenes/world/school_courtyard.tscn"):
		quit(1)
		return
	print("COURTYARD_BUILD_COMPLETE")
	quit()

func _paint(hex: String) -> StandardMaterial3D:
	if not paints.has(hex):
		var material := StandardMaterial3D.new()
		material.resource_name = "Pastel_" + hex
		material.albedo_color = Color(hex)
		material.roughness = 0.9
		material.metallic_specular = 0.18
		paints[hex] = material
	return paints[hex]

func _mesh(parent: Node3D, label: String, at: Vector3, geometry: Mesh, hex: String) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = label if not parent.has_node(NodePath(label)) else "%s_%02d" % [label, parent.get_child_count()]
	instance.position = at
	instance.mesh = geometry
	instance.material_override = _paint(hex)
	parent.add_child(instance)
	return instance

func _box(parent: Node3D, label: String, at: Vector3, size: Vector3, hex: String, solid: bool = false) -> void:
	if not boxes.has(size):
		var geometry := BoxMesh.new()
		geometry.size = size
		boxes[size] = geometry
	_mesh(parent, label, at, boxes[size], hex)
	if solid:
		var body := StaticBody3D.new()
		body.name = label + "Collision"
		body.position = at
		parent.add_child(body)
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		body.add_child(collision)

func _cylinder(parent: Node3D, label: String, from: Vector3, to: Vector3, radius: float, hex: String) -> void:
	var geometry := CylinderMesh.new()
	geometry.top_radius = radius * 0.72
	geometry.bottom_radius = radius
	geometry.height = from.distance_to(to)
	geometry.radial_segments = 10
	geometry.rings = 1
	var instance := _mesh(parent, label, (from + to) * 0.5, geometry, hex)
	instance.quaternion = Quaternion(Vector3.UP, (to - from).normalized())

func _cloud(parent: Node3D, at: Vector3, size: Vector3, hex: String) -> void:
	var geometry := SphereMesh.new()
	geometry.radial_segments = 12
	geometry.rings = 5
	geometry.radius = 0.5
	geometry.height = 1.0
	var instance := _mesh(parent, "Foliage", at, geometry, hex)
	instance.scale = size
	if not foliage_paints.has(hex):
		var material := ShaderMaterial.new()
		material.shader = preload("res://assets/shaders/foliage_breeze.gdshader")
		material.set_shader_parameter("base_color", Color(hex))
		material.set_shader_parameter("breeze_strength", 0.018)
		material.set_shader_parameter("breeze_speed", 0.8)
		foliage_paints[hex] = material
	instance.material_override = foliage_paints[hex]
	instance.extra_cull_margin = 0.15

func _batch(parent: Node3D, label: String, positions: Array[Vector3], size: Vector3, hex: String) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	var geometry := BoxMesh.new()
	geometry.size = size
	multi.mesh = geometry
	multi.instance_count = positions.size()
	for index in range(positions.size()):
		multi.set_instance_transform(index, Transform3D(Basis.IDENTITY, positions[index]))
	var instance := MultiMeshInstance3D.new()
	instance.name = label
	instance.multimesh = multi
	instance.material_override = _paint(hex)
	parent.add_child(instance)

func _text(parent: Node3D, label: String, at: Vector3, text: String, pixel_size: float) -> Label3D:
	var sign := Label3D.new()
	sign.name = label
	sign.position = at
	sign.text = text
	sign.font_size = 56
	sign.pixel_size = pixel_size
	sign.outline_size = 3
	sign.modulate = Color("fff5e2")
	parent.add_child(sign)
	return sign

func _instance(parent: Node3D, module: String, at: Vector3, yaw: float = 0.0) -> Node3D:
	var node := (load(MODULES + module + ".tscn") as PackedScene).instantiate() as Node3D
	node.position = at
	node.rotation.y = yaw
	if parent.has_node(NodePath(str(node.name))):
		node.name = "%s_%02d" % [node.name, parent.get_child_count()]
	parent.add_child(node)
	return node

func _facade() -> Node3D:
	var bay := Node3D.new()
	bay.name = "FacadeBay"
	_box(bay, "Wall", Vector3(0, 4.5, 0), Vector3(3.6, 9, 0.35), "f1e6d7")
	_box(bay, "BrickSkirt", Vector3(0, 0.55, 0.2), Vector3(3.6, 1.1, 0.18), "d8ad9c")
	var glass: Array[Vector3] = []
	var horizontal: Array[Vector3] = []
	var vertical: Array[Vector3] = []
	for floor_index in range(3):
		var y: float = 1.9 + floor_index * 2.75
		glass.append(Vector3(0, y, 0.22))
		for offset in [-0.86, 0.0, 0.86]:
			vertical.append(Vector3(offset, y, 0.30))
		for offset in [-0.75, 0.75]:
			horizontal.append(Vector3(0, y + offset, 0.30))
		_box(bay, "WindowLedge", Vector3(0, y - 0.82, 0.35), Vector3(2.9, 0.12, 0.45), "e5cfb6")
	_batch(bay, "WindowGlass", glass, Vector3(2.65, 1.5, 0.1), "91bdcc")
	_batch(bay, "WindowFramesH", horizontal, Vector3(2.8, 0.075, 0.12), "fdf4e7")
	_batch(bay, "WindowFramesV", vertical, Vector3(0.07, 1.6, 0.12), "fdf4e7")
	for floor_index in range(3):
		_box(bay, "StoryBand", Vector3(0, 0.1 + floor_index * 2.75, 0.25), Vector3(3.6, 0.13, 0.2), "c6d2cf")
	return bay

func _school() -> Node3D:
	var school := Node3D.new()
	school.name = "SchoolBuilding"
	_box(school, "MainShell", Vector3(0, 4.5, 0), Vector3(28.8, 9, 6), "eee0d0", true)
	for index in range(8):
		_instance(school, "facade_bay", Vector3(-12.6 + index * 3.6, 0, 3.05))
	_box(school, "RoofLip", Vector3(0, 9.1, 0), Vector3(29.5, 0.38, 6.8), "819ba5")
	_box(school, "RoofParapet", Vector3(0, 9.45, -2.8), Vector3(28.6, 0.5, 0.25), "c3d0cc")
	_box(school, "EntrancePanel", Vector3(0, 2.2, 3.5), Vector3(5.8, 4.4, 0.35), "e6c8b8")
	_box(school, "EntryGlass", Vector3(0, 1.5, 3.72), Vector3(3.5, 2.8, 0.12), "7cabbc")
	for x in [-1.75, 0.0, 1.75]:
		_box(school, "DoorFrame", Vector3(x, 1.5, 3.82), Vector3(0.1, 2.9, 0.1), "fcf2df")
	_box(school, "Canopy", Vector3(0, 3.2, 4.1), Vector3(6.5, 0.22, 2.4), "7d989f")
	for x in [-2.65, 2.65]:
		_box(school, "EntryColumn", Vector3(x, 1.55, 4.65), Vector3(0.22, 3.1, 0.22), "f1e6d7", true)
	_box(school, "EntranceStep", Vector3(0, 0.08, 4.2), Vector3(6, 0.16, 2.4), "e0cbb5", true)
	_box(school, "SchoolPlaque", Vector3(0, 4.05, 3.77), Vector3(5.5, 0.65, 0.1), "718b96")
	_text(school, "SchoolName", Vector3(0, 4.05, 3.85), "HANEUL ACADEMY", 0.005)
	_box(school, "ClockTower", Vector3(0, 10.1, 0.6), Vector3(3.7, 2.2, 2.7), "e5c9b6")
	_box(school, "ClockRoof", Vector3(0, 11.3, 0.6), Vector3(4.2, 0.28, 3.1), "819ba5")
	var clock := CylinderMesh.new()
	clock.top_radius = 0.67
	clock.bottom_radius = 0.67
	clock.height = 0.08
	clock.radial_segments = 32
	var dial := _mesh(school, "ClockFace", Vector3(0, 10.15, 2.0), clock, "fff3da")
	dial.rotation.x = PI * 0.5
	_box(school, "ClockHandHour", Vector3(-0.12, 10.26, 2.07), Vector3(0.3, 0.055, 0.025), "627881")
	_box(school, "ClockHandMinute", Vector3(0, 10.39, 2.07), Vector3(0.055, 0.48, 0.025), "627881")
	return school

func _tree() -> Node3D:
	var tree := Node3D.new()
	tree.name = "CherryTree"
	_cylinder(tree, "Trunk", Vector3.ZERO, Vector3(0.12, 2.9, 0), 0.22, "987565")
	for tip: Vector3 in [Vector3(-1, 3.2, 0.2), Vector3(0.9, 3.6, -0.2), Vector3(0.3, 3.25, 1)]:
		_cylinder(tree, "Branch", Vector3(0, 1.9, 0), tip, 0.105, "987565")
	var clusters: Array[Vector3] = [Vector3(-1.0, 3.3, 0.1), Vector3(0.85, 3.7, -0.25), Vector3(0.3, 3.45, 0.9), Vector3(-0.4, 4.15, -0.35), Vector3(0.1, 3.7, -1.0), Vector3(1.2, 3.0, 0.4)]
	var colors: Array[String] = ["f0b8cc", "f6cedd", "f8d7e2"]
	for index in range(clusters.size()):
		_cloud(tree, clusters[index], Vector3(2.3, 1.7, 2.1), colors[index % 3])
	var body := StaticBody3D.new()
	body.name = "TrunkCollision"
	tree.add_child(body)
	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.25
	shape.height = 2.7
	collision.shape = shape
	collision.position.y = 1.35
	body.add_child(collision)
	return tree

func _bench() -> Node3D:
	var bench := Node3D.new()
	bench.name = "Bench"
	for slat in range(4):
		_box(bench, "SeatSlat", Vector3(0, 0.48, -0.27 + slat * 0.17), Vector3(2.1, 0.10, 0.14), "b79074")
	for slat in range(3):
		_box(bench, "BackSlat", Vector3(0, 0.78 + slat * 0.16, -0.34), Vector3(2.1, 0.12, 0.08), "b79074")
	for x in [-0.82, 0.82]:
		_box(bench, "Leg", Vector3(x, 0.25, 0), Vector3(0.10, 0.5, 0.7), "728e93")
		_box(bench, "BackSupport", Vector3(x, 0.77, -0.35), Vector3(0.08, 0.8, 0.08), "728e93")
	var body := StaticBody3D.new()
	bench.add_child(body)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.2, 1.2, 0.8)
	collision.shape = shape
	collision.position.y = 0.6
	body.add_child(collision)
	return bench

func _planter() -> Node3D:
	var planter := Node3D.new()
	planter.name = "Planter"
	_box(planter, "Base", Vector3(0, 0.18, 0), Vector3(3.1, 0.36, 1.15), "d6b8a4", true)
	_box(planter, "Soil", Vector3(0, 0.38, 0), Vector3(2.95, 0.08, 1.0), "9aa78a")
	for index in range(5):
		_cloud(planter, Vector3(-1.2 + index * 0.6, 0.65, 0), Vector3(0.9, 0.65, 0.85), "9db98d")
	return planter

func _gate() -> Node3D:
	var gate := Node3D.new()
	gate.name = "EntranceGate"
	for x in [-3.8, 3.8]:
		_box(gate, "Pillar", Vector3(x, 1.8, 0), Vector3(0.65, 3.6, 0.7), "e2c2af", true)
		_box(gate, "PillarCap", Vector3(x, 3.65, 0), Vector3(0.9, 0.18, 0.95), "7c98a3")
	_box(gate, "EntranceSign", Vector3(0, 3.35, 0), Vector3(7.6, 0.7, 0.32), "7c98a3")
	_text(gate, "EntranceName", Vector3(0, 3.35, 0.18), "HANEUL ACADEMY", 0.006)
	return gate

func _bulletin() -> Node3D:
	var board := TownInteractable.new()
	board.name = "WelcomeNotice"
	board.entity_id = "town_notice"
	board.prompt = "Read bulletin board"
	board.message = "Welcome to Haneul Academy! Take a look around the courtyard, or say hello to the student nearby."
	_box(board, "BoardBack", Vector3.ZERO, Vector3(1.8, 1.4, 0.16), "789a94")
	for x in [-0.95, 0.95]:
		_box(board, "Frame", Vector3(x, -0.12, 0), Vector3(0.12, 1.9, 0.22), "ac866b")
	_box(board, "TopFrame", Vector3(0, 0.75, 0), Vector3(2.1, 0.14, 0.35), "ac866b")
	_box(board, "RainCover", Vector3(0, 0.9, 0), Vector3(2.25, 0.16, 0.65), "7c98a3")
	for index in range(3):
		_box(board, "Paper", Vector3(-0.53 + index * 0.53, -0.05, 0.10), Vector3(0.43, 0.58, 0.02), ["fff1d3", "efc8d2", "d8e4d2"][index])
	_text(board, "BoardTitle", Vector3(0, 0.43, 0.12), "CAMPUS NOTES", 0.0026)
	var body_shape := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2, 1.65, 0.35)
	body_shape.shape = shape
	board.add_child(body_shape)
	return board

func _courtyard() -> Node3D:
	var world := Node3D.new()
	world.name = "SchoolCourtyard"
	var lighting := Node3D.new()
	lighting.name = "Lighting"
	world.add_child(lighting)
	var sky_material := ShaderMaterial.new()
	sky_material.shader = preload("res://assets/shaders/morning_sky.gdshader")
	sky_material.set_shader_parameter("cloud_speed", 0.008)
	sky_material.set_shader_parameter("cloud_cover", 0.55)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.sky.sky_material = sky_material
	environment.sky.process_mode = Sky.PROCESS_MODE_REALTIME
	environment.sky.radiance_size = Sky.RADIANCE_SIZE_256
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("d8e5ef")
	environment.ambient_light_energy = 0.7
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 0.9
	environment.glow_enabled = true
	environment.glow_intensity = 0.08
	environment.glow_bloom = 0.015
	environment.glow_hdr_threshold = 1.4
	var world_environment := WorldEnvironment.new()
	world_environment.name = "MorningEnvironment"
	world_environment.environment = environment
	lighting.add_child(world_environment)
	var sun := DirectionalLight3D.new()
	sun.name = "MorningSun"
	sun.rotation_degrees = Vector3(-43, -28, 0)
	sun.light_color = Color("fff0da")
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.shadow_blur = 2.0
	sun.light_angular_distance = 0.55
	sun.directional_shadow_max_distance = 65
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	lighting.add_child(sun)
	var architecture := Node3D.new()
	architecture.name = "Architecture"
	world.add_child(architecture)
	_instance(architecture, "school_building", Vector3(0, 0, -15))
	_instance(architecture, "entrance_gate", Vector3(0, 0, 17.8))
	var grounds := Node3D.new()
	grounds.name = "Grounds"
	world.add_child(grounds)
	_box(grounds, "Ground", Vector3(0, -0.18, 0), Vector3(40, 0.36, 40), "bdd0a8", true)
	var tiles: Array[Vector3] = []
	var pale_tiles: Array[Vector3] = []
	for x in range(-18, 19):
		for z in range(-18, 19):
			if abs(x) <= 2 or (z >= -3 and z <= 4) or (abs(x) <= 4 and z >= 4 and z <= 13):
				var at := Vector3(x, 0.018, z)
				if (x + z) % 5 == 0:
					pale_tiles.append(at)
				else:
					tiles.append(at)
	_batch(grounds, "WarmPaving", tiles, Vector3(0.975, 0.035, 0.975), "e4d4bb")
	_batch(grounds, "PalePaving", pale_tiles, Vector3(0.975, 0.035, 0.975), "ecdfca")
	var landscape := Node3D.new()
	landscape.name = "Landscape"
	world.add_child(landscape)
	for side in [-1, 1]:
		for z in [-7.0, 2.0, 11.0]:
			var tree := _instance(landscape, "cherry_tree", Vector3(side * 11.5, 0, z))
			tree.rotation.y = float(z) * 0.18
		for z in [-6.0, 7.0, 14.0]:
			_instance(landscape, "planter", Vector3(side * 7.0, 0, z), PI * 0.5)
	var props := Node3D.new()
	props.name = "Props"
	world.add_child(props)
	for side in [-1, 1]:
		for z in [-2.0, 8.0]:
			_instance(props, "bench", Vector3(side * 6.1, 0, z), side * PI * 0.5)
	var boundary := Node3D.new()
	boundary.name = "Boundary"
	world.add_child(boundary)
	for side in [-1, 1]:
		_box(boundary, "SideWall", Vector3(side * 20, 0.5, 0), Vector3(0.4, 1, 40), "d9c6b1", true)
		_box(boundary, "FrontFence", Vector3(side * 12, 0.5, 20), Vector3(16, 1, 0.4), "d9c6b1", true)
	_box(boundary, "BackWall", Vector3(0, 0.5, -20), Vector3(40, 1, 0.4), "d9c6b1", true)
	_box(boundary, "GateEndStop", Vector3(0, 0.1, 20.1), Vector3(8, 0.2, 0.25), "c9bba8", true)
	# Stable interaction roots preserve existing host validation and save IDs.
	var npc := preload("res://scenes/npcs/classmate.tscn").instantiate() as Node3D
	npc.position = Vector3(-1.3, 0, -1.5)
	world.add_child(npc)
	var board := _instance(world, "bulletin_board", Vector3(2, 1, -2))
	board.name = "WelcomeNotice"
	return world

func _save(scene: Node3D, path: String) -> bool:
	_own_children(scene, scene)
	var packed := PackedScene.new()
	var error := packed.pack(scene)
	if error == OK:
		error = ResourceSaver.save(packed, path)
	scene.free()
	if error != OK:
		push_error("Failed to save " + path)
	return error == OK

func _own_children(node: Node, scene: Node) -> void:
	for child: Node in node.get_children():
		if child.owner == null:
			child.owner = scene
		_own_children(child, scene)
