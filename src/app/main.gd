extends Node
var session: TownSession
var menu: GameMenu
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
var controls: Label
var leave_button: Button
var debug_story_button: Button
var debug_inventory_button: Button
var menu_backdrop: ColorRect
var character_lab: Node3D
var asset_library: AddonAssetLibrary
var dialogue_camera: DialogueCamera
var sandbox: SchoolSandbox
var touch_controls: TouchPlayControls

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
		if session.school != null:
			message_label.text = "เดินเข้าประตูโรงเรียนเพื่อไปยังห้องต่าง ๆ"
		if play_opening_on_enter:
			play_opening_on_enter = false
			session.opening.call_deferred("request_start")
	)
	session.left_world.connect(func() -> void:
		play_opening_on_enter = false
		inventory_view.close()
		sandbox = null
	)
	session.opening.rejected.connect(func(text: String) -> void: message_label.text = text)
	if "--sandbox" in OS.get_cmdline_user_args() and not OS.has_feature("web"):
		_launch_sandbox.call_deferred()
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
	menu_backdrop = backdrop
	menu = GameMenu.new()
	root.add_child(menu)
	address = menu.address
	port = menu.port
	status_label = menu.status_label
	menu.play_requested.connect(_launch_game)
	menu.join_requested.connect(func(wants_debug: bool) -> void:
		if session.active: return
		session.debug_mode = wants_debug
		play_opening_on_enter = false
		session.join_game(address.text, int(port.value))
	)
	menu.vn_test_requested.connect(_launch_vn_test)
	menu.review_requested.connect(_launch_lab)
	menu.assets_requested.connect(_launch_assets)
	menu.sandbox_requested.connect(_launch_sandbox)
	menu.cancel_requested.connect(func() -> void: session.leave_game("Offline"))
	menu.quit_requested.connect(func() -> void: get_tree().quit())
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
	controls = Label.new()
	controls.text = "WASD Move · Shift Run · Space Jump · C Crouch · Mouse Look\nWheel Zoom · E Interact · I Inventory · Esc Release mouse"
	hud.add_child(controls)
	prompt_label = Label.new()
	hud.add_child(prompt_label)
	message_label = Label.new()
	message_label.custom_minimum_size.x = 500
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.add_child(message_label)
	debug_story_button = _button(hud, "DEBUG • Scene 03 — เล่นฉากเปิด", func() -> void: session.opening.request_start())
	debug_inventory_button = _button(hud, "กระเป๋าทดลอง / Inventory [I]", _toggle_inventory)
	leave_button = _button(hud, "Leave Session", func() -> void: session.leave_game())
	crosshair = Label.new()
	crosshair.text = "+"
	crosshair.add_theme_color_override("font_shadow_color", Color.BLACK)
	crosshair.add_theme_constant_override("shadow_offset_x", 1)
	crosshair.add_theme_constant_override("shadow_offset_y", 1)
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)
	_sync_mode_ui()
	session.entered_world.connect(_sync_mode_ui)
	hud.hide()
	hud_panel.hide()
	session.entered_world.connect(func() -> void: hud_panel.show())
	session.left_world.connect(func() -> void: hud_panel.hide())
	session.entered_world.connect(func() -> void: backdrop.hide(); crosshair.show())
	session.left_world.connect(func() -> void: backdrop.show(); crosshair.hide())
	crosshair.hide()
	dialogue = DialogueView.new()
	root.add_child(dialogue)
	dialogue_camera = DialogueCamera.new()
	add_child(dialogue_camera)
	dialogue.shot_requested.connect(dialogue_camera.focus)
	dialogue.facial_cue.connect(func(role: int, expression: String) -> void:
		if not session.ready_for_input or (opening_cutscene != null and opening_cutscene.active): return
		session.local_player().presentation.face.expression = expression if role == DialogueEntry.Speaker.PLAYER else "neutral"
		var npc := session.world.get_node("Classmate/Visual") as CharacterPresentation
		npc.face.expression = expression if role == DialogueEntry.Speaker.NPC else "neutral"
	)
	dialogue.closed.connect(dialogue_camera.end)
	session.left_world.connect(dialogue_camera.end)
	dialogue.performance_changed.connect(session.set_dialogue_speaker)
	dialogue.opened.connect(func() -> void:
		session.block_local_controls(true)
		var player := session.local_player()
		if player != null and (opening_cutscene == null or not opening_cutscene.active):
			player.camera_rig.set_nameplates_visible(false)
			dialogue_camera.begin(player.presentation, session.world.get_node("Classmate/Visual") as CharacterPresentation, dialogue.framing_role)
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
			_restore_game_pointer()
	)
	inventory_view = InventoryView.new()
	inventory_view.theme = dialogue.theme
	root.add_child(inventory_view)
	inventory_view.setup(session.inventory)
	inventory_view.closed.connect(func() -> void:
		if session.ready_for_input and not dialogue.active and not opening_cutscene.active:
			session.block_local_controls(false)
			_restore_game_pointer()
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
			_restore_game_pointer()
	)
	if OS.has_feature("web") or "--touch-controls" in OS.get_cmdline_user_args():
		_install_touch_controls(root)

