extends Node
var session: TownSession
var menu: PanelContainer
var hud: VBoxContainer
var debug_label: Label
var prompt_label: Label
var message_label: Label
var status_label: Label
var address: LineEdit
var port: SpinBox
var dialogue: DialogueView
var opening_cutscene: OpeningCutscene
var inventory_view: InventoryView
var hud_panel: PanelContainer
var crosshair: Label
var play_opening_on_enter: bool = false

func _ready() -> void:
	_setup_input()
	session = TownSession.new()
	session.name = "Session"
	add_child(session)
	_build_ui()
	session.status_changed.connect(func(text: String) -> void: status_label.text = text)
	session.entered_world.connect(func() -> void: menu.hide(); hud.show())
	session.left_world.connect(func() -> void: menu.show(); hud.hide(); message_label.text = "")
	session.notice_received.connect(func(text: String) -> void: message_label.text = text)
	session.dialogue_requested.connect(_open_dialogue)
	session.left_world.connect(func() -> void: dialogue.dismiss_immediately())
	session.entered_world.connect(func() -> void:
		if play_opening_on_enter:
			play_opening_on_enter = false
			session.opening.call_deferred("request_start")
	)
	session.left_world.connect(func() -> void:
		play_opening_on_enter = false
		inventory_view.close()
	)
	session.opening.rejected.connect(func(text: String) -> void: message_label.text = text)
	if "--test-role" in OS.get_cmdline_user_args():
		var probe := Node.new()
		probe.set_script(load("res://tests/network_probe.gd"))
		add_child(probe)
	if "--story-test-role" in OS.get_cmdline_user_args():
		var probe := Node.new()
		probe.name = "StoryNetworkProbe"
		probe.set_script(load("res://tests/story_network_probe.gd"))
		add_child(probe)
	if "--action-test-role" in OS.get_cmdline_user_args():
		var probe := Node.new()
		probe.name = "ActionNetworkProbe"
		probe.set_script(load("res://tests/action_network_probe.gd"))
		add_child(probe)

func _setup_input() -> void:
	var bindings: Dictionary = {"move_left": KEY_A, "move_right": KEY_D, "move_forward": KEY_W, "move_back": KEY_S, "run": KEY_SHIFT, "jump": KEY_SPACE, "interact": KEY_E, "crouch": KEY_C, "inventory": KEY_I}
	for action: String in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var event := InputEventKey.new()
		event.physical_keycode = bindings[action]
		InputMap.action_add_event(action, event)

