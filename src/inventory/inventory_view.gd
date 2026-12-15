class_name InventoryView
extends Control
signal closed
var service: InventoryService
var list: VBoxContainer
var empty: Label
var previous_mouse: Input.MouseMode = Input.MOUSE_MODE_CAPTURED

func setup(source: InventoryService) -> void:
	service = source
	service.changed.connect(refresh)
	refresh()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 110
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.07, 0.12, 0.65)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.2
	panel.anchor_right = 0.8
	panel.anchor_top = 0.18
	panel.anchor_bottom = 0.82
	var style := StyleBoxFlat.new()
	style.bg_color = Color("fcf1df")
	style.set_corner_radius_all(16)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 20
	style.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	var title := Label.new()
	title.text = "กระเป๋า  /  INVENTORY"
	title.add_theme_color_override("font_color", Color("8a495a"))
	title.add_theme_font_size_override("font_size", 24)
	column.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var button := Button.new()
	button.text = "กลับเข้าเกม  [I / Esc]"
	button.pressed.connect(close)
	column.add_child(button)
	hide()

func refresh() -> void:
	if list == null or service == null:
		return
	for child: Node in list.get_children():
		list.remove_child(child)
		child.queue_free()
	if service.local_items.is_empty():
		var label := Label.new()
		label.text = "ยังไม่มีไอเทม"
		label.add_theme_color_override("font_color", Color("57433a"))
		list.add_child(label)
	for id: StringName in service.local_items:
		var item: ItemDefinition = service.CATALOG[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		list.add_child(row)
		var icon := TextureRect.new()
		icon.texture = item.icon
		icon.custom_minimum_size = Vector2(132, 132)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(icon)
		var text := Label.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.text = "%s  × %d\n%s\n\n%s" % [item.display_name, service.local_items[id], "ไอเทมเนื้อเรื่อง • เก็บไว้คืนเจ้าของ", item.description]
		text.add_theme_color_override("font_color", Color("473b3d"))
		row.add_child(text)

func open() -> void:
	previous_mouse = Input.mouse_mode
	refresh()
	show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close() -> void:
	if not visible:
		return
	hide()
	Input.mouse_mode = previous_mouse
	closed.emit()

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_I, KEY_ESCAPE]:
		close()
		get_viewport().set_input_as_handled()
