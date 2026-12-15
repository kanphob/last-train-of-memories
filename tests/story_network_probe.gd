extends Node
## Opt-in three-process cinematic/reward authority test.
var session: TownSession
var role: String
var elapsed: float = 0.0
var ready_age: float = 0.0
var client_id: int = 0
var observer_id: int = 0
var started: bool = false
var chosen: bool = false
var reported: bool = false
var report_age: float = 0.0
var finished: bool = false
var result_received: bool = false
var phases: Dictionary[int, bool] = {}
var original: Vector3
var host_moved: bool = false
var checked_early_pickup: bool = false

func _ready() -> void:
	session = get_parent().session
	var args := OS.get_cmdline_user_args()
	role = args[args.find("--story-test-role") + 1]
	var port := int(args[args.find("--test-port") + 1])
	if role == "host": session.debug_mode = true
	_check((session.host_game(port) if role == "host" else session.join_game("127.0.0.1", port)) == OK, "start")
	# Inject host-local synthetic input after Session sampling, before player physics.
	session.process_physics_priority = -100
	process_physics_priority = -50
	if role == "host":
		original = session.local_player().position

func _physics_process(delta: float) -> void:
	if finished:
		return
	elapsed += delta
	if elapsed > 130:
		_check(false, "timeout")
		return
	if not session.ready_for_input:
		return
	ready_age += delta
	if role == "host":
		_host()
	elif role == "observer":
		if not reported and ready_age > 0.5:
			_check(not get_parent().opening_cutscene.active and not get_parent().dialogue.active, "late_join_has_no_other_players_cutscene")
			_check(session.inventory.local_items.is_empty(), "late_join_inventory_private")
			_observer_ready.rpc_id(1)
			reported = true
	else:
		_client(delta)

func _host() -> void:
	if client_id == 0:
		for id: int in session.players:
			if id != 1:
				client_id = id
	if elapsed > 2 and elapsed < 2.6:
		session.submit_input(Vector2.RIGHT, true, false)
	host_moved = host_moved or session.local_player().position.distance_to(original) > 1.5
	if session.opening.runs.has(client_id):
		phases[session.opening.runs[client_id].phase] = true
	if result_received and not session.players.has(client_id):
		_check(not session.opening.runs.has(client_id) and not session.inventory.accounts.has(client_id), "disconnect_removes_private_connection_records")
		_check(host_moved and not get_parent().opening_cutscene.active and not get_parent().dialogue.active, "host_keeps_playing_during_private_story")
		_check(session.inventory.local_items.is_empty(), "host_does_not_receive_client_reward")
		for phase: int in [OpeningAuthority.Phase.INTRO, OpeningAuthority.Phase.DIALOGUE, OpeningAuthority.Phase.DEPARTURE, OpeningAuthority.Phase.COMPLETE]:
			_check(phases.has(phase), "host_validated_phase_%d" % phase)
		_check(observer_id != 0, "observer_joined_during_story")
		_finish_observer.rpc_id(observer_id)
		result_received = false
		started = true
	if started and not session.players.has(observer_id):
		_finish()

func _client(delta: float) -> void:
	var scene: OpeningCutscene = get_parent().opening_cutscene
	var view: DialogueView = get_parent().dialogue
	if not started and ready_age > 0.2:
		started = true
		original = session.local_player().position
		session.opening._command_request.rpc_id(1, 9999, OpeningAuthority.Command.PICKUP, &"")
		session.opening.request_start()
	if scene.active and scene.mode in [OpeningCutscene.Mode.INTRO, OpeningCutscene.Mode.DIALOGUE, OpeningCutscene.Mode.DEPARTURE]:
		# Deliberately bypass the local GUI lock. The host must still reject this.
		session.submit_input(Vector2.ONE, true, true, true)
	if scene.mode == OpeningCutscene.Mode.DIALOGUE and not view.transitioning and not chosen:
		for attempt in range(16):
			if view.body.visible_characters < view.body.get_total_character_count():
				view.advance()
			if view.line_index == 4:
				break
			view.advance()
		if not view.choices.visible:
			return
		_check(view.choices.get_child_count() == 4 and view.speaker.text == "???", "remote_vn_choices_unknown_name")
		(view.choices.get_child(0) as Button).pressed.emit()
		_check(view.line_index == 5 and scene.male.state == "talk" and scene.female.state == "idle", "remote_selected_help_and_speaker_pose")
		chosen = true
		for attempt in range(24):
			if not view.active or view.transitioning:
				break
			view.advance()
	if scene.mode == OpeningCutscene.Mode.DEPARTURE and scene.age < 0.2:
		session.opening.command(OpeningAuthority.Command.PICKUP)
	if scene.mode == OpeningCutscene.Mode.DEPARTURE and scene.age > 0.5 and not checked_early_pickup:
		_check(session.inventory.local_items.is_empty(), "early_remote_pickup_rejected")
		checked_early_pickup = true
	if scene.mode == OpeningCutscene.Mode.REWARD and not reported:
		_check(session.inventory.local_items.get(&"phoenix_glass_pearl", 0) == 1, "owner_receives_reliable_inventory_snapshot")
		_check(session.local_player().position.distance_to(original) < 0.2, "host_rejects_client_motion_while_story_locked")
		var run_id := session.opening.local_run_id
		for repeat in range(3):
			session.opening._command_request.rpc_id(1, run_id, OpeningAuthority.Command.PICKUP, &"")
		scene._cleanup()
		get_parent()._toggle_inventory()
		_check(get_parent().inventory_view.visible and get_parent().inventory_view.list.get_child_count() == 1, "network_reward_visible_in_gameplay_bag")
		get_parent().inventory_view.close()
		_client_result.rpc_id(1)
		reported = true
	if reported:
		report_age += delta
		if report_age > 0.6:
			_check(session.inventory.local_items.get(&"phoenix_glass_pearl", 0) == 1, "duplicate_remote_pickup_has_no_extra_item")
			_finish()

@rpc("any_peer", "call_remote", "reliable", 0)
func _observer_ready() -> void:
	if role == "host":
		observer_id = multiplayer.get_remote_sender_id()

@rpc("any_peer", "call_remote", "reliable", 0)
func _client_result() -> void:
	if role != "host":
		return
	var peer := multiplayer.get_remote_sender_id()
	_check(peer == client_id and session.opening.runs[peer].phase == OpeningAuthority.Phase.COMPLETE, "host_completed_correct_peer_only")
	_check(session.inventory.accounts[peer].get(&"phoenix_glass_pearl", 0) == 1 and session.opening.runs[peer].choice == &"help", "host_entitlement_and_branch_are_authoritative")
	result_received = true

@rpc("authority", "call_remote", "reliable", 0)
func _finish_observer() -> void:
	_check(session.inventory.local_items.is_empty() and not get_parent().opening_cutscene.active, "observer_never_receives_other_players_item_or_ui")
	_finish()

func _check(ok: bool, label: String) -> void:
	if ok:
		print("TEST_PASS %s %s" % [role, label])
	else:
		printerr("TEST_FAIL %s %s" % [role, label])
		finished = true
		get_tree().quit(1)

func _finish() -> void:
	finished = true
	session.leave_game("Story network test complete")
	print("TEST_COMPLETE story_" + role)
	get_tree().quit()