func _build_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(root)
	var backdrop := ColorRect.new()
	backdrop.color = Color("172d3a")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(backdrop)
	menu = PanelContainer.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	menu.offset_left = -250
	menu.offset_right = 250
	menu.offset_top = -330
	menu.offset_bottom = 330
	root.add_child(menu)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	menu.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)
	var title := Label.new()
	title.text = "LAST TRAIN\nOF MEMORIES"
	title.add_theme_font_size_override("font_size", 28)
	column.add_child(title)
	var subtitle := Label.new()
	var web_build := OS.has_feature("web")
	subtitle.text = "School town • Browser solo demo\nWASD · Mouse · E to interact" if web_build else "School town • Character & dialogue courtyard\n1–10 players • Direct IP / ENet"
	column.add_child(subtitle)
	address = LineEdit.new()
	address.text = "127.0.0.1"
	address.placeholder_text = "Host IP address"
	column.add_child(address)
	address.visible = not web_build
	port = SpinBox.new()
	port.min_value = 1024
	port.max_value = 65535
	port.value = TownSession.DEFAULT_PORT
	port.prefix = "UDP port "
	column.add_child(port)
	port.visible = not web_build
	_button(column, "เริ่มเรื่อง — Scene 03 / New Story", func() -> void:
		play_opening_on_enter = true
		if session.host_game(int(port.value)) != OK:
			play_opening_on_enter = false
	)
	_button(column, "Play Solo — Courtyard" if web_build else "Play Solo / Host Game — Courtyard", func() -> void: session.host_game(int(port.value)))
	if web_build:
		_button(column, "Portrait Preview — ตัวละครใหม่", func() -> void:
			if session.start_solo() == OK:
				dialogue.begin(preload("res://assets/dialogue/custom_student_preview.tres"))
		)
	var join_button := _button(column, "Join Game", func() -> void:
		play_opening_on_enter = true
		if session.join_game(address.text, int(port.value)) != OK:
			play_opening_on_enter = false
	)
	join_button.visible = not web_build
	var cancel_button := _button(column, "Cancel Connection", func() -> void: session.leave_game("Offline"))
	cancel_button.visible = not web_build
	if not web_build:
		_button(column, "Quit", func() -> void: get_tree().quit())
	status_label = Label.new()
	status_label.text = "Offline"
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(status_label)
	hud_panel = PanelContainer.new()
	hud_panel.position = Vector2(16, 16)
	var hud_style := StyleBoxFlat.new()
	hud_style.bg_color = Color(0.06, 0.11, 0.14, 0.85)
	hud_style.content_margin_left = 14
	hud_style.content_margin_right = 14
	hud_style.content_margin_top = 12
	hud_style.content_margin_bottom = 12
	hud_style.set_corner_radius_all(6)
	hud_panel.add_theme_stylebox_override("panel", hud_style)
	root.add_child(hud_panel)
	hud = VBoxContainer.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_panel.add_child(hud)
	debug_label = Label.new()
	hud.add_child(debug_label)
	var controls := Label.new()
	controls.text = "WASD Move · Shift Run · Space Jump · C Crouch · Mouse Look\nWheel Zoom · E Interact · I Inventory · Esc Release mouse"
	hud.add_child(controls)
	prompt_label = Label.new()
	hud.add_child(prompt_label)
	message_label = Label.new()
	message_label.custom_minimum_size.x = 500
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.add_child(message_label)
	_button(hud, "Scene 03 — เล่นฉากเปิด", func() -> void: session.opening.request_start())
	_button(hud, "กระเป๋า / Inventory [I]", _toggle_inventory)
	_button(hud, "Leave Session", func() -> void: session.leave_game())
	crosshair = Label.new()
	crosshair.text = "+"
	crosshair.add_theme_color_override("font_shadow_color", Color.BLACK)
	crosshair.add_theme_constant_override("shadow_offset_x", 1)
	crosshair.add_theme_constant_override("shadow_offset_y", 1)
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)
	hud.hide()
	hud_panel.hide()
	session.entered_world.connect(func() -> void: hud_panel.show())
	session.left_world.connect(func() -> void: hud_panel.hide())
	session.entered_world.connect(func() -> void: backdrop.hide(); crosshair.show())
	session.left_world.connect(func() -> void: backdrop.show(); crosshair.hide())
	crosshair.hide()
	dialogue = DialogueView.new()
	root.add_child(dialogue)
	dialogue.performance_changed.connect(session.set_dialogue_speaker)
	dialogue.opened.connect(func() -> void:
		session.block_local_controls(true)
		var player := session.local_player()
		if player != null and (opening_cutscene == null or not opening_cutscene.active):
			player.camera_rig.set_nameplates_visible(false)
		hud_panel.hide()
		crosshair.hide()
	)
	dialogue.closed.connect(func() -> void:
		if opening_cutscene != null and opening_cutscene.active:
			return
		session.block_local_controls(false)
		if session.ready_for_input:
			var player := session.local_player()
			if player != null:
				player.camera_rig.set_nameplates_visible(true)
			hud_panel.show()
			crosshair.show()
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	)
	inventory_view = InventoryView.new()
	inventory_view.theme = dialogue.theme
	root.add_child(inventory_view)
	inventory_view.setup(session.inventory)
	inventory_view.closed.connect(func() -> void:
		if session.ready_for_input and not dialogue.active and not opening_cutscene.active:
			session.block_local_controls(false)
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	)
	opening_cutscene = OpeningCutscene.new()
	add_child(opening_cutscene)
	opening_cutscene.setup(session, dialogue)
	menu.theme = dialogue.theme
	opening_cutscene.started.connect(func() -> void:
		inventory_view.close()
		session.block_local_controls(true)
		hud_panel.hide()
		crosshair.hide()
	)
	opening_cutscene.finished.connect(func() -> void:
		session.block_local_controls(false)
		if session.ready_for_input:
			var player := session.local_player()
			if player != null:
				player.camera_rig.set_nameplates_visible(true)
			hud_panel.show()
			crosshair.show()
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	)

func _toggle_inventory() -> void:
	if not session.ready_for_input or dialogue.active or opening_cutscene.active:
		return
	if inventory_view.visible:
		inventory_view.close()
	else:
		session.block_local_controls(true)
		inventory_view.open()

func _open_dialogue(id: StringName) -> void:
	if session.ready_for_input and id == &"classmate_greeting":
		dialogue.begin(preload("res://assets/dialogue/classmate_greeting.tres"))

func _button(parent: Node, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 36
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_I:
		_toggle_inventory()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(_delta: float) -> void:
	if not session.ready_for_input:
		return
	var player := session.local_player()
	var role: String = "HOST" if multiplayer.is_server() else "CLIENT"
	debug_label.text = "%s · %s · Peer %d · Players %d/%d · %d FPS\nSnapshots %d · %s" % [role, session.status, multiplayer.get_unique_id(), session.players.size(), TownSession.MAX_PLAYERS, Engine.get_frames_per_second(), session.last_snapshot if not multiplayer.is_server() else session.snapshot_sequence, player.motion_state if player != null else "loading"]
	prompt_label.text = ""
	if player != null and player.interaction != null and player.interaction.candidate != null:
		prompt_label.text = "[E] " + player.interaction.candidate.prompt
