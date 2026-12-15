extends SceneTree
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if ok:
		print("TEST_PASS " + label)
	else:
		failures += 1
		printerr("TEST_FAIL " + label)

func _step(player: TownPlayer, direction: Vector2, running: bool, jump: bool, crouch: bool, frames: int) -> void:
	for index in range(frames):
		player.set_input(direction, running, jump and index == 0, crouch)
		await physics_frame

func _crouch_key(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_C
	event.physical_keycode = KEY_C
	event.pressed = pressed
	Input.parse_input_event(event)

func _run() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var session: TownSession = main.session
	_check(session.host_game(24680) == OK, "action_host")
	await create_timer(0.2).timeout
	var player := session.local_player()
	# The dummy headless display cannot capture the mouse; test C in a render run.
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_crouch_key(true)
		await physics_frame
		await physics_frame
		_crouch_key(false)
		await create_timer(0.15).timeout
		_check(player.stance.crouched and player.motion_state == "crouch_idle", "c_toggles_crouch_idle")
		_check(is_equal_approx((player.get_node("Collision").shape as CapsuleShape3D).height, CharacterStance.CROUCH_HEIGHT), "crouch_capsule_shortens")
		_check(player.camera_rig.position.y < 1.3, "crouch_camera_smoothly_lowers")
		_crouch_key(true)
		await physics_frame
		await physics_frame
		_crouch_key(false)
		await create_timer(0.1).timeout
		_check(not player.stance.crouched, "c_toggles_stand")
	session.set_physics_process(false)
	player.position = Vector3(0, 0.02, 5)
	await _step(player, Vector2.RIGHT, true, false, true, 8)
	_check(player.motion_state == "crouch_walk" and is_equal_approx(player.velocity.x, TownPlayer.CROUCH_SPEED), "crouch_sneak_speed_ignores_sprint")
	await _step(player, Vector2.ZERO, false, true, true, 8)
	_check(player.is_on_floor() and player.motion_state == "crouch_idle", "crouch_blocks_jump")
	# Full-height query must prevent standing inside a low roof.
	var roof := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2, 0.2, 2)
	shape.shape = box
	roof.add_child(shape)
	session.world.add_child(roof)
	roof.position = Vector3(player.position.x, 1.68, player.position.z)
	await physics_frame
	await _step(player, Vector2.ZERO, false, false, false, 6)
	_check(player.stance.crouched and not player.stance.can_stand(), "low_ceiling_blocks_standing")
	# No other player's shared PackedScene capsule can be changed by crouching.
	session._spawn_player(99, Vector3(4, 0, 5))
	var other := session.players[99]
	_check(not other.stance.crouched and is_equal_approx((other.get_node("Collision").shape as CapsuleShape3D).height, CharacterStance.STANDING_HEIGHT), "stance_shape_is_per_player")
	roof.queue_free()
	await physics_frame
	await _step(player, Vector2.ZERO, false, false, false, 6)
	_check(not player.stance.crouched, "stand_when_headroom_clears")
	await _step(player, Vector2.ZERO, false, true, false, 8)
	_check(player.motion_state == "jump" and player.presentation.animator.current_animation == "authored/JumpIdle", "standing_jump_clip")
	await _step(player, Vector2.RIGHT, true, false, false, 6)
	_check(player.motion_state == "jump", "jump_variant_locked_in_air")
	await _step(player, Vector2.ZERO, false, false, false, 45)
	_check(player.is_on_floor() and player.motion_state == "idle", "standing_jump_lands")
	await _step(player, Vector2.RIGHT, true, true, false, 8)
	_check(player.motion_state == "jump_run" and player.presentation.animator.current_animation == "authored/JumpRun", "running_jump_clip")
	await _step(player, Vector2.ZERO, false, false, false, 6)
	_check(player.motion_state == "jump_run", "running_jump_variant_locked_in_air")
	await _step(player, Vector2.ZERO, false, false, false, 45)
	_check(player.is_on_floor() and player.motion_state == "idle", "running_jump_lands")
	session._despawn_player(99)
	session.leave_game()
	main.free()
	print("ACTION_TESTS_COMPLETE failures=%d" % failures)
	quit(0 if failures == 0 else 1)
