extends SceneTree
var failures: int = 0
var checks: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	print(("TEST_PASS " if ok else "TEST_FAIL ") + label)
	if not ok: failures += 1

func _run() -> void:
	var main := load("res://scenes/main.tscn").instantiate() as Node
	root.add_child(main)
	var session: TownSession = main.session
	_check(session.start_solo() == OK, "offline_start")
	_check(session.multiplayer.multiplayer_peer is OfflineMultiplayerPeer, "no_udp_socket")
	_check(session.players.size() == 1 and session.multiplayer.is_server(), "same_authoritative_player")
	_check(session.start_solo() == ERR_ALREADY_IN_USE, "duplicate_start_rejected")
	await create_timer(0.5).timeout
	var player := session.local_player()
	var start := player.position
	session.set_physics_process(false) # Supply explicit fixture input instead of keyboard polling.
	for frame in range(10):
		session.submit_input(Vector2(1, 0), true, false)
		await physics_frame
	_check(player.position.distance_to(start) > 0.05, "offline_host_movement")
	session.set_physics_process(true)
	player.position = Vector3(-1.3, 0.06, 0.8)
	await create_timer(0.3).timeout
	session.request_interaction("npc:main_f_01")
	await create_timer(0.5).timeout
	_check(main.dialogue.active, "offline_npc_dialogue")
	main.dialogue.dismiss_immediately()
	_check(not session.local_controls_blocked, "offline_dialogue_unlock")
	session.opening.request_start()
	_check(session.opening.local_run_id > 0, "offline_story_authority")
	session.leave_game()
	await process_frame
	_check(not session.active and session.world == null and main.menu.visible, "offline_leave_returns_menu")
	_check(session.start_solo() == OK, "offline_restart")
	session.leave_game()
	main.free()
	print("SOLO_TESTS_COMPLETE checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
