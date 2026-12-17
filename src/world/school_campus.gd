class_name SchoolCampus
extends Node3D
## Door graph and local room presentation for the existing courtyard session.
signal crossed(player: TownPlayer, door: SchoolDoor)
const COURTYARD := &"courtyard"
const ROOM_SPACING := 120.0
const INDOOR_VIEW_DISTANCE := 64.0
const EXIT_LABEL := "กลับลานโรงเรียน"
const DOOR_MOTION: AnimationLibrary = preload("res://assets/animations/school_door_action.res")

var rooms: Dictionary[StringName, SchoolRoom] = {}
var doors: Dictionary[StringName, SchoolDoor] = {}
var local_room: StringName = COURTYARD
var threshold_fade: SchoolThresholdFade

func configure(courtyard: Node3D) -> void:
	threshold_fade = SchoolThresholdFade.new()
	add_child(threshold_fade)
	var slot := 1
	for id: StringName in SchoolRoom.ROOMS:
		var room := SchoolRoom.new()
		room.configure(id, Vector3(ROOM_SPACING * slot, 0, 0))
		add_child(room)
		rooms[id] = room
		slot += 1
	var front := _door(&"courtyard_entrance", COURTYARD, Vector3(0, 0.16, -11.12), 0, 3.5, 2.48, 2.9, SchoolDoor.Style.DOUBLE)
	var entrance_exit := _door(&"entrance_courtyard", &"school_entrance", Vector3(5.92, 0.045, -0.38), -PI * 0.5, 1.75, 2.28, 1.75, SchoolDoor.Style.DOUBLE)
	_link(front, entrance_exit)
	_link(
		_door(&"entrance_hallway", &"school_entrance", Vector3(4.55, 0.045, -8.79), 0, 1.68),
		_door(&"hallway_entrance", &"school_hallway", Vector3(0, 0.04, 9.28), PI, 1.58, 2.28, 3.12)
	)
	_link(
		_hall_door(&"hallway_classroom", 4.6),
		_door(&"classroom_hallway", &"classroom", Vector3(3.61, 0.03, -5.29), -PI * 0.5, 1.78, 2.28, 2.25)
	)
	_link(
		_hall_door(&"hallway_gym", -2.0),
		_door(&"gym_hallway", &"school_gym", Vector3(0.57, 0.04, 10.58), PI, 2.3, 2.28, 1.75, SchoolDoor.Style.DOUBLE)
	)
	_link(
		_hall_door(&"hallway_cafeteria", -8.6),
		_door(&"cafeteria_hallway", &"cafeteria", Vector3(7.43, 0.03, 4.36), -PI * 0.5, 1.71)
	)
	_link(
		_hall_door(&"hallway_lecture", -15.2),
		_door(&"lecture_hallway", &"lecture_hall", Vector3(-3.77, 0.05, -0.47), PI * 0.5, 1.18)
	)
	_open_courtyard_entry(courtyard)
	for door: SchoolDoor in doors.values():
		door.install_leaves()
		_add_sign(door)

func show_local_room(id: StringName) -> void:
	if id == local_room:
		return
	if rooms.has(local_room):
		rooms[local_room].set_local_view(false)
	local_room = id
	if rooms.has(local_room):
		rooms[local_room].set_local_view(true)

static func room_title(id: StringName) -> String:
	return SchoolRoom.ROOMS[id][0] if SchoolRoom.ROOMS.has(id) else "ลานโรงเรียน"

func _hall_door(id: StringName, z: float) -> SchoolDoor:
	return _door(id, &"school_hallway", Vector3(0.43, 0.04, z), -PI * 0.5, 1.42)

func _door(id: StringName, room: StringName, at: Vector3, yaw: float, width: float, height: float = 2.28, clearance: float = 1.75, style: SchoolDoor.Style = SchoolDoor.Style.SINGLE) -> SchoolDoor:
	var door := SchoolDoor.new(room, at, yaw, width, height, clearance, style)
	door.name = id
	door.monitoring = multiplayer.is_server()
	door.approached.connect(func(body: TownPlayer) -> void: crossed.emit(body, door))
	if room == COURTYARD:
		add_child(door)
	else:
		rooms[room].add_child(door)
	doors[id] = door
	return door

func _link(a: SchoolDoor, b: SchoolDoor) -> void:
	a.destination = b
	b.destination = a

func _add_sign(door: SchoolDoor) -> void:
	var trim := Color("437579")
	var board := Color("314c5b")
	for side: float in [-1.0, 1.0]:
		SchoolRoom.paint_box(door, Vector3(side * (door.width * 0.5 + 0.045), door.height * 0.5, 0.0), Vector3(0.09, door.height, 0.11), trim)
	SchoolRoom.paint_box(door, Vector3(0, door.height + 0.015, 0), Vector3(door.width + 0.18, 0.11, 0.11), trim)
	SchoolRoom.paint_box(door, Vector3(0, 0.012, 0.12), Vector3(door.width, 0.024, 0.43), trim)
	var sign_y := door.height + 0.19
	SchoolRoom.paint_box(door, Vector3(0, sign_y, 0.095), Vector3(maxf(1.85, door.width + 0.15), 0.31, 0.065), board)
	var label := Label3D.new()
	label.position = Vector3(0, sign_y - 0.013, 0.133)
	label.text = EXIT_LABEL if door.destination.room_id == COURTYARD else room_title(door.destination.room_id)
	label.font = SchoolRoom.THAI_FONT
	label.font_size = 48
	label.pixel_size = 0.0034
	label.modulate = Color("fff3de")
	label.outline_size = 0
	door.add_child(label)

func _open_courtyard_entry(courtyard: Node3D) -> void:
	var building := courtyard.get_node("Architecture/SchoolBuilding") as Node3D
	for node_name: String in ["EntrancePanel", "EntryGlass", "DoorFrame_15"]:
		(building.get_node(node_name) as Node3D).hide()
	var plaster := Color("e6c8b8")
	for x: float in [-2.32, 2.32]:
		SchoolRoom.paint_box(building, Vector3(x, 1.48, 3.53), Vector3(1.16, 2.96, 0.36), plaster)
	SchoolRoom.paint_box(building, Vector3(0, 3.68, 3.53), Vector3(5.8, 1.45, 0.36), plaster)
	SchoolRoom.paint_box(building, Vector3(0, 1.42, 3.73), Vector3(3.51, 2.8, 0.06), Color("304454"))
	# Existing step is 0.16 m tall. The ramp lets the current motor walk up it.
	var ramp := StaticBody3D.new()
	ramp.name = "EntryRamp"
	ramp.position = Vector3(0, 0.060, -9.19)
	ramp.rotation.x = 0.174
	add_child(ramp)
	var box := BoxShape3D.new()
	box.size = Vector3(4.2, 0.035, 0.98)
	var collider := CollisionShape3D.new()
	collider.shape = box
	ramp.add_child(collider)
	SchoolRoom.paint_box(ramp, Vector3.ZERO, box.size, Color("d8c4ac"))
