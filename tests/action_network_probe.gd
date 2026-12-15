extends Node
## Opt-in three-process test, not loaded in normal play.
var session: TownSession
var role: String
var elapsed: float = 0.0
var age: float = 0.0
var client_id: int = 0
var observer_id: int = 0
var phase: String = "motion"
var phase_age: float = 0.0
var seen: Dictionary[String, bool] = {}
var last_report: String = ""
var finished: bool = false
var debug_session: bool = false
var mode_verified: bool = false

func _ready() -> void:
	session = get_parent().session
	var args := OS.get_cmdline_user_args()
	debug_session = "--debug-session" in args
	role = args[args.find("--action-test-role") + 1]
	var port := int(args[args.find("--test-port") + 1])
	if role == "host":
		session.debug_mode = debug_session
	_check((session.host_game(port) if role == "host" else session.join_game("127.0.0.1", port)) == OK, "start")
	process_physics_priority = 100
	if role == "host":
		session.local_player().position = Vector3(-3.3, 0.02, -1.5)

func _physics_process(delta: float) -> void:
	if finished:
		return
	elapsed += delta
	if elapsed > 25.0:
		_check(false, "timeout_" + phase)
		return
	if not session.ready_for_input:
		return
	if not mode_verified:
		mode_verified = true
		_check(session.debug_mode == debug_session, "host_mode_applied")
		var identity: StringName = session.world.get_node("Classmate/Visual").definition.identity_id
		_check(identity == (&"custom_student_01" if debug_session else &"main_f_01"), "host_cast_applied_before_ready")
	age += delta
	phase_age += delta
	var npc := session.world.get_node("Classmate") as TownInteractable
	if role == "host":
		_host(npc)
	elif role == "observer":
		if age > 0.4 and last_report.is_empty():
			_check(npc.in_conversation and npc.get_node("Visual").conversation_target == session.players[1], "late_join_npc_faces_observer_focus")
			var count := 0
			for player: TownPlayer in session.players.values():
				count += 1 if player.in_conversation and player.presentation.conversation_active else 0
			_check(count == 2 and not get_parent().dialogue.active, "late_join_two_readers_local_ui_closed")
			_report("observer_ready")
	else:
		_client(delta, npc)

func _client(_delta: float, npc: TownInteractable) -> void:
	var player := session.local_player()
	seen[player.motion_state] = true
	if player.stance.crouched:
		seen["replicated_capsule"] = is_equal_approx((player.get_node("Collision").shape as CapsuleShape3D).height, CharacterStance.CROUCH_HEIGHT)
	if phase == "motion":
		if age < 1.0:
			session.submit_input(Vector2.ZERO, false, age > 0.25 and age < 0.35)
		elif age < 1.55:
			session.submit_input(Vector2.RIGHT, true, age < 1.1)
		elif age < 2.5:
			session.submit_input(Vector2.LEFT, false, false)
		elif age < 3.0:
			session.submit_input(Vector2.RIGHT, true, true, true)
		elif age < 3.5:
			session.submit_input(Vector2.ZERO, false, false, true)
		else:
			session.submit_input(Vector2.ZERO, false, false)
		if age > 3.9:
			for key: String in ["jump", "jump_run", "crouch_idle", "crouch_walk", "replicated_capsule"]:
				_check(seen.get(key, false), "client_" + key)
			phase = "open"
	if phase in ["open", "reopen"]:
		if not get_parent().dialogue.active:
			session.request_interaction(npc.entity_id)
		elif get_parent().dialogue.speaking_role == DialogueEntry.Speaker.NPC and npc.talking:
			_check(player.presentation.animator.current_animation == "authored/BreathingIdle" and npc.get_node("Visual").animator.current_animation == "authored/TalkFemale", "only_female_talks_on_npc_line")
			_report("reopened" if phase == "reopen" else "talking")
			phase = "wait"
	if phase == "reply" and player.motion_state == "talk":
		_check(player.talking and not npc.talking and player.presentation.state == "talk" and npc.get_node("Visual").state == "idle", "only_male_talks_in_player_reply")
		_check(npc.get_node("Visual").conversation_target == player, "local_npc_faces_own_reader")
		_report("player_speaking")
		phase = "wait"
	if phase == "closing" and not get_parent().dialogue.active and player.motion_state != "talk":
		_report("closed")
		phase = "wait"

