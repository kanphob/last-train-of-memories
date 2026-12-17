class_name GameMenu
extends PanelContainer
## Launch selection only. A connected client's mode is always chosen by its host.
signal play_requested(debug_mode: bool, opening: bool)
signal join_requested(debug_mode: bool)
signal vn_test_requested
signal review_requested
signal assets_requested
signal sandbox_requested
signal cancel_requested
signal quit_requested
var modes: TabContainer
var address: LineEdit
var port: SpinBox
var status_label: Label
var main_help: Label
var buttons: Array[Button] = []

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
	main_help = _note(main, "ลานโรงเรียน • เดินสำรวจและพูดคุย\nWASD · Shift · Space · C · E")
	_button(main, "Play — Courtyard" if OS.has_feature("web") else "Play Solo / Host Game", func() -> void: play_requested.emit(false, false))
	var debug := _page("Debug")
	_button(debug, "1. Scene Start", func() -> void: play_requested.emit(true, true))
	_button(debug, "2. Sandbox (Freewalk)", func() -> void: sandbox_requested.emit())
	_button(debug, "3. VN Scene Test", func() -> void: vn_test_requested.emit())
	_button(debug, "4. Character Lab", func() -> void: review_requested.emit())
	var map_lab := _button(debug, "5. Map Lab", func() -> void: assets_requested.emit())
	if OS.has_feature("web"):
		map_lab.disabled = true
		map_lab.tooltip_text = "Map Lab ใช้ไฟล์ฉากในโปรเจกต์ Windows"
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
	var main_only: Array[Control] = [address, port, join, cancel]
	if not OS.has_feature("web"):
		main_only.append(_button(column, "Quit", func() -> void: quit_requested.emit()))
	status_label = Label.new()
	status_label.text = "Offline • Browser solo" if OS.has_feature("web") else "Offline • ENet 1–10 players"
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(status_label)
	var display_main_controls := func(tab: int) -> void:
		for control: Control in main_only:
			control.visible = tab == 0 and not OS.has_feature("web")
		status_label.visible = tab == 0
		var half_height := 335.0 if tab == 0 else 178.0
		offset_top = -half_height
		offset_bottom = half_height
	modes.tab_changed.connect(display_main_controls)
	display_main_controls.call(modes.current_tab)

func set_touch_layout() -> void:
	theme = theme.duplicate() as Theme
	theme.default_font_size = 20
	main_help.text = "จอยซ้ายเดิน • ลากด้านขวาหมุนกล้อง • จีบสองนิ้วเพื่อซูม"
	main_help.add_theme_font_size_override("font_size", 18)
	get_viewport().size_changed.connect(_fit_touch_layout)
	modes.tab_changed.connect(func(_tab: int) -> void: _fit_touch_layout())
	_fit_touch_layout()

func _fit_touch_layout() -> void:
	var viewport := get_viewport_rect().size
	var compact := viewport.y < 540.0
	var width := minf(550.0, viewport.x - 24.0)
	var height := minf(viewport.y - 22.0, 470.0 if modes.current_tab == 1 else 360.0)
	offset_left = -width * 0.5
	offset_right = width * 0.5
	offset_top = -height * 0.5
	offset_bottom = height * 0.5
	for button: Button in buttons:
		button.custom_minimum_size.y = 49.0 if compact else 62.0

func _page(label: String) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.name = label
	page.add_theme_constant_override("separation", 10)
	modes.add_child(page)
	return page

func _note(parent: Node, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 15)
	parent.add_child(label)
	return label

func _button(parent: Node, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text; button.custom_minimum_size.y = 38
	button.pressed.connect(callback)
	parent.add_child(button)
	buttons.append(button)
	return button
