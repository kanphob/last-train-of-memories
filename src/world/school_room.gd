class_name SchoolRoom
extends Node3D
## Authored collision in GLB-local meters. Art is loaded only for the local room.
const CONTENT := "res://assets/world/addon_library/local/"
const ROOMS := {
	&"school_entrance": ["โถงทางเข้า", Rect2(-7.23, -9.42, 13.78, 15.86), 0.045, 3.05],
	&"school_hallway": ["ทางเดินโรงเรียน", Rect2(-2.86, -26.86, 3.94, 36.79), 0.04, 2.75],
	&"classroom": ["ห้องเรียน", Rect2(-5.5, -7.92, 9.73, 15.87), 0.03, 4.95],
	&"school_gym": ["โรงยิม", Rect2(-12.85, -11.24, 31.99, 22.48), 0.04, 9.5],
	&"cafeteria": ["โรงอาหาร", Rect2(-16.32, -7.38, 24.39, 16.71), 0.03, 3.03],
	&"lecture_hall": ["ห้องบรรยาย", Rect2(-4.41, -4.73, 8.26, 14.45), 0.05, 6.96],
}
const LECTURE_REAR_FLOOR := 1.04
const THAI_FONT := preload("res://assets/fonts/NotoSansThai.ttf")

var room_id: StringName
var collision: StaticBody3D
var fallback: Node3D
var art: Node3D
var fill: Node3D

func configure(id: StringName, offset: Vector3) -> void:
	room_id = id
	name = id
	position = offset
	var data: Array = ROOMS[id]
	var bounds: Rect2 = data[1]
	var floor_y: float = data[2]
	var top_y: float = data[3]
	collision = StaticBody3D.new()
	collision.name = "WalkableShell"
	add_child(collision)
	fallback = Node3D.new()
	fallback.name = "Blockout"
	add_child(fallback)
	fallback.hide()
	_build_shell(bounds, floor_y, top_y)
	_build_obstacles()
	fill = Node3D.new()
	fill.name = "InteriorLight"
	add_child(fill)
	fill.hide()
	match room_id:
		&"school_hallway":
			for z: float in [-23.0, -16.0, -9.0, -2.0, 5.0]:
				_add_fill(Vector3(-0.9, 2.45, z), 8.0, 0.7)
		&"school_gym":
			for x: float in [-8.0, 3.0, 14.0]:
				_add_fill(Vector3(x, 6.0, 0), 22.0, 0.9)
		&"cafeteria":
			for x: float in [-12.0, -4.0, 3.0]:
				_add_fill(Vector3(x, 2.8, 1), 12.0, 0.65)
		_:
			_add_fill(Vector3(bounds.get_center().x, minf(3.8, top_y - 0.25), bounds.get_center().y), 16.0, 1.0)

static func local_pack_available() -> bool:
	if OS.has_feature("web"):
		return false
	for id: StringName in ROOMS:
		if not FileAccess.file_exists(CONTENT + String(id) + ".glb"):
			return false
	return true