func _install_touch_controls(root: Control) -> void:
	touch_controls = TouchPlayControls.new()
	touch_controls.z_index = 15
	session.touch_controls = touch_controls
	root.add_child(touch_controls)
	touch_controls.touch_enabled.connect(_enable_touch_layout)
	touch_controls.look_dragged.connect(func(relative: Vector2) -> void:
		var player := session.local_player()
		if player != null:
			player.camera_rig.rotate_view(relative, 0.005)
	)
	touch_controls.zoom_dragged.connect(func(amount: float) -> void:
		var player := session.local_player()
		if player != null:
			player.camera_rig.zoom_view(amount)
	)
	touch_controls.menu_requested.connect(func() -> void: session.leave_game("Offline"))
	touch_controls.edit_requested.connect(func() -> void:
		if is_instance_valid(sandbox):
			sandbox.toggle_editing()
	)
	if DisplayServer.is_touchscreen_available() or "--touch-controls" in OS.get_cmdline_user_args():
		touch_controls.enable_touch()

func _enable_touch_layout() -> void:
	get_window().content_scale_size = Vector2i(560, 420)
	menu.set_touch_layout()
	dialogue.enable_touch_layout()
	message_label.custom_minimum_size.x = 220
	leave_button.hide()
	controls.hide()
	debug_label.hide()
	for button: Button in [debug_story_button, debug_inventory_button]:
		button.custom_minimum_size.y = 52
	if is_instance_valid(sandbox):
		sandbox.enable_touch_layout()
	var player := session.local_player()
	if player != null:
		player.camera_rig.touch_look = true
		_restore_game_pointer()

func _restore_game_pointer() -> void:
	var player := session.local_player()
	if player != null:
		player.camera_rig.restore_pointer()

func _launch_game(debug_mode: bool, opening: bool) -> void:
	if session.active:
		return
	session.debug_mode = debug_mode
	play_opening_on_enter = opening
	var result := session.start_solo() if debug_mode and opening else session.host_game(int(port.value))
	if result != OK:
		play_opening_on_enter = false

func _launch_sandbox() -> void:
	if session.active:
		return
	session.debug_mode = false
	play_opening_on_enter = false
	if session.start_solo() != OK:
		return
	var classmate := session.world.get_node("Classmate")
	session.world.remove_child(classmate)
	classmate.queue_free()
	sandbox = SchoolSandbox.new()
	sandbox.name = "SchoolSandbox"
	session.world.add_child(sandbox)
	sandbox.configure(session)
	sandbox.exit_requested.connect(func() -> void: session.leave_game("Offline"))
	hud_panel.hide()
	crosshair.hide()
	menu.modes.current_tab = 1

func _launch_vn_test() -> void:
	if session.active:
		return
	session.debug_mode = true
	play_opening_on_enter = false
	if session.start_solo() != OK:
		return
	opening_cutscene.finished.connect(_leave_vn_test, CONNECT_ONE_SHOT)
	opening_cutscene.preview_dialogue()

