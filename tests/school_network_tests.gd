extends SceneTree
## Three scoped MultiplayerAPIs using real loopback ENet sockets.
var failures := 0
var checks := 0
var saw_guest_door_pose := false

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	print(("TEST_PASS " if ok else "TEST_FAIL ") + label)
	if not ok:
		failures += 1

func _game(label: String) -> Node:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.name = label
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + label))
	root.add_child(main)
	return main

func _wait_ready(client: TownSession) -> bool:
	for frame in range(300):
		if client.ready_for_input:
			client.set_physics_process(false)
			return true
		await physics_frame
	return false

func _walk(client: TownSession, target: Vector3, destination: StringName) -> bool:
	var player := client.local_player()
	for frame in range(450):
		if player.room_id == destination:
			client.submit_input(Vector2.ZERO, false, false)
			return true
		saw_guest_door_pose = saw_guest_door_pose or (player.opening_school_door and player.presentation.animator.current_animation == &"school_door/Push")
		var offset := Vector2(target.x - player.position.x, target.z - player.position.z)
		client.submit_input(offset.normalized(), false, false)
		await physics_frame
	client.submit_input(Vector2.ZERO, false, false)
	print("ENet walk blocked at ", player.position, " in ", player.room_id)
	return false

func _use(client: TownSession, id: StringName) -> bool:
	var door: SchoolDoor = client.school.doors[id]
	return await _walk(client, door.global_position + door.approach() * 0.30, door.destination.room_id)

func _run() -> void:
	var host_game := _game("SchoolHost")
	var client_game := _game("SchoolGuest")
	var host: TownSession = host_game.session
	var client: TownSession = client_game.session
	var port := 24800 + OS.get_process_id() % 1000
	var hosting := host.host_game(port) == OK and host.school != null
	_check(hosting, "native_host_offers_school")
	if not hosting:
		_finish()
		return
	_check(client.join_game("127.0.0.1", port) == OK, "client_opens_real_loopback_peer")
	var guest_ready := await _wait_ready(client)
	_check(guest_ready and client.school != null, "client_receives_host_school_graph")
	if not guest_ready or client.school == null:
		_finish()
		return
	var client_id := client.local_player().peer_id
	_check(await _use(client, &"courtyard_entrance"), "guest_walks_through_exterior_on_host")
	_check(not saw_guest_door_pose, "double_door_skips_guest_grip_action")
	_check(host.players[client_id].room_id == &"school_entrance" and host.local_player().room_id == SchoolCampus.COURTYARD, "only_travelling_player_changes_room")
	_check(await _use(client, &"entrance_hallway"), "guest_walks_from_lobby_to_hall")
	_check(saw_guest_door_pose and not host.players[client_id].opening_school_door, "host_cues_guest_single_door_animation_then_unlocks")
	var late_game := _game("SchoolLateGuest")
	var late: TownSession = late_game.session
	_check(late.join_game("127.0.0.1", port) == OK, "late_guest_opens_loopback_peer")
	if not await _wait_ready(late):
		_check(false, "late_join_ready")
		_finish()
		return
	await create_timer(0.3).timeout
	_check(late.players.size() == 3 and late.players[client_id].room_id == &"school_hallway", "late_join_receives_current_remote_room")
	_check(late.local_player().room_id == SchoolCampus.COURTYARD and late.school.local_room == SchoolCampus.COURTYARD, "late_join_starts_outside")
	_check(await _use(client, &"hallway_entrance"), "guest_returns_through_same_threshold")
	_check(await _use(client, &"entrance_courtyard"), "guest_walks_back_to_courtyard")
	await create_timer(0.3).timeout
	var remote := late.players[client_id]
	var authoritative := host.players[client_id]
	_check(remote.room_id == SchoolCampus.COURTYARD and remote.position.distance_to(authoritative.position) < 0.3, "return_warp_and_movement_sync_to_observer")
	late.leave_game()
	client.leave_game()
	host.leave_game()
	_finish()

func _finish() -> void:
	print("SCHOOL_NETWORK_TESTS_COMPLETE checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
