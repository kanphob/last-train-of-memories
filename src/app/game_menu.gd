class_name GameMenu
extends PanelContainer
## Launch selection only. A connected client's mode is always chosen by its host.
signal play_requested(debug_mode: bool, opening: bool)
signal join_requested(debug_mode: bool)
signal portraits_requested
signal review_requested
signal cancel_requested
signal quit_requested
var modes: TabContainer
var address: LineEdit
var port: SpinBox
var status_label: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	offset_left = -280; offset_right = 280
	offset_top = -335; offset_bottom = 335
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	var title := Label.new()
	title.text = "LAST TRAIN OF MEMORIES"
	title.add_theme_font_size_override("font_size", 25)
	column.add_child(title)
	modes = TabContainer.new()
	modes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(modes)
	var main := _page("Main")
	_note(main, "ลานโรงเรียน • เดินสำรวจและพูดคุย\nWASD · Shift · Space · C · E")
	_button(main, "Play — Courtyard" if OS.has_feature("web") else "Play Solo / Host Game", func() -> void: play_requested.emit(false, false))
	var debug := _page("Debug")
	_note(debug, "ระหว่างพัฒนา — ตัวละครใหม่และเนื้อเรื่องทดลอง\nข้อมูลตรวจสอบจะแสดงเฉพาะโหมดนี้")
	_button(debug, "Scene 03 — เนื้อเรื่อง + นางเอกใหม่", func() -> void: play_requested.emit(true, true))
	_button(debug, "Debug Courtyard — ทดสอบคุยกับตัวละครใหม่", func() -> void: play_requested.emit(true, false))
	_button(debug, "Portrait Preview — 3 ท่าทาง", func() -> void: portraits_requested.emit())
	_button(debug, "Character Lab — สลับตัว / ทุกแอนิเมชัน", func() -> void: review_requested.emit())
	_note(debug, "ยังไม่มีระบบเล่น: Farming · School simulation · House building")
	address = LineEdit.new()
	address.text = "127.0.0.1"
	address.placeholder_text = "Host IP address"
	column.add_child(address)
	port = SpinBox.new()
	port.min_value = 1024; port.max_value = 65535
	port.value = TownSession.DEFAULT_PORT; port.prefix = "UDP port "
	column.add_child(port)
	var join := _button(column, "Join Game — ใช้โหมดของ Host", func() -> void: join_requested.emit(modes.current_tab == 1))
	var cancel := _button(column, "Cancel Connection", func() -> void: cancel_requested.emit())
	for control: Control in [address, port, join, cancel]:
		control.visible = not OS.has_feature("web")
	if not OS.has_feature("web"):
		_button(column, "Quit", func() -> void: quit_requested.emit())
	status_label = Label.new()
	status_label.text = "Offline • Browser solo" if OS.has_feature("web") else "Offline • ENet 1–10 players"
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(status_label)

func _page(label: String) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.name = label
	page.add_theme_constant_override("separation", 10)
	modes.add_child(page)
	return page

func _note(parent: Node, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 15)
	parent.add_child(label)

func _button(parent: Node, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text; button.custom_minimum_size.y = 38
	button.pressed.connect(callback)
	parent.add_child(button)
	return button
