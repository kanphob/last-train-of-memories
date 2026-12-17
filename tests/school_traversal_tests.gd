extends SceneTree
## Exercises the real player motor, portal Areas and optional native rendering.
var failures := 0
var checks := 0
var session: TownSession
var player: TownPlayer
var saw_opening_pose := false
var saw_swing := false
var walking_steps := 0
var grip_peak_error := 0.0
var grip_frames := 0
var nearest_depth := INF
var opening_capture := false
var walking_capture := false

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	print(("TEST_PASS " if ok else "TEST_FAIL ") + label)
	if not ok:
		failures += 1

func _walk(target: Vector3, door: SchoolDoor, frames: int = 360) -> bool:
	for index in range(frames):
		if player.room_id == door.destination.room_id:
			return true
		saw_swing = saw_swing or door.hinges[0].rotation.y > 0.42
		if player.opening_school_door and player.presentation.animator.current_animation == &"school_door/Push":
			saw_opening_pose = true
			if player.door_grip != null and player.door_grip.grip_weight > 0.995:
				grip_frames += 1
				grip_peak_error = maxf(grip_peak_error, player.door_grip.grip_error)
			if grip_frames >= 6 and not opening_capture and DisplayServer.get_name() != "headless":
				opening_capture = true
				await RenderingServer.frame_post_draw
				_check(root.get_texture().get_image().save_png("res://test-results/school_opening_door.png") == OK, "capture_player_opening_door")
		if player.passage == TownPlayer.Passage.CROSS and player.motion_state == "walk":
			walking_steps += 1
			nearest_depth = minf(nearest_depth, door.depth(player.global_position))
			if door.style == SchoolDoor.Style.SINGLE and nearest_depth < 0.28 and not walking_capture and DisplayServer.get_name() != "headless":
				walking_capture = true
				await RenderingServer.frame_post_draw
				_check(root.get_texture().get_image().save_png("res://test-results/school_crossing_door.png") == OK, "capture_player_stepping_through")
		var offset := Vector2(target.x - player.position.x, target.z - player.position.z)
		session.submit_input(offset.normalized(), false, false)
		await physics_frame
	print("Blocked route toward ", target, " in ", player.room_id, " at ", player.position)
	return false

func _waypoint(target: Vector3, frames: int = 400) -> bool:
	var room := player.room_id
	for index in range(frames):
		var offset := Vector2(target.x - player.position.x, target.z - player.position.z)
		if offset.length() < 0.13:
			session.submit_input(Vector2.ZERO, false, false)
			return player.room_id == room
		session.submit_input(offset.normalized(), false, false)
		await physics_frame
	print("Blocked waypoint ", target, " at ", player.position)
	return false

func _use(id: StringName) -> bool:
	var door: SchoolDoor = session.school.doors[id]
	saw_opening_pose = false
	saw_swing = false
	walking_steps = 0
	grip_frames = 0
	grip_peak_error = 0.0
	nearest_depth = INF
	var crossed := await _walk(door.global_position + door.approach() * 0.25, door)
	session.submit_input(Vector2.ZERO, false, false)
	_check(crossed, "walk_through_" + String(id))
	_check(saw_swing and walking_steps > 6 and nearest_depth <= 0.0, "physical_steps_before_room_switch_" + String(id))
	if door.style == SchoolDoor.Style.SINGLE and saw_opening_pose:
		print("GRIP ", id, " samples=", grip_frames, " peak_distance=", grip_peak_error)
		_check(grip_frames >= 5 and grip_peak_error < 0.024, "palm_contacts_single_door_knob_" + String(id))
	elif door.style == SchoolDoor.Style.DOUBLE:
		_check(not saw_opening_pose and door.hinges.size() == 2, "double_door_skips_character_action_" + String(id))
	if crossed:
		var arrival := player.position
		await create_timer(0.36).timeout
		_check(player.passage == TownPlayer.Passage.NONE and player.position.distance_to(arrival) > 0.25, "step_out_and_unlock_" + String(id))
	return crossed