func set_local_view(active: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	fill.visible = active
	if not active:
		if art != null:
			remove_child(art)
			art.queue_free()
			art = null
		fallback.hide()
		return
	var path := CONTENT + String(room_id) + ".glb"
	if FileAccess.file_exists(path):
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if document.append_from_file(path, state) == OK:
			art = document.generate_scene(state) as Node3D
			if art != null:
				art.name = "LocalArt"
				add_child(art)
	fallback.visible = art == null

func _build_shell(bounds: Rect2, floor_y: float, top_y: float) -> void:
	var start := bounds.position
	var end := bounds.end
	var middle := bounds.get_center()
	var wall_height := top_y - floor_y
	var wall_y := floor_y + wall_height * 0.5
	var wall := Color("d5dfe5")
	var floor_color := Color("a8bac5")
	_add_box(Vector3(start.x - 0.12, wall_y, middle.y), Vector3(0.24, wall_height, bounds.size.y), wall)
	_add_box(Vector3(end.x + 0.12, wall_y, middle.y), Vector3(0.24, wall_height, bounds.size.y), wall)
	_add_box(Vector3(middle.x, wall_y, start.y - 0.12), Vector3(bounds.size.x + 0.48, wall_height, 0.24), wall)
	_add_box(Vector3(middle.x, wall_y, end.y + 0.12), Vector3(bounds.size.x + 0.48, wall_height, 0.24), wall)
	_add_box(Vector3(middle.x, top_y + 0.12, middle.y), Vector3(bounds.size.x, 0.24, bounds.size.y), Color("e6e4e4"))
	if room_id == &"lecture_hall":
		# Walkable side aisles follow a gameplay ramp through the tiered seating.
		_add_box(Vector3(middle.x, floor_y - 0.13, -1.40), Vector3(bounds.size.x, 0.26, 6.66), floor_color)
		var slope := atan2(LECTURE_REAR_FLOOR - floor_y, 5.06)
		_add_box(Vector3(middle.x, (floor_y + LECTURE_REAR_FLOOR) * 0.5 - 0.10, 4.46), Vector3(bounds.size.x, 0.2, 5.16), floor_color, -slope)
		_add_box(Vector3(middle.x, LECTURE_REAR_FLOOR - 0.13, 8.36), Vector3(bounds.size.x, 0.26, 2.74), floor_color)
	else:
		_add_box(Vector3(middle.x, floor_y - 0.13, middle.y), Vector3(bounds.size.x, 0.26, bounds.size.y), floor_color)

func _build_obstacles() -> void:
	match room_id:
		&"school_entrance":
			for z: float in [-8.79, -1.51, 5.77]:
				_add_box(Vector3(-0.65, 0.99, z), Vector3(6.1, 1.9, 1.25), Color("876772"))
			_add_box(Vector3(-1.06, 0.25, 2.05), Vector3(5.46, 0.43, 0.76), Color("b1a18e"))
			_add_box(Vector3(-1.06, 0.25, -5.07), Vector3(5.46, 0.43, 0.76), Color("b1a18e"))
		&"school_hallway":
			for z: float in [-24.99, -19.15, -9.23, -5.36, 0.68]:
				_add_box(Vector3(-2.65, 0.46, z), Vector3(0.43, 0.84, 3.32), Color("917983"))
			_add_box(Vector3(-1.48, 0.94, 9.57), Vector3(1.53, 1.8, 0.43), Color("917983"))
		&"cafeteria":
			_add_box(Vector3(2.1, 0.52, 6.16), Vector3(11.44, 0.96, 1.02), Color("84959d"))
			_add_box(Vector3(5.80, 1.53, 2.63), Vector3(4.56, 3.0, 0.17), Color("d5dfe5"))
			_add_box(Vector3(3.42, 1.53, -2.33), Vector3(0.18, 3.0, 9.85), Color("d5dfe5"))
		&"lecture_hall":
			for row: int in range(4):
				var z := 2.65 + row * 1.29
				_add_box(Vector3(-0.28, 0.61 + row * 0.24, z), Vector3(5.92, 0.9, 0.75), Color("ad9077"))

func _add_box(at: Vector3, size: Vector3, color: Color, pitch: float = 0.0) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.position = at
	collider.rotation.x = pitch
	collider.shape = shape
	collision.add_child(collider)
	var mesh := paint_box(fallback, at, size, color)
	mesh.rotation.x = pitch

func _add_fill(at: Vector3, reach: float, energy: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.omni_range = reach
	light.omni_attenuation = 1.1
	light.light_color = Color("fff1df")
	light.light_energy = energy
	fill.add_child(light)

static func paint_box(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var geometry := BoxMesh.new()
	geometry.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	var mesh := MeshInstance3D.new()
	mesh.position = at
	mesh.mesh = geometry
	mesh.material_override = material
	parent.add_child(mesh)
	return mesh
