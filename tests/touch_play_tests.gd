extends SceneTree
## Sends independent touch indices through the gameplay layout and real player motor.
var checks := 0
var failures := 0
var touch: TouchPlayControls

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	print(("TEST_PASS " if ok else "TEST_FAIL ") + label)
	if not ok:
		failures += 1

func _finger(id: int, at: Vector2, pressed: bool, canceled: bool = false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = at
	event.pressed = pressed
	event.canceled = canceled
	root.push_input(event, true)

func _drag(id: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = id
	event.position = at
	root.push_input(event, true)

func _tap(action: StringName, id: int = 4) -> void:
	var at := touch.button_centers[action]
	_finger(id, at, true)
	_finger(id, at, false)

func _tap_gui(control: Control) -> void:
	var at := root.get_stretch_transform() * control.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = at
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame

func _capture(id: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://test-results/touch_%s.png" % id) == OK, "capture_" + id)

func _run() -> void:
	root.size = Vector2i(920, 520)
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var session: TownSession = main.session
	if main.touch_controls == null:
		main._install_touch_controls(main.menu.get_parent())
	touch = main.touch_controls
	_finger(0, Vector2(18, 18), true)
	_finger(0, Vector2(18, 18), false)
	_check(session.uses_touch() and not touch.playing, "real_touch_enables_mobile_layout_from_menu")
	await process_frame
	_check(session.start_solo() == OK, "touch_can_enter_solo")
	await create_timer(0.3).timeout
	var player := session.local_player()
	_check(touch.playing and player.camera_rig.touch_look and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "touch_game_plays_without_pointer_lock")
	await _capture("landscape")
	var start := player.position
	var center := touch.home_stick_center
	_finger(0, center, true)
	_drag(0, center + Vector2(0, -57))
	await create_timer(0.18).timeout
	_check(player.position.z < start.z - 0.30 and touch.stick.y < -0.8, "virtual_stick_drives_the_player_motor")
	var view := Vector2(touch.size.x * 0.66, touch.size.y * 0.36)
	var yaw := player.camera_rig.yaw
	_finger(1, view, true)
	_drag(1, view + Vector2(45, 4))
	_check(absf(player.camera_rig.yaw - yaw) > 0.12 and touch.stick.y < -0.8, "separate_fingers_look_and_move")
	var other := view + Vector2(-75, -18)
	_finger(2, other, true)
	var distance := player.camera_rig.distance
	_drag(2, other + Vector2(-42, 0))
	_check(player.camera_rig.distance < distance - 0.3, "pinch_spread_zooms")
	_finger(1, view, false)
	_finger(2, other, false)
	var run_button := touch.button_centers[&"run"]
	_finger(3, run_button, true)
	await create_timer(0.10).timeout
	_check(touch.is_held(&"run") and player.input_running, "run_button_holds_while_moving")
	_finger(3, run_button, false)
	_finger(0, center, false, true)
	await create_timer(0.12).timeout
	_check(touch.stick.is_zero_approx() and player.input_direction.is_zero_approx() and not player.input_running, "cancel_and_release_stop_inputs")
	_tap(&"jump")
	await create_timer(0.13).timeout
	_check(player.position.y > 0.20 and player.motion_state == "jump", "jump_tap_uses_normal_physics")
	await create_timer(0.65).timeout
	_tap(&"crouch")
	await create_timer(0.20).timeout
	_check(player.stance.crouched and session.local_crouch_requested, "crouch_tap_toggles_stance")
	_tap(&"crouch")
	await create_timer(0.18).timeout
	_check(not player.stance.crouched, "second_crouch_tap_restores_standing")
	# Stand facing the original classmate using the existing interaction probe.
	var npc := session.world.get_node("Classmate") as Node3D
	player.position = npc.position + Vector3(0, 0.05, 2.25)
	player.camera_rig.frame_room(0, false)
	await create_timer(0.35).timeout
	_tap(&"interact")
	await create_timer(0.58).timeout
	_check(main.dialogue.active and main.dialogue.close_button.visible and not touch.playing, "tap_interact_opens_touch_dialogue_and_suspends_game_controls")
	await _tap_gui(main.dialogue.close_button)
	await create_timer(0.43).timeout
	_check(not main.dialogue.active and touch.playing and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "touch_dialogue_can_close_and_restore_play")
	_tap(&"menu")
	await process_frame
	_check(main.menu.visible and not session.active and not touch.playing, "touch_menu_button_returns_to_menu")
	root.size = Vector2i(390, 844)
	main.menu.modes.current_tab = 1
	await process_frame
	var sandbox_entry := main.menu.modes.get_node("Debug").get_child(1) as Button
	await _tap_gui(sandbox_entry)
	await create_timer(0.25).timeout
	_check(touch.playing and touch.button_centers.has(&"edit"), "touch_launches_portrait_sandbox_from_debug_menu")
	if not touch.button_centers.has(&"edit"):
		quit(1)
		return
	await _capture("portrait")
	_tap(&"edit")
	await process_frame
	_check(main.sandbox.editing and main.sandbox.freewalk_button.visible and not touch.playing, "touch_can_enter_sandbox_editor")
	await _capture("sandbox_editor")
	await _tap_gui(main.sandbox.freewalk_button)
	await create_timer(0.06).timeout
	_check(not main.sandbox.editing and touch.playing, "touch_can_resume_freewalk")
	_tap(&"menu")
	await process_frame
	main.queue_free()
	print("TOUCH_PLAY_TESTS_COMPLETE checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