func _inspect_room(id: StringName, wall_direction: Vector3) -> void:
	var room: SchoolRoom = session.school.rooms[id]
	await create_timer(0.27).timeout
	_check(player.room_id == id and player.is_on_floor(), String(id) + "_arrival_clears_portal_and_stands_on_floor")
	var hit := player.move_and_collide(wall_direction, true)
	_check(hit != null and hit.get_collider() == room.collision and absf(hit.get_normal().y) < 0.2, String(id) + "_body_hits_wall")
	if DisplayServer.get_name() != "headless":
		_check(room.art != null and room.art.find_children("*", "MeshInstance3D", true, false).size() > 10, String(id) + "_converted_art_visible")
		_check(player.camera_rig.arm.get_hit_length() > 1.0, String(id) + "_arrival_camera_has_space")
		await RenderingServer.frame_post_draw
		var path := "res://test-results/school_%s.png" % id
		_check(root.get_texture().get_image().save_png(path) == OK, String(id) + "_capture")

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	session = main.session
	_check(session.start_solo() == OK and session.school != null, "start_native_game_with_local_pack")
	if session.school == null:
		quit(1)
		return
	session.set_physics_process(false)
	player = session.local_player()
	_check(session.school.rooms.size() == 6 and session.school.doors.size() == 12, "six_rooms_twelve_thresholds")
	var clip := SchoolCampus.DOOR_MOTION.get_animation(&"Push")
	_check(clip.get_track_count() == 53 and clip.get_meta("source_file").ends_with("Opening Door Inwards.fbx"), "uses_supplied_retargeted_door_motion")
	_check(await _waypoint(Vector3(0, 0, -7.5)), "walk_from_spawn_to_school_steps")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://test-results/school_courtyard_door.png") == OK, "capture_courtyard_door")
		player.camera_rig.yaw = 0.28
		player.camera_rig.pitch = -0.12
		player.camera_rig.distance = 4.05
	if not await _use(&"courtyard_entrance"):
		_finish(main)
		return
	await _inspect_room(&"school_entrance", Vector3(0, 0, 10))
	session.opening.request_start()
	_check(not player.story_locked and session.opening.local_run_id == 0, "courtyard_story_stays_in_courtyard")
	player.camera_rig.yaw = 0.57
	player.camera_rig.pitch = -0.12
	player.camera_rig.distance = 2.6
	if not await _use(&"entrance_hallway"):
		_finish(main)
		return
	await _inspect_room(&"school_hallway", Vector3(-4, 0, 0))
	var routes := [
		[&"hallway_classroom", &"classroom_hallway", Vector3(0, 0, -6)],
		[&"hallway_gym", &"gym_hallway", Vector3(25, 0, 0)],
		[&"hallway_cafeteria", &"cafeteria_hallway", Vector3(5, 0, 0)],
		[&"hallway_lecture", &"lecture_hallway", Vector3(8, 0, 0)],
	]
	for route: Array in routes:
		var door: SchoolDoor = session.school.doors[route[0]]
		var through_hall := Vector3(door.global_position.x - 1.5, door.global_position.y, door.global_position.z)
		_check(await _waypoint(through_hall), "walk_hallway_to_" + String(door.destination.room_id))
		if not await _use(route[0]):
			_finish(main)
			return
		await _inspect_room(door.destination.room_id, route[2])
		if not await _use(route[1]):
			_finish(main)
			return
	var hallway_exit: SchoolDoor = session.school.doors[&"hallway_entrance"]
	_check(await _waypoint(hallway_exit.arrival()), "walk_back_along_hallway")
	if await _use(&"hallway_entrance"):
		var front_exit: SchoolDoor = session.school.doors[&"entrance_courtyard"]
		_check(await _waypoint(front_exit.arrival()), "walk_across_front_lobby")
		if await _use(&"entrance_courtyard"):
			await create_timer(0.3).timeout
			_check(player.is_on_floor() and session.school.local_room == SchoolCampus.COURTYARD, "return_to_courtyard_and_restore_presentation")
	_finish(main)

func _finish(main: Node) -> void:
	_check(saw_swing, "last_door_swing_observed")
	session.leave_game()
	main.queue_free()
	print("SCHOOL_TRAVERSAL_TESTS_COMPLETE checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