func _host(npc: TownInteractable) -> void:
	if client_id == 0:
		for id: int in session.players:
			if id != 1:
				client_id = id
				session.players[id].position = Vector3(-1.3, 0.02, 0.7)
	if phase == "both" and observer_id != 0:
		_check(session.conversations.size() == 2 and get_parent().dialogue.active, "two_independent_readers")
		_command.rpc_id(client_id, "reply")
		phase = "player_reply"
	elif phase == "close_host" and phase_age > 0.5:
		_check(session.conversations.is_empty() and not npc.in_conversation and not session.local_player().in_conversation, "last_reader_stops_npc")
		_command.rpc_id(client_id, "reopen")
		phase = "reopen"
	elif phase == "disconnect" and not session.players.has(client_id):
		_check(session.conversations.is_empty() and not npc.in_conversation, "disconnect_clears_talking")
		_command.rpc_id(observer_id, "finish")
		phase = "finish"
	elif phase == "finish" and not session.players.has(observer_id):
		_finish()

func _report(value: String) -> void:
	last_report = value
	_report_phase.rpc_id(1, value)

@rpc("any_peer", "call_remote", "reliable", 0)
func _report_phase(value: String) -> void:
	if role != "host":
		return
	var sender := multiplayer.get_remote_sender_id()
	var npc := session.world.get_node("Classmate") as TownInteractable
	if value == "observer_ready":
		observer_id = sender
	elif sender == client_id and value == "talking":
		_check(not get_parent().dialogue.active and session.conversations.size() == 1, "client_ui_stays_local")
		session.request_times.clear()
		session.request_interaction(npc.entity_id)
		_check(get_parent().dialogue.active, "host_can_talk_concurrently")
		phase = "both"
	elif sender == client_id and value == "closed":
		_check(session.conversations.size() == 1 and npc.in_conversation and not session.players[client_id].in_conversation, "one_reader_leaves_other_keeps_facing")
		get_parent().dialogue.close()
		phase = "close_host"
		phase_age = 0.0
	elif sender == client_id and value == "player_speaking":
		_check(session.players[client_id].talking and not session.local_player().talking, "host_sees_remote_speaking_player")
		_check(npc.get_node("Visual").conversation_target == session.local_player(), "host_npc_keeps_own_reader")
		_command.rpc_id(client_id, "close")
		phase = "closing_client"
	elif sender == client_id and value == "reopened":
		_command.rpc_id(client_id, "disconnect")
		phase = "disconnect"

@rpc("authority", "call_remote", "reliable", 0)
func _command(value: String) -> void:
	if value == "reply":
		var dialogue: DialogueView = get_parent().dialogue
		dialogue.advance()
		dialogue.advance()
		var reply := 2 if debug_session else 5
		dialogue.choose(reply)
		_check(dialogue.line_index == reply and dialogue.speaking_role == DialogueEntry.Speaker.PLAYER, "actual_player_branch_selected")
		phase = "reply"
	elif value == "close":
		get_parent().dialogue.close()
		phase = "closing"
	elif value == "reopen":
		phase = "reopen"
	elif value == "disconnect":
		_check(get_parent().dialogue.active, "disconnect_while_talking")
		_finish()
	elif value == "finish":
		var npc := session.world.get_node("Classmate") as TownInteractable
		_check(not npc.in_conversation and not npc.talking and not get_parent().dialogue.active, "observer_sees_final_idle")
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
	session.leave_game("Action test complete")
	print("TEST_COMPLETE action_" + role)
	get_tree().quit()
