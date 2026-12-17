class_name SchoolSandbox
extends Node3D
## Offline blocking and pose review in the playable school maps.
signal exit_requested
const HOME := &"courtyard"
const STOPS := {
	HOME: [
		["ทางเดินฝั่งซ้าย", Vector3(-3.1, 0.0, 3.4)],
		["ลานหน้าอาคารฝั่งซ้าย", Vector3(-3.1, 0.0, -5.6)],
		["ลานหน้าอาคารฝั่งขวา", Vector3(3.1, 0.0, -5.6)],
		["ทางเดินฝั่งขวา", Vector3(3.1, 0.0, 3.4)],
	],
	&"school_entrance": [
		["ทางเข้าด้านหน้า", Vector3(4.60, 0.045, 3.5)],
		["ข้างตู้ล็อกเกอร์", Vector3(4.60, 0.045, 0.4)],
		["หน้าทางเชื่อม", Vector3(4.60, 0.045, -6.3)],
	],
	&"school_hallway": [
		["ต้นทางเดิน", Vector3(-1.05, 0.04, 5.4)],
		["ช่วงกลาง", Vector3(-1.05, 0.04, -6.0)],
		["ปลายทางเดิน", Vector3(-1.05, 0.04, -18.0)],
	],
	&"classroom": [
		["หน้าห้องฝั่งประตู", Vector3(1.6, 0.03, -6.4)],
		["หน้ากระดาน", Vector3(-1.0, 0.03, -6.4)],
		["หน้าห้องฝั่งหน้าต่าง", Vector3(-3.6, 0.03, -6.4)],
	],
	&"school_gym": [
		["มุมสนามหน้า", Vector3(-5.4, 0.04, 5.0)],
		["มุมสนามด้านเวที", Vector3(-5.4, 0.04, -4.6)],
		["มุมสนามด้านใน", Vector3(6.2, 0.04, -4.6)],
		["มุมสนามด้านประตู", Vector3(6.2, 0.04, 5.0)],
	],
	&"cafeteria": [
		["ทางเข้าข้างเคาน์เตอร์", Vector3(5.5, 0.03, 4.4)],
		["กลางทางเดิน", Vector3(1.7, 0.03, 4.4)],
		["ใกล้โต๊ะอาหาร", Vector3(-3.4, 0.03, 4.4)],
	],
	&"lecture_hall": [
		["ข้างประตูฝั่งซ้าย", Vector3(-2.1, 0.05, -0.8)],
		["หน้าที่นั่งกลาง", Vector3(0.0, 0.05, -0.8)],
		["หน้าที่นั่งฝั่งหน้าต่าง", Vector3(2.3, 0.05, -0.8)],
	],
}
const CAST: Array[CharacterDefinition] = [
	preload("res://assets/characters/custom_student/nanako.tres"),
	preload("res://assets/characters/imported_student_02/mengmeng.tres"),
	preload("res://assets/characters/male_student.tres"),
]
const CAST_NAMES: Array[String] = ["นานาโกะ", "เหมิงเหมิง", "นักเรียนชาย"]

var session: TownSession
var students: Array[SandboxStudent] = []
var editing := true
var actor_picker: OptionButton
var area_picker: OptionButton
var stop_picker: OptionButton
var pose_picker: OptionButton
var pose_at_stops: CheckButton
var status: Label
var panel: PanelContainer
var explore_hint: Label
var inspection_camera: Camera3D
var inspected: SandboxStudent
var panel_column: VBoxContainer
var touch_hint: Label
var freewalk_button: Button
var touch_layout := false

func configure(town: TownSession) -> void:
	session = town
	for index in range(CAST.size()):
		var student := SandboxStudent.new()
		student.name = "Student%d" % index
		add_child(student)
		student.configure(CAST_NAMES[index], CAST[index])
		students.append(student)
	_build_panel()
	if session.uses_touch():
		enable_touch_layout()
	inspection_camera = Camera3D.new()
	inspection_camera.fov = 51.0
	inspection_camera.far = 64.0
	add_child(inspection_camera)
	place_student(0, HOME, 0)
	follow_route(0, HOME, 0, "")
	place_student(1, HOME, 3)
	set_pose(1, _pose_id())
	place_student(2, HOME, 2)
	follow_route(2, HOME, 2, "")
	show_area(HOME)
	_set_editing(false)

func place_student(index: int, room: StringName, stop_index: int) -> void:
	students[index].place(room, _stops(room)[stop_index])

func follow_route(index: int, room: StringName, start: int, pose_id: String) -> void:
	place_student(index, room, start)
	var stops := _stops(room)
	students[index].patrol(stops, (start + 1) % stops.size(), pose_id)

func set_pose(index: int, id: String) -> bool:
	return students[index].pose(id)

