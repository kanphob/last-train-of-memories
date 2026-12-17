class_name TouchPlayControls
extends Control
## Local input only. Each finger keeps its role until it is released or canceled.
signal touch_enabled
signal look_dragged(relative: Vector2)
signal zoom_dragged(amount: float)
signal menu_requested
signal edit_requested

const FONT := preload("res://assets/fonts/NotoSansThai.ttf")
const LABELS := {&"run": "วิ่ง", &"crouch": "หมอบ", &"jump": "กระโดด", &"interact": "คุย", &"menu": "เมนู", &"edit": "จัดฉาก"}
const BASE := Color("1b3346b8")
const ACTIVE := Color("36766eea")
const EDGE := Color("d2e5e3ae")
const TEXT := Color("fff8e7")

var enabled := false
var playing := false
var showing_editor_button := false
var interact_available := false
var crouched := false
var hud_region := Rect2()
var stick := Vector2.ZERO
var stick_finger := -1
var stick_origin := Vector2.ZERO
var view_fingers: Dictionary[int, Vector2] = {}
var button_fingers: Dictionary[int, StringName] = {}
var taps: Dictionary[StringName, bool] = {}
var button_centers: Dictionary[StringName, Vector2] = {}
var home_stick_center := Vector2.ZERO
var unit := 1.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_layout)
	_layout()
	hide()

func enable_touch() -> void:
	if enabled:
		return
	enabled = true
	touch_enabled.emit()

func set_active(active: bool, with_editor: bool) -> void:
	var next := active and enabled
	if next != playing:
		playing = next
		visible = playing
		_reset_fingers()
	if showing_editor_button != with_editor:
		showing_editor_button = with_editor
		_layout()

func set_feedback(can_interact: bool, is_crouched: bool) -> void:
	if can_interact != interact_available or is_crouched != crouched:
		interact_available = can_interact
		crouched = is_crouched
		queue_redraw()

func consume_tap(action: StringName) -> bool:
	return taps.erase(action)

func is_held(action: StringName) -> bool:
	return button_fingers.values().has(action)

func _layout() -> void:
	unit = clampf(minf(size.x, size.y) / 420.0, 0.88, 1.27)
	home_stick_center = Vector2(80.0, size.y / unit - 82.0) * unit
	var bottom_right := size - Vector2(55, 52) * unit
	button_centers = {
		&"jump": bottom_right,
		&"run": bottom_right + Vector2(-76, 0) * unit,
		&"interact": bottom_right + Vector2(0, -77) * unit,
		&"crouch": bottom_right + Vector2(-76, -77) * unit,
		&"menu": Vector2(size.x - 49.0 * unit, 42.0 * unit),
	}
	if showing_editor_button:
		button_centers[&"edit"] = Vector2(size.x - 135.0 * unit, 42.0 * unit)
	_reset_fingers()

func _reset_fingers() -> void:
	stick_finger = -1
	stick = Vector2.ZERO
	view_fingers.clear()
	button_fingers.clear()
	taps.clear()
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_reset_fingers()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION:
			enable_touch()
		if playing and _touch(event):
			get_viewport().set_input_as_handled()
	elif playing and event is InputEventScreenDrag and _drag(event):
		get_viewport().set_input_as_handled()
	elif playing and event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		# Godot still emulates mouse clicks for the menus, VN and normal HUD.
		if not hud_region.has_point(event.position):
			get_viewport().set_input_as_handled()

func _touch(event: InputEventScreenTouch) -> bool:
	if not event.pressed or event.canceled:
		if event.index == stick_finger:
			stick_finger = -1
			stick = Vector2.ZERO
			queue_redraw()
			return true
		if button_fingers.has(event.index):
			var action := button_fingers[event.index]
			button_fingers.erase(event.index)
			queue_redraw()
			if not event.canceled and _button_at(event.position) == action:
				if action == &"menu":
					menu_requested.emit()
				elif action == &"edit":
					edit_requested.emit()
			return true
		return view_fingers.erase(event.index)
	if hud_region.has_point(event.position):
		return false
	var action := _button_at(event.position)
	if not action.is_empty():
		button_fingers[event.index] = action
		if action in [&"jump", &"crouch", &"interact"]:
			taps[action] = true
		queue_redraw()
		return true
	if stick_finger == -1 and event.position.x < size.x * 0.45 and event.position.y > size.y * 0.55:
		stick_finger = event.index
		stick_origin = event.position.clamp(Vector2(54, 54) * unit, size - Vector2(54, 54) * unit)
		queue_redraw()
		return true
	if event.position.x >= size.x * 0.42 and view_fingers.size() < 2:
		view_fingers[event.index] = event.position
		return true
	return false

func _drag(event: InputEventScreenDrag) -> bool:
	if event.index == stick_finger:
		var displacement := (event.position - stick_origin) / (45.0 * unit)
		var reach := clampf((displacement.length() - 0.12) / 0.88, 0.0, 1.0)
		stick = displacement.normalized() * reach
		queue_redraw()
		return true
	if not view_fingers.has(event.index):
		return button_fingers.has(event.index)
	var old_position := view_fingers[event.index]
	if view_fingers.size() == 1:
		look_dragged.emit((event.position - old_position) / unit)
	else:
		var other_id: int = view_fingers.keys()[0] if view_fingers.keys()[0] != event.index else view_fingers.keys()[1]
		var other := view_fingers[other_id]
		var amount := old_position.distance_to(other) - event.position.distance_to(other)
		zoom_dragged.emit(amount * 0.022 / unit)
	view_fingers[event.index] = event.position
	return true

func _button_at(point: Vector2) -> StringName:
	for action: StringName in button_centers:
		var center := button_centers[action]
		if _is_toolbar(action):
			if Rect2(center - Vector2(40, 27) * unit, Vector2(80, 54) * unit).has_point(point):
				return action
		elif center.distance_to(point) <= 36.0 * unit:
			return action
	return &""

func _is_toolbar(action: StringName) -> bool:
	return action == &"menu" or action == &"edit"

func _draw() -> void:
	if not playing:
		return
	var center := home_stick_center if stick_finger < 0 else stick_origin
	draw_circle(center, 50.0 * unit, BASE, true, -1.0, true)
	draw_arc(center, 50.0 * unit, 0.0, TAU, 56, EDGE, 1.4 * unit, true)
	draw_circle(center + stick * 31.0 * unit, 20.0 * unit, ACTIVE, true, -1.0, true)
	for action: StringName in button_centers:
		var at := button_centers[action]
		var lit := is_held(action) or (action == &"interact" and interact_available) or (action == &"crouch" and crouched)
		var fill := ACTIVE if lit else BASE
		if _is_toolbar(action):
			var frame := Rect2(at - Vector2(36, 23) * unit, Vector2(72, 46) * unit)
			var style := StyleBoxFlat.new()
			style.bg_color = fill
			style.set_corner_radius_all(roundi(11 * unit))
			draw_style_box(style, frame)
		else:
			draw_circle(at, 32.0 * unit, fill, true, -1.0, true)
			draw_arc(at, 32.0 * unit, 0.0, TAU, 48, EDGE, 1.25 * unit, true)
		var label: String = LABELS[action]
		var font_size := roundi((15.0 if action == &"jump" else 17.0) * unit)
		var label_size := FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var baseline := (FONT.get_ascent(font_size) - FONT.get_descent(font_size)) * 0.5
		draw_string(FONT, at + Vector2(-label_size.x * 0.5, baseline), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, TEXT)