func _leave_vn_test() -> void:
	if session.active:
		session.leave_game("Offline")

func _launch_lab() -> void:
	if session.active or is_instance_valid(character_lab):
		return
	character_lab = load("res://scenes/characters/character_lab.tscn").instantiate() as Node3D
	add_child(character_lab)
	menu.hide(); menu_backdrop.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var back := _button(character_lab.get_node("CanvasLayer"), "กลับเมนู / Back to menu", _close_lab)
	back.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	back.offset_left = -210; back.offset_top = 18; back.offset_right = -18; back.offset_bottom = 56

func _launch_assets() -> void:
	if session.active or is_instance_valid(asset_library):
		return
	asset_library = load("res://scenes/world/addon_asset_library.tscn").instantiate() as AddonAssetLibrary
	add_child(asset_library)
	menu.hide()
	menu_backdrop.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	asset_library.back_requested.connect(func() -> void:
		remove_child(asset_library)
		asset_library.queue_free()
		asset_library = null
		menu.show()
		menu_backdrop.show()
	)

func _close_lab() -> void:
	if not is_instance_valid(character_lab):
		return
	character_lab.dialogue.dismiss_immediately()
	remove_child(character_lab)
	character_lab.queue_free()
	character_lab = null
	menu.show(); menu_backdrop.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _sync_mode_ui() -> void:
	debug_label.visible = session.debug_mode and not session.uses_touch()
	debug_story_button.visible = session.debug_mode
	debug_inventory_button.visible = session.debug_mode
	controls.text = "WASD Move · Shift Run · Space Jump · C Crouch · Mouse Look\nWheel Zoom · E Interact · Esc Release mouse" + (" · I Inventory" if session.debug_mode else "")
	if session.ready_for_input:
		menu.modes.current_tab = 1 if session.debug_mode else 0

func _toggle_inventory() -> void:
	if not session.debug_mode or not session.ready_for_input or dialogue.active or opening_cutscene.active:
		return
	if inventory_view.visible:
		inventory_view.close()
	else:
		session.block_local_controls(true)
		inventory_view.open()

func _open_dialogue(id: StringName) -> void:
	if session.ready_for_input and id == &"classmate_greeting":
		dialogue.begin(preload("res://assets/dialogue/custom_student_preview.tres") if session.debug_mode else preload("res://assets/dialogue/classmate_greeting.tres"))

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
	if session.uses_touch():
		_update_touch_visibility()
	if not session.ready_for_input:
		return
	var player := session.local_player()
	var role: String = "HOST" if multiplayer.is_server() else "CLIENT"
	debug_label.text = "%s · %s · Peer %d · Players %d/%d · %d FPS\nSnapshots %d · %s" % [role, session.status, multiplayer.get_unique_id(), session.players.size(), TownSession.MAX_PLAYERS, Engine.get_frames_per_second(), session.last_snapshot if not multiplayer.is_server() else session.snapshot_sequence, player.motion_state if player != null else "loading"]
	prompt_label.text = ""
	if player != null and player.interaction != null and player.interaction.candidate != null:
		var prefix := "" if session.uses_touch() else "[E] "
		prompt_label.text = prefix + player.interaction.candidate.prompt

func _update_touch_visibility() -> void:
	var player := session.local_player()
	var has_sandbox := is_instance_valid(sandbox)
	var playing := session.ready_for_input and not session.local_controls_blocked and player != null
	touch_controls.set_active(playing, has_sandbox)
	if not playing:
		return
	var interact := player.interaction != null and player.interaction.candidate != null
	touch_controls.set_feedback(interact, session.local_crouch_requested)
	# Let the visible HUD keep its normal button input above the touch zones.
	hud_panel.visible = not has_sandbox and (interact or not message_label.text.is_empty() or session.debug_mode)
	touch_controls.hud_region = hud_panel.get_global_rect() if hud_panel.visible else Rect2()