func show_area(room: StringName) -> bool:
	var player := session.local_player()
	if player.passage != TownPlayer.Passage.NONE:
		return false
	_stop_inspection()
	var at: Vector3
	var yaw := 0.0
	if room == HOME:
		at = Vector3(0, 0.07, 8.4)
	else:
		for entrance: SchoolDoor in session.school.doors.values():
			if entrance.room_id == room:
				at = entrance.arrival()
				yaw = wrapf(entrance.rotation.y + PI, -PI, PI)
				entrance.swing_open(false, true)
				break
	player.arrive_in_room(room, at, yaw, session.snapshot_sequence)
	player.cancel_school_door()
	player.camera_rig.frame_room(yaw, room != HOME)
	if session.school != null:
		session.school.show_local_room(room)
	return true

func focus_student(index: int) -> bool:
	var student := students[index]
	if not editing or (session.local_player().room_id != student.room_id and not show_area(student.room_id)):
		return false
	inspected = student
	_update_inspection_camera()
	inspection_camera.make_current()
	return true

func _stop_inspection() -> void:
	if inspected != null:
		inspected = null
		session.local_player().camera_rig.camera.make_current()

func _update_inspection_camera() -> void:
	var target := inspected.global_position + Vector3.UP * 1.03
	var heading := Vector3.FORWARD.rotated(Vector3.UP, inspected.actor.rotation.y)
	var position_hint := target + heading * 2.7 + heading.cross(Vector3.UP) * 0.38 + Vector3.UP * 0.25
	var ray := PhysicsRayQueryParameters3D.create(target, position_hint, 1 | SchoolDoor.CAMERA_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		position_hint = hit["position"] + (target - position_hint).normalized() * 0.20
	inspection_camera.global_position = position_hint
	if position_hint.distance_squared_to(target) > 0.04:
		inspection_camera.look_at(target)

func _stops(room: StringName) -> PackedVector3Array:
	var points := PackedVector3Array()
	var origin := Vector3.ZERO if room == HOME else session.school.rooms[room].position
	for stop: Array in STOPS[room]:
		points.append(origin + (stop[1] as Vector3))
	return points

func _build_panel() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 8
	add_child(canvas)
	panel = PanelContainer.new()
	canvas.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -354
	panel.offset_right = -16
	panel.offset_top = 16
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("172c38f2")
	panel_style.set_corner_radius_all(9)
	panel_style.set_content_margin_all(14.0)
	panel.add_theme_stylebox_override("panel", panel_style)
	panel.theme = Theme.new()
	panel.theme.default_font = SchoolRoom.THAI_FONT
	panel.theme.default_font_size = 15
	var column := VBoxContainer.new()
	panel_column = column
	column.custom_minimum_size.x = 310
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	var title := _label(column, "NPC Sandbox")
	title.add_theme_font_size_override("font_size", 23)
	actor_picker = OptionButton.new()
	column.add_child(actor_picker)
	for label: String in CAST_NAMES:
		actor_picker.add_item(label)
	actor_picker.select(0)
	area_picker = OptionButton.new()
	column.add_child(area_picker)
	for room: StringName in STOPS:
		if room == HOME or session.school != null:
			area_picker.add_item(SchoolCampus.room_title(room))
			area_picker.set_item_metadata(area_picker.item_count - 1, room)
	area_picker.select(0)
	area_picker.item_selected.connect(func(_index: int) -> void: _refresh_stops())
	stop_picker = OptionButton.new()
	column.add_child(stop_picker)
	_refresh_stops()
	var placement := HBoxContainer.new()
	column.add_child(placement)
	_button(placement, "วางที่จุดนี้", func() -> void: place_student(actor_picker.selected, _area(), stop_picker.selected))
	_button(placement, "ไปดูพื้นที่", func() -> void: show_area(_area()))
	_button(placement, "ดู NPC", func() -> void: focus_student(actor_picker.selected))
	pose_picker = OptionButton.new()
	column.add_child(pose_picker)
	for id: String in VamPoseBank.entries():
		pose_picker.add_item("ท่า " + id)
		pose_picker.set_item_metadata(pose_picker.item_count - 1, id)
	if pose_picker.item_count > 0:
		pose_picker.select(0)
	pose_at_stops = CheckButton.new()
	pose_at_stops.text = "โพสเมื่อเดินถึงแต่ละจุด"
	column.add_child(pose_at_stops)
	var commands := HBoxContainer.new()
	column.add_child(commands)
	_button(commands, "เดินตามเส้นทาง", _patrol_selected)
	_button(commands, "หยุด", func() -> void: students[actor_picker.selected].stop())
	_button(commands, "โพสค้าง", func() -> void: set_pose(actor_picker.selected, _pose_id()))
	status = _label(column, "")
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	touch_hint = _label(column, "คลิกขวาที่พื้น • วาง NPC\nTab • สลับจัดฉาก / เดินสำรวจ")
	freewalk_button = _button(column, "เดินสำรวจ", toggle_editing)
	freewalk_button.hide()
	_button(column, "กลับเมนู", func() -> void: exit_requested.emit())
	explore_hint = Label.new()
	explore_hint.position = Vector2(16, 16)
	explore_hint.theme = panel.theme
	explore_hint.text = "WASD • เดินสำรวจ     Tab • กลับมาจัดฉาก"
	explore_hint.add_theme_color_override("font_shadow_color", Color.BLACK)
	explore_hint.add_theme_constant_override("shadow_offset_x", 2)
	explore_hint.add_theme_constant_override("shadow_offset_y", 2)
	canvas.add_child(explore_hint)

func _refresh_stops() -> void:
	stop_picker.clear()
	for stop: Array in STOPS[_area()]:
		stop_picker.add_item(stop[0])
	stop_picker.select(0)

func _area() -> StringName:
	return area_picker.get_item_metadata(area_picker.selected)

func _pose_id() -> String:
	return pose_picker.get_item_metadata(pose_picker.selected) if pose_picker.selected >= 0 else ""

func _patrol_selected() -> void:
	follow_route(actor_picker.selected, _area(), stop_picker.selected, _pose_id() if pose_at_stops.button_pressed else "")

func _label(parent: Node, title: String) -> Label:
	var label := Label.new()
	label.text = title
	parent.add_child(label)
	return label

func _button(parent: Node, title: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 35
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(button)
	button.pressed.connect(callback)
	return button

func enable_touch_layout() -> void:
	if touch_layout:
		return
	touch_layout = true
	_fit_touch_editor()
	get_viewport().size_changed.connect(_fit_touch_editor)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	panel_column.reparent(scroll, false)
	panel_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.theme.default_font_size = 17
	for widget: Node in panel_column.find_children("*", "BaseButton", true, false):
		(widget as Control).custom_minimum_size.y = 48.0
	touch_hint.text = "แตะพื้นเพื่อวาง NPC"
	freewalk_button.show()
	explore_hint.text = "ลากด้านขวาหมุนกล้อง • จีบสองนิ้วเพื่อซูม"

func _fit_touch_editor() -> void:
	panel.offset_bottom = minf(get_viewport().get_visible_rect().size.y - 12.0, 655.0)

func _set_editing(value: bool) -> void:
	editing = value
	panel.visible = editing
	explore_hint.visible = not editing
	if not editing:
		_stop_inspection()
	session.block_local_controls(editing)
	if editing:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		session.local_player().camera_rig.restore_pointer()

func toggle_editing() -> void:
	_set_editing(not editing)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_TAB:
		toggle_editing()
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if not editing or not event is InputEventMouseButton or not event.pressed:
		return
	var touch_pick: bool = touch_layout and event.button_index == MOUSE_BUTTON_LEFT and event.device == InputEvent.DEVICE_ID_EMULATION
	if (event.button_index == MOUSE_BUTTON_RIGHT or touch_pick) and place_on_floor(event.position):
		get_viewport().set_input_as_handled()

func place_on_floor(screen: Vector2) -> bool:
	var player := session.local_player()
	var camera := get_viewport().get_camera_3d()
	var from := camera.project_ray_origin(screen)
	var direction := camera.project_ray_normal(screen)
	var state := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(from, from + direction * 70.0, 1)
	var hit := state.intersect_ray(ray)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.72:
		return false
	var room := player.room_id
	var at: Vector3 = hit["position"]
	var floor_y: float = 0.0 if room == HOME else SchoolRoom.ROOMS[room][2]
	var ceiling := SchoolRoom.LECTURE_REAR_FLOOR + 0.075 if room == &"lecture_hall" else floor_y + 0.19
	if at.y > ceiling:
		return false
	var student := students[actor_picker.selected]
	var collision := student.get_child(0) as CollisionShape3D
	var clearance := PhysicsShapeQueryParameters3D.new()
	clearance.shape = collision.shape
	clearance.collision_mask = 1
	clearance.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * (collision.position.y + 0.075))
	if not state.intersect_shape(clearance, 1).is_empty():
		return false
	student.place(room, at)
	return true

func _process(_delta: float) -> void:
	if not is_instance_valid(session) or not session.ready_for_input:
		return
	var room := session.local_player().room_id
	for student: SandboxStudent in students:
		student.visible = student.room_id == room
	if is_instance_valid(inspected):
		_update_inspection_camera()
	var selected := students[actor_picker.selected]
	var activity := "ยืน"
	if selected.blocked:
		activity = "หยุดที่สิ่งกีดขวาง"
	elif not selected.active_pose.is_empty():
		activity = "โพสท่า " + selected.active_pose
	elif not selected.route.is_empty():
		activity = "เดินตามเส้นทาง"
	status.text = "%s • %s" % [SchoolCampus.room_title(selected.room_id), activity]
